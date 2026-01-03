import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'order_event_service.dart';
import 'logger_service.dart';
import 'network_service.dart';
import '../models/order_model.dart';
import '../models/revenue_model.dart';

/// Listener สำหรับบันทึกรายได้เมื่อ order ถูกจ่ายเงิน
/// Decoupled จาก Order payment - ใช้ event system แทน
class RevenueListener {
  static final RevenueListener _instance = RevenueListener._internal();
  factory RevenueListener() => _instance;
  RevenueListener._internal();

  final OrderEventService _eventService = OrderEventService();
  final LoggerService _logger = LoggerService();
  final NetworkService _networkService = NetworkService();

  String? _restaurantId;
  bool _isInitialized = false;

  // Listener callback
  void Function(OrderPaidEvent)? _orderPaidListener;

  // Idempotency tracking (ป้องกันการบันทึกรายได้ซ้ำ)
  final Set<String> _processingOrderIds = {}; // In-memory tracking

  // Persistent storage keys
  static const String _revenueLogKey = 'revenue_log_entries';
  static const String _processedOrderIdsKey = 'revenue_processed_order_ids';
  static const String _lastRevenueTimeKeyPrefix = 'revenue_last_time_';
  static const _maxRevenueLogEntries = 1000; // เก็บสูงสุด 1000 entries
  static const _maxProcessedIdsCache = 1000; // เก็บสูงสุด 1000 order IDs
  static const _oldRevenueLogCleanupDays =
      30; // Cleanup revenue logs ที่เก่ากว่า 30 วัน

  // Retry configuration
  static const _maxRevenueRetries = 3;
  static const _revenueRetryDelay = Duration(milliseconds: 500);

  // Network timeout configuration
  static const _networkCheckTimeout = Duration(seconds: 5);

  // Monitoring metrics
  int _revenueSuccessCount = 0;
  int _revenueFailCount = 0;
  int _revenueRetryCount = 0;
  Timer? _monitoringTimer;

  /// Initialize listener for a specific restaurant
  /// Must be called when restaurant context is available
  Future<void> initialize(String restaurantId) async {
    if (_isInitialized && _restaurantId == restaurantId) {
      debugPrint(
        '💰 [RevenueListener] Already initialized for restaurant: $restaurantId',
      );
      return;
    }

    // Cleanup previous listeners if any
    _disposeListeners();

    _restaurantId = restaurantId;

    // Subscribe to order paid events
    _orderPaidListener = (event) => _handleOrderPaid(event);
    _eventService.onOrderPaid(_orderPaidListener!);

    // Clear processing IDs when initializing for new restaurant
    _processingOrderIds.clear();

    // Load persistent processed IDs
    await _loadProcessedOrderIds();

    // Start monitoring tasks
    _startMonitoringTasks();

    // Reset metrics
    _revenueSuccessCount = 0;
    _revenueFailCount = 0;
    _revenueRetryCount = 0;

    _isInitialized = true;
    debugPrint('✅ [RevenueListener] Initialized for restaurant: $restaurantId');
  }

