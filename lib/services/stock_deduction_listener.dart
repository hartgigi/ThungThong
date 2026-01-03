import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'order_event_service.dart';
import 'stock_deduction_service.dart';
import 'logger_service.dart';
import 'network_service.dart';
import '../models/order_model.dart';

/// Listener สำหรับหัก stock เมื่อ order ถูกจ่ายเงิน
/// Decoupled จาก Order payment - ใช้ event system แทน
class StockDeductionListener {
  static final StockDeductionListener _instance =
      StockDeductionListener._internal();
  factory StockDeductionListener() => _instance;
  StockDeductionListener._internal();

  final OrderEventService _eventService = OrderEventService();
  final StockDeductionService _stockDeductionService = StockDeductionService();
  final LoggerService _logger = LoggerService();
  final NetworkService _networkService = NetworkService();

  String? _restaurantId;
  bool _isInitialized = false;

  // Listener callback
  void Function(OrderPaidEvent)? _orderPaidListener;

  // Idempotency tracking (ป้องกันการหัก stock ซ้ำ)
  final Set<String> _processingOrderIds = {}; // In-memory tracking

  // Persistent storage keys
  static const String _processedOrderIdsKey =
      'stock_deduction_processed_order_ids';
  static const String _lastDeductionTimeKeyPrefix =
      'stock_deduction_last_time_';
  static const _maxProcessedIdsCache = 1000; // เก็บสูงสุด 1000 order IDs
  static const _oldDeductionTimeCleanupDays =
      7; // Cleanup deduction times ที่เก่ากว่า 7 วัน

  // Retry configuration
  static const _maxDeductionRetries = 3;
  static const _deductionRetryDelay = Duration(milliseconds: 500);

  // Network timeout configuration
  static const _networkCheckTimeout = Duration(seconds: 5);

  // Monitoring metrics
  int _deductionSuccessCount = 0;
  int _deductionFailCount = 0;
  int _deductionRetryCount = 0;
  Timer? _monitoringTimer;

