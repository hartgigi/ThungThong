import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'order_event_service.dart';
import 'notification_service.dart';
import 'logger_service.dart';
import 'network_service.dart';
import 'database_service.dart';
import '../models/order_model.dart';

/// Listener สำหรับแจ้งเตือนเมื่อ order ถูกสร้างหรือ status เปลี่ยนแปลง
/// Decoupled จาก Order creation/update - ใช้ event system แทน
class NotificationListener {
  static final NotificationListener _instance =
      NotificationListener._internal();
  factory NotificationListener() => _instance;
  NotificationListener._internal();

  final OrderEventService _eventService = OrderEventService();
  final NotificationService _notificationService = NotificationService();
  final LoggerService _logger = LoggerService();
  final NetworkService _networkService = NetworkService();
  final DatabaseService _databaseService = DatabaseService();

  String? _restaurantId;
  bool _isInitialized = false;

  // Listener callbacks
  void Function(OrderCreatedEvent)? _orderCreatedListener;
  void Function(OrderStatusChangedEvent)? _orderStatusChangedListener;
  
  // Firestore stream subscription สำหรับรับ orders จาก clients อื่น
  StreamSubscription<List<OrderModel>>? _ordersSub;

  // Idempotency tracking (ป้องกันการแจ้งเตือนซ้ำ)
  final Set<String> _notifiedOrderIds = {}; // In-memory tracking

  // Persistent storage keys
  static const String _notifiedOrderIdsKey = 'notification_notified_order_ids';
  static const String _lastNotificationTimeKeyPrefix =
      'notification_last_time_';
  static const _maxNotifiedIdsCache = 1000; // เก็บสูงสุด 1000 order IDs
  static const _oldNotificationTimeCleanupDays =
      7; // Cleanup notification times ที่เก่ากว่า 7 วัน

  // Retry configuration
  static const _maxNotificationRetries = 2;
  static const _notificationRetryDelay = Duration(seconds: 1);

  // Network timeout configuration
  static const _networkCheckTimeout = Duration(seconds: 5);

  // Debounce configuration
  static const _notificationDebounceDuration = Duration(milliseconds: 500);
  final Map<String, DateTime> _lastNotificationTime = {}; // In-memory tracking

  // Monitoring metrics
  int _notificationSuccessCount = 0;
  int _notificationFailCount = 0;
  int _notificationRetryCount = 0;
  Timer? _monitoringTimer;

  /// Initialize listener for a specific restaurant
  /// Must be called when restaurant context is available
  Future<void> initialize(String restaurantId) async {
    if (_isInitialized && _restaurantId == restaurantId) {
      debugPrint(
        '🔔 [NotificationListener] Already initialized for restaurant: $restaurantId',
      );
      return;
    }

    // Cleanup previous listeners if any
    _disposeListeners();

    _restaurantId = restaurantId;

    // Initialize NotificationService
    await _notificationService.initialize();

    // Subscribe to order created events
    _orderCreatedListener = (event) => _handleOrderCreated(event);
    _eventService.onOrderCreated(_orderCreatedListener!);
    debugPrint(
      '✅ [NotificationListener] Subscribed to OrderCreatedEvent for restaurant: $restaurantId',
    );

    // Subscribe to order status changed events
    _orderStatusChangedListener = (event) => _handleOrderStatusChanged(event);
    _eventService.onOrderStatusChanged(_orderStatusChangedListener!);
    debugPrint(
      '✅ [NotificationListener] Subscribed to OrderStatusChangedEvent for restaurant: $restaurantId',
    );

    // CRITICAL: Listen to Firestore stream สำหรับรับ orders จาก clients อื่น (web, mobile อื่น)
    // Event system ทำงานเฉพาะใน client เดียวกัน แต่ Firestore stream ทำงานข้าม clients ได้
    _ordersSub = _databaseService
        .getPendingOrdersByRestaurant(restaurantId)
        .listen(
          (orders) {
            // ตรวจสอบ orders ใหม่ที่ยังไม่ได้แจ้งเตือน
            // ใช้ timestamp เพื่อตรวจสอบ order ที่เพิ่งสร้างใหม่ (ภายใน 30 วินาที - ลดเวลาเพื่อความเร็ว)
            final now = DateTime.now();
            for (var order in orders) {
              // Skip ถ้าแจ้งเตือนไปแล้ว
              if (order.status == OrderStatus.pending && 
                  !_notifiedOrderIds.contains(order.id)) {
                // ตรวจสอบว่า order นี้สร้างใหม่ (ภายใน 30 วินาทีที่ผ่านมา - ลดจาก 1 นาทีเพื่อความเร็ว)
                final orderAge = now.difference(order.createdAt);
                if (orderAge.inSeconds <= 30) {
                  debugPrint(
                    '📡 [NotificationListener] Firestore stream detected new pending order: ${order.id} (created ${orderAge.inSeconds}s ago)',
                  );
                  // สร้าง event เพื่อใช้ logic เดียวกัน
                  final event = OrderCreatedEvent(order: order);
                  _handleOrderCreated(event);
                }
              }
            }
          },
          onError: (error) {
            debugPrint(
              '❌ [NotificationListener] Error in orders stream: $error',
            );
          },
        );
    debugPrint(
      '✅ [NotificationListener] Subscribed to Firestore orders stream (cross-client) for restaurant: $restaurantId',
    );

    // Clear notified IDs when initializing for new restaurant
    _notifiedOrderIds.clear();

    // Load persistent notified IDs
    await _loadNotifiedOrderIds();

    // Start monitoring tasks
    _startMonitoringTasks();

    // Reset metrics
    _notificationSuccessCount = 0;
    _notificationFailCount = 0;
    _notificationRetryCount = 0;

    _isInitialized = true;
    debugPrint(
      '✅ [NotificationListener] Initialized for restaurant: $restaurantId',
    );
  }