  /// Handle order paid event
  Future<void> _handleOrderPaid(OrderPaidEvent event) async {
    final order = event.order;

    // Basic validation
    if (_restaurantId == null || order.restaurantId != _restaurantId) {
      debugPrint(
        '⚠️ [RevenueListener] Restaurant ID mismatch or not initialized - skipping revenue logging',
      );
      return;
    }

    // Validate order
    if (order.id.isEmpty || order.paidAt == null) {
      debugPrint(
        '⚠️ [RevenueListener] Invalid order data - missing ID or paidAt',
      );
      return;
    }

    // Idempotency check (ป้องกันการบันทึกรายได้ซ้ำ)
    if (_processingOrderIds.contains(order.id)) {
      debugPrint(
        '⚠️ [RevenueListener] Order ${order.id} is already being processed - skipping duplicate',
      );
      return;
    }

    // Check persistent storage for idempotency
    if (await _isOrderProcessed(order.id)) {
      debugPrint(
        '⚠️ [RevenueListener] Order ${order.id} already processed (persistent check) - skipping duplicate',
      );
      return;
    }

    // Mark as processing (ก่อนเรียก log เพื่อป้องกัน race condition)
    _processingOrderIds.add(order.id);

    // Start revenue logging (async, non-blocking)
    Future.microtask(() async {
      try {
        debugPrint(
          '💰 [RevenueListener] Starting revenue logging for order: ${order.id}',
        );

        // Check network with timeout before logging
        final isConnected = await _checkNetworkWithTimeout();

        if (!isConnected) {
          debugPrint(
            '⚠️ [RevenueListener] Network offline - revenue logging will retry when network back',
          );
          _logger.warning(
            'Revenue logging skipped - network offline',
            data: {'orderId': order.id},
          );

          return;
        }

        // Log revenue with retry
        await _logRevenueWithRetry(order);

        // Mark as processed (persistent storage)
        await _saveProcessedOrderId(order.id);
        await _saveLastRevenueTime(order.id, DateTime.now());

        debugPrint(
          '✅ [RevenueListener] Revenue logging successful for order: ${order.id}',
        );
      } catch (e, stackTrace) {
        debugPrint('❌ [RevenueListener] Error in revenue logging: $e');
        debugPrint('   Stack trace: $stackTrace');
        _logger.error(
          'Revenue logging error',
          data: {'orderId': order.id},
          error: e,
          stackTrace: stackTrace,
        );
        // ไม่ throw error - revenue logging error ไม่ควรทำให้ order payment fail
      } finally {
        // Remove from processing queue
        _processingOrderIds.remove(order.id);
      }
    });
  }

  /// Log revenue with retry logic
  Future<void> _logRevenueWithRetry(OrderModel order) async {
    int attempt = 0;
    Exception? lastError;

    while (attempt < _maxRevenueRetries) {
      attempt++;
      try {
        // สร้าง revenue entry
        final revenueEntry = RevenueEntry(
          id: order.id,
          restaurantId: order.restaurantId,
          tableNumber: order.tableNumber,
          amount: order.totalPrice, // ใช้ totalPrice จาก order
          paidAt: order.paidAt!,
          loggedAt: DateTime.now(),
          items: order.items
              .map(
                (item) => RevenueItem(
                  menuId: item.menuId,
                  menuName: item.menuName,
                  price: item.price,
                  quantity: item.quantity,
                ),
              )
              .toList(),
        );

        // บันทึกลง persistent storage
        await _saveRevenueEntry(revenueEntry);

        // Track success
        _revenueSuccessCount++;

        if (attempt > 1) {
          _revenueRetryCount++; // Track retries
        }

        _logger.info(
          'Revenue logged successfully',
          data: {
            'orderId': order.id,
            'amount': order.totalPrice,
            'attempt': attempt,
          },
        );
        return; // Success
      } catch (e) {
        lastError = e is Exception ? e : Exception(e.toString());
        debugPrint(
          '⚠️ [RevenueListener] Revenue logging attempt $attempt failed: $e',
        );

        if (attempt < _maxRevenueRetries) {
          // Wait before retry (exponential backoff)
          final delay = _revenueRetryDelay * attempt;
          await Future.delayed(delay);
          _revenueRetryCount++;
        }
      }
    }

    // All retries failed
    _revenueFailCount++;
    debugPrint(
      '❌ [RevenueListener] Revenue logging failed after $_maxRevenueRetries attempts',
    );
    _logger.error(
      'Revenue logging failed after retries',
      data: {
        'orderId': order.id,
        'amount': order.totalPrice,
        'attempts': _maxRevenueRetries,
      },
      error: lastError,
    );
    // ไม่ throw error - revenue logging error ไม่ควรทำให้ order payment fail
  }

  /// Check network connection with timeout
  Future<bool> _checkNetworkWithTimeout() async {
    try {
      final result = await _networkService.checkConnection().timeout(
        _networkCheckTimeout,
        onTimeout: () {
          debugPrint(
            '⚠️ [RevenueListener] Network check timeout after ${_networkCheckTimeout.inSeconds}s',
          );
          _logger.warning(
            'Network check timeout',
            data: {'timeout': _networkCheckTimeout.inSeconds},
          );
          return false; // Fallback to offline mode
        },
      );
      return result;
    } catch (e) {
      debugPrint('⚠️ [RevenueListener] Network check error: $e');
      _logger.warning('Network check error', error: e);
      return false; // Fallback to offline mode
    }
  }