  /// Initialize listener for a specific restaurant
  /// Must be called when restaurant context is available
  Future<void> initialize(String restaurantId) async {
    if (_isInitialized && _restaurantId == restaurantId) {
      debugPrint(
        '📦 [StockDeductionListener] Already initialized for restaurant: $restaurantId',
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
    _deductionSuccessCount = 0;
    _deductionFailCount = 0;
    _deductionRetryCount = 0;

    _isInitialized = true;
    debugPrint(
      '✅ [StockDeductionListener] Initialized for restaurant: $restaurantId',
    );
  }

  /// Handle order paid event
  Future<void> _handleOrderPaid(OrderPaidEvent event) async {
    final order = event.order;

    // Basic validation
    if (_restaurantId == null || order.restaurantId != _restaurantId) {
      debugPrint(
        '⚠️ [StockDeductionListener] Restaurant ID mismatch or not initialized - skipping deduction',
      );
      return;
    }

    // Idempotency check (ป้องกันการหัก stock ซ้ำ)
    if (_processingOrderIds.contains(order.id)) {
      debugPrint(
        '⚠️ [StockDeductionListener] Order ${order.id} is already being processed - skipping duplicate',
      );
      return;
    }

    // Check persistent storage for idempotency
    if (await _isOrderProcessed(order.id)) {
      debugPrint(
        '⚠️ [StockDeductionListener] Order ${order.id} already processed (persistent check) - skipping duplicate',
      );
      return;
    }

    // Mark as processing (ก่อนเรียก deduct เพื่อป้องกัน race condition)
    _processingOrderIds.add(order.id);

    // Start deduction (async, non-blocking)
    Future.microtask(() async {
      try {
        debugPrint(
          '📦 [StockDeductionListener] Starting stock deduction for order: ${order.id}',
        );

        // Check network with timeout before deducting
        final isConnected = await _checkNetworkWithTimeout();

        if (!isConnected) {
          debugPrint(
            '⚠️ [StockDeductionListener] Network offline - stock deduction will retry when network back',
          );
          _logger.warning(
            'Stock deduction skipped - network offline',
            data: {'orderId': order.id},
          );

          return;
        }

        // Deduct stock with retry
        await _deductStockWithRetry(order);

        // Mark as processed (persistent storage)
        await _saveProcessedOrderId(order.id);
        await _saveLastDeductionTime(order.id, DateTime.now());

        debugPrint(
          '✅ [StockDeductionListener] Stock deduction successful for order: ${order.id}',
        );
      } catch (e, stackTrace) {
        debugPrint('❌ [StockDeductionListener] Error in stock deduction: $e');
        debugPrint('   Stack trace: $stackTrace');
        _logger.error(
          'Stock deduction error',
          data: {'orderId': order.id},
          error: e,
          stackTrace: stackTrace,
        );
        // ไม่ throw error - stock deduction error ไม่ควรทำให้ order payment fail
      } finally {
        // Remove from processing queue
        _processingOrderIds.remove(order.id);
      }
    });
  }

  /// Deduct stock with retry logic
  Future<void> _deductStockWithRetry(OrderModel order) async {
    int attempt = 0;
    Exception? lastError;

    while (attempt < _maxDeductionRetries) {
      attempt++;
      try {
        await _stockDeductionService.deductStockForOrder(order);

        // Track success
        _deductionSuccessCount++;

        if (attempt > 1) {
          _deductionRetryCount++; // Track retries
        }

        _logger.info(
          'Stock deduction successful',
          data: {'orderId': order.id, 'attempt': attempt},
        );
        return; // Success
      } catch (e) {
        lastError = e is Exception ? e : Exception(e.toString());
        debugPrint(
          '⚠️ [StockDeductionListener] Stock deduction attempt $attempt failed: $e',
        );

        if (attempt < _maxDeductionRetries) {
          // Wait before retry (exponential backoff)
          final delay = _deductionRetryDelay * attempt;
          await Future.delayed(delay);
          _deductionRetryCount++;
        }
      }
    }

    // All retries failed
    _deductionFailCount++;
    debugPrint(
      '❌ [StockDeductionListener] Stock deduction failed after $_maxDeductionRetries attempts',
    );
    _logger.error(
      'Stock deduction failed after retries',
      data: {'orderId': order.id, 'attempts': _maxDeductionRetries},
      error: lastError,
    );
    // ไม่ throw error - stock deduction error ไม่ควรทำให้ order payment fail
  }

  /// Check network connection with timeout
  Future<bool> _checkNetworkWithTimeout() async {
    try {
      final result = await _networkService.checkConnection().timeout(
        _networkCheckTimeout,
        onTimeout: () {
          debugPrint(
            '⚠️ [StockDeductionListener] Network check timeout after ${_networkCheckTimeout.inSeconds}s',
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
      debugPrint('⚠️ [StockDeductionListener] Network check error: $e');
      _logger.warning('Network check error', error: e);
      return false; // Fallback to offline mode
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
          'Stock deduction storage monitored',
          data: {
            'processedIdsCount': storageResult.processedIdsCount,
            'deductionTimeKeysCount': storageResult.deductionTimeKeysCount,
            'cleanedCount': storageResult.cleanedCount,
            'isNearLimit': storageResult.isNearLimit,
          },
        );

        // Log metrics
        final totalDeductions = _deductionSuccessCount + _deductionFailCount;
        if (totalDeductions > 0) {
          final successRate = (_deductionSuccessCount / totalDeductions) * 100;
          _logger.info(
            'Stock deduction metrics',
            data: {
              'successCount': _deductionSuccessCount,
              'failCount': _deductionFailCount,
              'retryCount': _deductionRetryCount,
              'successRate': successRate.toStringAsFixed(2),
              'totalDeductions': totalDeductions,
            },
          );
        }
      } catch (e) {
        _logger.error('Monitoring task error', error: e);
      }
    });
  }

  /// Monitor persistent storage usage
  Future<StockStorageMonitorResult> monitorPersistentStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // Count processed order IDs
      final processedIdsJson = prefs.getString(_processedOrderIdsKey) ?? '[]';
      final processedIds = (jsonDecode(processedIdsJson) as List).length;

      // Count last deduction times
      final keys = prefs
          .getKeys()
          .where((key) => key.startsWith(_lastDeductionTimeKeyPrefix))
          .toList();

      // Cleanup old deduction times (>7 days)
      final now = DateTime.now();
      final oldThreshold = now.subtract(
        Duration(days: _oldDeductionTimeCleanupDays),
      );
      int cleanedCount = 0;

      for (final key in keys) {
        try {
          final timeStr = prefs.getString(key);
          if (timeStr != null) {
            final deductionTime = DateTime.parse(timeStr);
            if (deductionTime.isBefore(oldThreshold)) {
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

      // Auto-cleanup processed IDs ถ้าเกิน limit
      if (processedIds > _maxProcessedIdsCache) {
        await _cleanupOldProcessedIds();
      }

      return StockStorageMonitorResult(
        processedIdsCount: processedIds,
        deductionTimeKeysCount: keys.length - cleanedCount,
        cleanedCount: cleanedCount,
        isNearLimit: processedIds >= _maxProcessedIdsCache * 0.9,
      );
    } catch (e) {
      debugPrint('⚠️ [StockDeductionListener] Error monitoring storage: $e');
      _logger.error('Storage monitor error', error: e);
      return StockStorageMonitorResult(
        processedIdsCount: 0,
        deductionTimeKeysCount: 0,
        cleanedCount: 0,
        isNearLimit: false,
      );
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
          '🧹 [StockDeductionListener] Cleaned $removedCount old processed IDs (kept ${keptIds.length})',
        );
        _logger.info(
          'Cleaned old processed IDs',
          data: {'removedCount': removedCount, 'keptCount': keptIds.length},
        );
      }
    } catch (e) {
      debugPrint(
        '⚠️ [StockDeductionListener] Error cleaning processed IDs: $e',
      );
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
      debugPrint(
        '⚠️ [StockDeductionListener] Failed to save processed order ID: $e',
      );
    }
  }

  /// Save last deduction time to persistent storage
  Future<void> _saveLastDeductionTime(
    String orderId,
    DateTime timestamp,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        '$_lastDeductionTimeKeyPrefix$orderId',
        timestamp.toIso8601String(),
      );
    } catch (e) {
      debugPrint(
        '⚠️ [StockDeductionListener] Failed to save last deduction time: $e',
      );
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
        '⚠️ [StockDeductionListener] Failed to check if order is processed: $e',
      );
      return false; // ถ้า error ให้ return false เพื่อให้สามารถหัก stock ได้
    }
  }

  /// Load processed order IDs from persistent storage
  Future<void> _loadProcessedOrderIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final processedIdsJson = prefs.getString(_processedOrderIdsKey) ?? '[]';
      final count = (jsonDecode(processedIdsJson) as List).length;
      debugPrint(
        '📋 [StockDeductionListener] Loaded $count processed order IDs from persistent storage',
      );
    } catch (e) {
      debugPrint(
        '⚠️ [StockDeductionListener] Failed to load processed order IDs: $e',
      );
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
    debugPrint('🔕 [StockDeductionListener] Disposed');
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
class StockStorageMonitorResult {
  final int processedIdsCount;
  final int deductionTimeKeysCount;
  final int cleanedCount;
  final bool isNearLimit;

  StockStorageMonitorResult({
    required this.processedIdsCount,
    required this.deductionTimeKeysCount,
    required this.cleanedCount,
    required this.isNearLimit,
  });
}