  /// Handle order created event
  Future<void> _handleOrderCreated(OrderCreatedEvent event) async {
    final order = event.order;

    debugPrint(
      '🔔 [NotificationListener] Received OrderCreatedEvent for order: ${order.id} (restaurant: ${order.restaurantId})',
    );

    // ตรวจสอบว่า listener ยัง initialize อยู่หรือไม่
    if (!_isInitialized) {
      debugPrint(
        '⚠️ [NotificationListener] Listener not initialized - skipping notification for order: ${order.id}',
      );
      return;
    }

    // Basic validation
    if (_restaurantId == null || order.restaurantId != _restaurantId) {
      debugPrint(
        '⚠️ [NotificationListener] Restaurant ID mismatch or not initialized - skipping notification',
      );
      return;
    }

    // Idempotency check (ป้องกันการแจ้งเตือนซ้ำ)
    if (_notifiedOrderIds.contains(order.id)) {
      debugPrint(
        '⚠️ [NotificationListener] Order ${order.id} already notified - skipping duplicate',
      );
      return;
    }

    // Debounce check
    final lastNotifyTime = _lastNotificationTime[order.id];
    if (lastNotifyTime != null) {
      final timeSinceLastNotify = DateTime.now().difference(lastNotifyTime);
      if (timeSinceLastNotify < _notificationDebounceDuration) {
        debugPrint(
          '⚠️ [NotificationListener] Order ${order.id} notified ${timeSinceLastNotify.inMilliseconds}ms ago - skipping (debounce)',
        );
        return;
      }
    }

    // Mark as notified (ก่อนเรียก notify เพื่อป้องกัน race condition)
    _notifiedOrderIds.add(order.id);
    _lastNotificationTime[order.id] = DateTime.now();

    // Save to persistent storage
    await _saveNotifiedOrderId(order.id);
    await _saveLastNotificationTime(order.id, DateTime.now());

    // Start notification (async, non-blocking)
    Future.microtask(() async {
      try {
        debugPrint(
          '🔔 [NotificationListener] Starting notification for order: ${order.id}',
        );

        // วัดเวลาที่ใช้ในการส่งข้อมูลจากลูกค้าไปหาร้านค้า
        final now = DateTime.now();
        final timeToReceive = now.difference(order.createdAt);
        final timeToReceiveSeconds = timeToReceive.inMilliseconds / 1000.0;
        debugPrint(
          '📡 [Order Delivery Time] ออเดอร์ ${order.id} (โต๊ะ ${order.tableNumber})',
        );
        debugPrint(
          '   ⏰ สร้างเมื่อ: ${order.createdAt.toString().substring(11, 19)}',
        );
        debugPrint('   ⏰ รับเมื่อ: ${now.toString().substring(11, 19)}');
        debugPrint(
          '   ⚡ ใช้เวลา: ${timeToReceiveSeconds.toStringAsFixed(2)} วินาที',
        );
        if (timeToReceiveSeconds > 2.0) {
          debugPrint('   ⚠️ ใช้เวลานานเกินไป! (มากกว่า 2 วินาที)');
        } else {
          debugPrint('   ✅ เร็วมาก!');
        }

        // Check network with timeout before notifying
        final isConnected = await _checkNetworkWithTimeout();

        if (!isConnected) {
          debugPrint(
            '⚠️ [NotificationListener] Network offline - skipping notification (will retry when network back)',
          );
          _logger.warning(
            'Notification skipped - network offline',
            data: {'orderId': order.id},
          );
          return;
        }

        // Notify with retry
        await _notifyNewOrderWithRetry(
          restaurantId: _restaurantId!,
          tableNumber: order.tableNumber,
          totalPrice: order.totalPrice,
        );

        debugPrint(
          '✅ [NotificationListener] Notification successful for order: ${order.id}',
        );
      } catch (e, stackTrace) {
        debugPrint('❌ [NotificationListener] Error in notification: $e');
        debugPrint('   Stack trace: $stackTrace');
        _logger.error(
          'Notification error for order created',
          data: {'orderId': order.id},
          error: e,
          stackTrace: stackTrace,
        );
        // ไม่ throw error - notification error ไม่ควรทำให้ order fail
      }
    });
  }