  /// Save revenue entry to persistent storage
  Future<void> _saveRevenueEntry(RevenueEntry entry) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final logJson = prefs.getString(_revenueLogKey) ?? '[]';
      final logEntries = (jsonDecode(logJson) as List)
          .map((e) => RevenueEntry.fromMap(e as Map<String, dynamic>))
          .toList();

      // ตรวจสอบว่า entry นี้มีอยู่แล้วหรือไม่ (idempotency)
      final existingIndex = logEntries.indexWhere((e) => e.id == entry.id);
      if (existingIndex >= 0) {
        debugPrint(
          '⚠️ [RevenueListener] Revenue entry ${entry.id} already exists - skipping duplicate',
        );
        return;
      }

      // เพิ่ม entry ใหม่
      logEntries.add(entry);

      // Cleanup old entries (เก่ากว่า 30 วัน) และจำกัดจำนวน entries
      final cleanedEntries = _cleanupRevenueLogEntries(logEntries);

      // Save back to storage
      final cleanedLogJson = jsonEncode(
        cleanedEntries.map((e) => e.toMap()).toList(),
      );
      await prefs.setString(_revenueLogKey, cleanedLogJson);

      debugPrint(
        '💰 [RevenueListener] Saved revenue entry: ${entry.id} (${cleanedEntries.length} total entries)',
      );
    } catch (e) {
      debugPrint('⚠️ [RevenueListener] Failed to save revenue entry: $e');
      rethrow;
    }
  }

  /// Cleanup old revenue log entries (เก่ากว่า 30 วัน) และจำกัดจำนวน entries
  List<RevenueEntry> _cleanupRevenueLogEntries(List<RevenueEntry> entries) {
    final now = DateTime.now();
    final oldThreshold = now.subtract(
      Duration(days: _oldRevenueLogCleanupDays),
    );

    // ลบ entries เก่ากว่า 30 วัน
    final cleanedEntries = entries
        .where((entry) => entry.paidAt.isAfter(oldThreshold))
        .toList();

    // เรียงตาม paidAt (ใหม่สุดก่อน)
    cleanedEntries.sort((a, b) => b.paidAt.compareTo(a.paidAt));

    // จำกัดจำนวน entries (เก็บแค่ _maxRevenueLogEntries ตัวล่าสุด)
    final limitedEntries = cleanedEntries.take(_maxRevenueLogEntries).toList();

    return limitedEntries;
  }

  /// Get revenue log entries (สำหรับ ReportService)
  Future<List<RevenueEntry>> getRevenueEntries({
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final logJson = prefs.getString(_revenueLogKey) ?? '[]';
      final logEntries = (jsonDecode(logJson) as List)
          .map((e) => RevenueEntry.fromMap(e as Map<String, dynamic>))
          .toList();

      // Filter by date range if provided
      if (startDate != null || endDate != null) {
        return logEntries.where((entry) {
          final paidAt = entry.paidAt;
          if (startDate != null && paidAt.isBefore(startDate)) {
            return false;
          }
          if (endDate != null && paidAt.isAfter(endDate)) {
            return false;
          }
          return true;
        }).toList();
      }

      return logEntries;
    } catch (e) {
      debugPrint('⚠️ [RevenueListener] Failed to get revenue entries: $e');
      return [];
    }
  }

  /// Start periodic monitoring tasks
  void _startMonitoringTasks() {
    // Monitor และ cleanup ทุก 1 ชั่วโมง
    _monitoringTimer?.cancel();
    _monitoringTimer = Timer.periodic(const Duration(hours: 1), (_) async {
      try {
        // Monitor persistent storage
        final storageResult = await monitorPersistentStorage();
        _logger.info(
          'Revenue storage monitored',
          data: {
            'revenueLogEntriesCount': storageResult.revenueLogEntriesCount,
            'processedIdsCount': storageResult.processedIdsCount,
            'cleanedCount': storageResult.cleanedCount,
            'isNearLimit': storageResult.isNearLimit,
          },
        );

        // Log metrics
        final totalRevenueLogs = _revenueSuccessCount + _revenueFailCount;
        if (totalRevenueLogs > 0) {
          final successRate = (_revenueSuccessCount / totalRevenueLogs) * 100;
          _logger.info(
            'Revenue metrics',
            data: {
              'successCount': _revenueSuccessCount,
              'failCount': _revenueFailCount,
              'retryCount': _revenueRetryCount,
              'successRate': successRate.toStringAsFixed(2),
              'totalRevenueLogs': totalRevenueLogs,
            },
          );
        }
      } catch (e) {
        _logger.error('Monitoring task error', error: e);
      }
    });
  }

  /// Monitor persistent storage usage
  Future<RevenueStorageMonitorResult> monitorPersistentStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // Count revenue log entries
      final logJson = prefs.getString(_revenueLogKey) ?? '[]';
      final revenueLogEntriesCount = (jsonDecode(logJson) as List).length;

      // Count processed order IDs
      final processedIdsJson = prefs.getString(_processedOrderIdsKey) ?? '[]';
      final processedIdsCount = (jsonDecode(processedIdsJson) as List).length;

      // Count last revenue times
      final keys = prefs
          .getKeys()
          .where((key) => key.startsWith(_lastRevenueTimeKeyPrefix))
          .toList();

      // Cleanup old revenue times (>30 days)
      final now = DateTime.now();
      final oldThreshold = now.subtract(
        Duration(days: _oldRevenueLogCleanupDays),
      );
      int cleanedCount = 0;

      for (final key in keys) {
        try {
          final timeStr = prefs.getString(key);
          if (timeStr != null) {
            final revenueTime = DateTime.parse(timeStr);
            if (revenueTime.isBefore(oldThreshold)) {
              await prefs.remove(key);
              cleanedCount++;
            }
          }
        } catch (e) {
          // Invalid date format - remove key
          await prefs.remove(key);
          cleanedCount++;
        }
      }

      // Auto-cleanup revenue log entries และ processed IDs ถ้าเกิน limit
      if (revenueLogEntriesCount > _maxRevenueLogEntries) {
        await _cleanupRevenueLogs();
      }

      if (processedIdsCount > _maxProcessedIdsCache) {
        await _cleanupOldProcessedIds();
      }

      return RevenueStorageMonitorResult(
        revenueLogEntriesCount: revenueLogEntriesCount,
        processedIdsCount: processedIdsCount,
        revenueTimeKeysCount: keys.length - cleanedCount,
        cleanedCount: cleanedCount,
        isNearLimit: revenueLogEntriesCount >= _maxRevenueLogEntries * 0.9,
      );
    } catch (e) {
      debugPrint('⚠️ [RevenueListener] Error monitoring storage: $e');
      _logger.error('Storage monitor error', error: e);
      return RevenueStorageMonitorResult(
        revenueLogEntriesCount: 0,
        processedIdsCount: 0,
        revenueTimeKeysCount: 0,
        cleanedCount: 0,
        isNearLimit: false,
      );
    }
  }

  /// Cleanup revenue log entries
  Future<void> _cleanupRevenueLogs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final logJson = prefs.getString(_revenueLogKey) ?? '[]';
      final logEntries = (jsonDecode(logJson) as List)
          .map((e) => RevenueEntry.fromMap(e as Map<String, dynamic>))
          .toList();

      final cleanedEntries = _cleanupRevenueLogEntries(logEntries);
      await prefs.setString(
        _revenueLogKey,
        jsonEncode(cleanedEntries.map((e) => e.toMap()).toList()),
      );

      final removedCount = logEntries.length - cleanedEntries.length;
      if (removedCount > 0) {
        debugPrint(
          '🧹 [RevenueListener] Cleaned $removedCount old revenue log entries (kept ${cleanedEntries.length})',
        );
        _logger.info(
          'Cleaned old revenue log entries',
          data: {
            'removedCount': removedCount,
            'keptCount': cleanedEntries.length,
          },
        );
      }
    } catch (e) {
      debugPrint('⚠️ [RevenueListener] Error cleaning revenue logs: $e');
      _logger.error('Revenue logs cleanup error', error: e);
    }
  }

  /// Cleanup old processed IDs (keep only newest ones)
  Future<void> _cleanupOldProcessedIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final processedIdsJson = prefs.getString(_processedOrderIdsKey) ?? '[]';
      final processedIds = (jsonDecode(processedIdsJson) as List)
          .map((e) => e as String)
          .toList();

      if (processedIds.length > _maxProcessedIdsCache) {
        // Keep only newest IDs
        final keptIds = processedIds
            .skip(processedIds.length - _maxProcessedIdsCache)
            .toList();
        await prefs.setString(_processedOrderIdsKey, jsonEncode(keptIds));

        final removedCount = processedIds.length - keptIds.length;
        debugPrint(
          '🧹 [RevenueListener] Cleaned $removedCount old processed IDs (kept ${keptIds.length})',
        );
        _logger.info(
          'Cleaned old processed IDs',
          data: {'removedCount': removedCount, 'keptCount': keptIds.length},
        );
      }
    } catch (e) {
      debugPrint('⚠️ [RevenueListener] Error cleaning processed IDs: $e');
      _logger.error('Processed IDs cleanup error', error: e);
    }
  }

  /// Save processed order ID to persistent storage
  Future<void> _saveProcessedOrderId(String orderId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final processedIdsJson = prefs.getString(_processedOrderIdsKey) ?? '[]';
      final processedIds = (jsonDecode(processedIdsJson) as List)
          .map((e) => e as String)
          .toSet();

      processedIds.add(orderId);

      // จำกัดจำนวน IDs ที่เก็บ
      if (processedIds.length > _maxProcessedIdsCache) {
        final idsList = processedIds.toList();
        processedIds.clear();
        processedIds.addAll(
          idsList.skip(idsList.length - _maxProcessedIdsCache),
        );
      }

      await prefs.setString(
        _processedOrderIdsKey,
        jsonEncode(processedIds.toList()),
      );
    } catch (e) {
      debugPrint('⚠️ [RevenueListener] Failed to save processed order ID: $e');
    }
  }

  /// Save last revenue time to persistent storage
  Future<void> _saveLastRevenueTime(String orderId, DateTime timestamp) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        '$_lastRevenueTimeKeyPrefix$orderId',
        timestamp.toIso8601String(),
      );
    } catch (e) {
      debugPrint('⚠️ [RevenueListener] Failed to save last revenue time: $e');
    }
  }

  /// Check if order is already processed (persistent check)
  Future<bool> _isOrderProcessed(String orderId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final processedIdsJson = prefs.getString(_processedOrderIdsKey) ?? '[]';
      final processedIds = (jsonDecode(processedIdsJson) as List)
          .map((e) => e as String)
          .toSet();

      return processedIds.contains(orderId);
    } catch (e) {
      debugPrint(
        '⚠️ [RevenueListener] Failed to check if order is processed: $e',
      );
      return false; // ถ้า error ให้ return false เพื่อให้สามารถบันทึกรายได้ได้
    }
  }

  /// Load processed order IDs from persistent storage
  Future<void> _loadProcessedOrderIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final processedIdsJson = prefs.getString(_processedOrderIdsKey) ?? '[]';
      final count = (jsonDecode(processedIdsJson) as List).length;
      debugPrint(
        '📋 [RevenueListener] Loaded $count processed order IDs from persistent storage',
      );
    } catch (e) {
      debugPrint('⚠️ [RevenueListener] Failed to load processed order IDs: $e');
    }
  }

  /// Dispose listeners and cleanup
  void dispose() {
    _monitoringTimer?.cancel();
    _monitoringTimer = null;
    _disposeListeners();
    _restaurantId = null;
    _isInitialized = false;
    _processingOrderIds.clear();
    debugPrint('🔕 [RevenueListener] Disposed');
  }

  /// Internal method to dispose listeners
  void _disposeListeners() {
    if (_orderPaidListener != null) {
      _eventService.removeOrderPaidListener(_orderPaidListener!);
      _orderPaidListener = null;
    }
  }
}

/// Result class สำหรับ storage monitoring
class RevenueStorageMonitorResult {
  final int revenueLogEntriesCount;
  final int processedIdsCount;
  final int revenueTimeKeysCount;
  final int cleanedCount;
  final bool isNearLimit;

  RevenueStorageMonitorResult({
    required this.revenueLogEntriesCount,
    required this.processedIdsCount,
    required this.revenueTimeKeysCount,
    required this.cleanedCount,
    required this.isNearLimit,
  });
}