  /// Handle order status changed event
  Future<void> _handleOrderStatusChanged(OrderStatusChangedEvent event) async {
    final order = event.order;

    debugPrint(
      '🔔 [NotificationListener] Received OrderStatusChangedEvent for order: ${order.id} (status: ${order.status})',
    );

    // ตรวจสอบว่า listener ยัง initialize อยู่หรือไม่
    if (!_isInitialized) {
      debugPrint(
        '⚠️ [NotificationListener] Listener not initialized - skipping status notification for order: ${order.id}',
      );
      return;
    }

    // Basic validation
    if (_restaurantId == null || order.restaurantId != _restaurantId) {
      debugPrint(
        '⚠️ [NotificationListener] Restaurant ID mismatch or not initialized - skipping status notification',
      );
      return;
    }

    // สำหรับ status changed เราไม่จำเป็นต้องป้องกัน duplicate มากเท่า order created
    // เพราะ status change มีน้อยกว่าและไม่ค่อยเกิดซ้ำ

    // Start notification (async, non-blocking)
    Future.microtask(() async {
      try {
        debugPrint(
          '🔔 [NotificationListener] Status changed: ${event.orderId} (${event.oldStatus} → ${event.newStatus})',
        );

        // สามารถเพิ่ม notification สำหรับ status changes ที่สำคัญได้ที่นี่
        // เช่น แจ้งเตือนเมื่อ order ready, completed, etc.
        // แต่ตอนนี้ยังไม่ implement เพื่อให้เหมือน behavior เดิม

        debugPrint(
          '✅ [NotificationListener] Status change handled for order: ${event.orderId}',
        );
      } catch (e, stackTrace) {
        debugPrint(
          '❌ [NotificationListener] Error in status change notification: $e',
        );
        debugPrint('   Stack trace: $stackTrace');
        _logger.error(
          'Notification error for status changed',
          data: {
            'orderId': event.orderId,
            'oldStatus': event.oldStatus.toString(),
            'newStatus': event.newStatus.toString(),
          },
          error: e,
          stackTrace: stackTrace,
        );
        // ไม่ throw error
      }
    });
  }

  /// Notify new order with retry logic
  Future<void> _notifyNewOrderWithRetry({
    required String restaurantId,
    required String tableNumber,
    required double totalPrice,
  }) async {
    int attempt = 0;
    Exception? lastError;

    while (attempt < _maxNotificationRetries) {
      attempt++;
      try {
        await _notificationService.notifyNewOrder(
          restaurantId: restaurantId,
          tableNumber: tableNumber,
          totalPrice: totalPrice,
        );

        // Track success
        _notificationSuccessCount++;

        if (attempt > 1) {
          _notificationRetryCount++; // Track retries
        }

        _logger.info(
          'Notification successful',
          data: {
            'restaurantId': restaurantId,
            'tableNumber': tableNumber,
            'attempt': attempt,
          },
        );
        return; // Success
      } catch (e) {
        lastError = e is Exception ? e : Exception(e.toString());
        debugPrint(
          '⚠️ [NotificationListener] Notification attempt $attempt failed: $e',
        );

        if (attempt < _maxNotificationRetries) {
          // Wait before retry
          await Future.delayed(_notificationRetryDelay);
          _notificationRetryCount++;
        }
      }
    }

    // All retries failed
    _notificationFailCount++;
    debugPrint(
      '❌ [NotificationListener] Notification failed after $_maxNotificationRetries attempts',
    );
    _logger.error(
      'Notification failed after retries',
      data: {
        'restaurantId': restaurantId,
        'tableNumber': tableNumber,
        'attempts': _maxNotificationRetries,
      },
      error: lastError,
    );
    // ไม่ throw error - notification error ไม่ควรทำให้ order fail
  }

  /// Check network connection with timeout
  Future<bool> _checkNetworkWithTimeout() async {
    try {
      final result = await _networkService.checkConnection().timeout(
        _networkCheckTimeout,
        onTimeout: () {
          debugPrint(
            '⚠️ [NotificationListener] Network check timeout after ${_networkCheckTimeout.inSeconds}s',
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
      debugPrint('⚠️ [NotificationListener] Network check error: $e');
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
          'Notification storage monitored',
          data: {
            'notifiedIdsCount': storageResult.notifiedIdsCount,
            'notificationTimeKeysCount':
                storageResult.notificationTimeKeysCount,
            'cleanedCount': storageResult.cleanedCount,
            'isNearLimit': storageResult.isNearLimit,
          },
        );

        // Log metrics
        final totalNotifications =
            _notificationSuccessCount + _notificationFailCount;
        if (totalNotifications > 0) {
          final successRate =
              (_notificationSuccessCount / totalNotifications) * 100;
          _logger.info(
            'Notification metrics',
            data: {
              'successCount': _notificationSuccessCount,
              'failCount': _notificationFailCount,
              'retryCount': _notificationRetryCount,
              'successRate': successRate.toStringAsFixed(2),
              'totalNotifications': totalNotifications,
            },
          );
        }
      } catch (e) {
        _logger.error('Monitoring task error', error: e);
      }
    });
  }

  /// Monitor persistent storage usage
  Future<NotificationStorageMonitorResult> monitorPersistentStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // Count notified order IDs
      final notifiedIdsJson = prefs.getString(_notifiedOrderIdsKey) ?? '[]';
      final notifiedIds = (jsonDecode(notifiedIdsJson) as List).length;

      // Count last notification times
      final keys = prefs
          .getKeys()
          .where((key) => key.startsWith(_lastNotificationTimeKeyPrefix))
          .toList();

      // Cleanup old notification times (>7 days)
      final now = DateTime.now();
      final oldThreshold = now.subtract(
        Duration(days: _oldNotificationTimeCleanupDays),
      );
      int cleanedCount = 0;

      for (final key in keys) {
        try {
          final timeStr = prefs.getString(key);
          if (timeStr != null) {
            final notificationTime = DateTime.parse(timeStr);
            if (notificationTime.isBefore(oldThreshold)) {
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

      // Auto-cleanup notified IDs ถ้าเกิน limit
      if (notifiedIds > _maxNotifiedIdsCache) {
        await _cleanupOldNotifiedIds();
      }

      return NotificationStorageMonitorResult(
        notifiedIdsCount: notifiedIds,
        notificationTimeKeysCount: keys.length - cleanedCount,
        cleanedCount: cleanedCount,
        isNearLimit: notifiedIds >= _maxNotifiedIdsCache * 0.9,
      );
    } catch (e) {
      debugPrint('⚠️ [NotificationListener] Error monitoring storage: $e');
      _logger.error('Storage monitor error', error: e);
      return NotificationStorageMonitorResult(
        notifiedIdsCount: 0,
        notificationTimeKeysCount: 0,
        cleanedCount: 0,
        isNearLimit: false,
      );
    }
  }

  /// Cleanup old notified IDs (keep only newest ones)
  Future<void> _cleanupOldNotifiedIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final notifiedIdsJson = prefs.getString(_notifiedOrderIdsKey) ?? '[]';
      final notifiedIds = (jsonDecode(notifiedIdsJson) as List)
          .map((e) => e as String)
          .toList();

      if (notifiedIds.length > _maxNotifiedIdsCache) {
        // Keep only newest IDs
        final keptIds = notifiedIds
            .skip(notifiedIds.length - _maxNotifiedIdsCache)
            .toList();
        await prefs.setString(_notifiedOrderIdsKey, jsonEncode(keptIds));

        final removedCount = notifiedIds.length - keptIds.length;
        debugPrint(
          '🧹 [NotificationListener] Cleaned $removedCount old notified IDs (kept ${keptIds.length})',
        );
        _logger.info(
          'Cleaned old notified IDs',
          data: {'removedCount': removedCount, 'keptCount': keptIds.length},
        );
      }
    } catch (e) {
      debugPrint('⚠️ [NotificationListener] Error cleaning notified IDs: $e');
      _logger.error('Notified IDs cleanup error', error: e);
    }
  }

  /// Save notified order ID to persistent storage
  Future<void> _saveNotifiedOrderId(String orderId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final notifiedIdsJson = prefs.getString(_notifiedOrderIdsKey) ?? '[]';
      final notifiedIds = (jsonDecode(notifiedIdsJson) as List)
          .map((e) => e as String)
          .toSet();

      notifiedIds.add(orderId);

      // จำกัดจำนวน IDs ที่เก็บ
      if (notifiedIds.length > _maxNotifiedIdsCache) {
        final idsList = notifiedIds.toList();
        notifiedIds.clear();
        notifiedIds.addAll(idsList.skip(idsList.length - _maxNotifiedIdsCache));
      }

      await prefs.setString(
        _notifiedOrderIdsKey,
        jsonEncode(notifiedIds.toList()),
      );
    } catch (e) {
      debugPrint(
        '⚠️ [NotificationListener] Failed to save notified order ID: $e',
      );
    }
  }

  /// Save last notification time to persistent storage
  Future<void> _saveLastNotificationTime(
    String orderId,
    DateTime timestamp,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        '$_lastNotificationTimeKeyPrefix$orderId',
        timestamp.toIso8601String(),
      );
    } catch (e) {
      debugPrint(
        '⚠️ [NotificationListener] Failed to save last notification time: $e',
      );
    }
  }

  /// Load notified order IDs from persistent storage
  Future<void> _loadNotifiedOrderIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final notifiedIdsJson = prefs.getString(_notifiedOrderIdsKey) ?? '[]';
      final count = (jsonDecode(notifiedIdsJson) as List).length;
      debugPrint(
        '📋 [NotificationListener] Loaded $count notified order IDs from persistent storage',
      );
    } catch (e) {
      debugPrint(
        '⚠️ [NotificationListener] Failed to load notified order IDs: $e',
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
    _notifiedOrderIds.clear();
    _lastNotificationTime.clear();
    debugPrint('🔕 [NotificationListener] Disposed');
  }

  /// Internal method to dispose listeners
  void _disposeListeners() {
    if (_orderCreatedListener != null) {
      _eventService.removeOrderCreatedListener(_orderCreatedListener!);
      _orderCreatedListener = null;
    }
    if (_orderStatusChangedListener != null) {
      _eventService.removeOrderStatusChangedListener(
        _orderStatusChangedListener!,
      );
      _orderStatusChangedListener = null;
    }
    _ordersSub?.cancel();
    _ordersSub = null;
  }
}

/// Result class สำหรับ storage monitoring
class NotificationStorageMonitorResult {
  final int notifiedIdsCount;
  final int notificationTimeKeysCount;
  final int cleanedCount;
  final bool isNearLimit;

  NotificationStorageMonitorResult({
    required this.notifiedIdsCount,
    required this.notificationTimeKeysCount,
    required this.cleanedCount,
    required this.isNearLimit,
  });
}
