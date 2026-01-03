import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'dart:async';
import 'tts_service.dart';
import 'database_service.dart';
import '../models/order_model.dart';

// Conditional imports for platform-specific code
import 'notification_web_stub.dart'
    if (dart.library.html) 'notification_web.dart'
    if (dart.library.io) 'notification_io.dart';

// Conditional import for Platform (only available on mobile)
import 'platform_stub.dart' if (dart.library.io) 'dart:io' show Platform;

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();
  bool _isInitialized = false;
  // [DEPRECATED] Legacy fields - kept for backward compatibility but not used
  // Use NotificationListener instead for order notifications
  @Deprecated('Use NotificationListener instead')
  StreamSubscription<List<OrderModel>>? _orderListener;
  
  @Deprecated('Use NotificationListener instead')
  final Set<String> _notifiedOrderIds = {};
  
  @Deprecated('Use NotificationListener instead')
  String? _currentRestaurantId;
  
  @Deprecated('Use OrderPrintListener instead')
  Future<bool> Function(OrderModel)? _onNewOrderCallback;

  // [DEPRECATED] Legacy print tracking - kept for backward compatibility
  @Deprecated('Use OrderPrintListener instead')
  final Set<String> _printingOrderIds = {};
  
  @Deprecated('Use OrderPrintListener instead')
  final Map<String, DateTime> _lastPrintTime = {};
  
  @Deprecated('Use OrderPrintListener instead')
  static const Duration _printDebounceDuration = Duration(milliseconds: 500);

  Future<void> initialize() async {
    if (_isInitialized) return;

    // Web: Request browser notification permission
    if (kIsWeb) {
      await requestWebNotificationPermission();
    }

    // Request permissions for Android (ALL versions)
    // This will work for both Android 13+ (shows dialog) and older versions (works by default)
    if (!kIsWeb) {
      await _requestAndroidPermissions();
    }

    // Create notification channels for Android
    if (!kIsWeb) {
      try {
        // ignore: undefined_identifier
        // ignore: undefined_class
        if (Platform.isAndroid) {
          // CRITICAL: Channel importance must match notification importance
          // Use max importance to ensure pop-up appears
          const ordersChannel = AndroidNotificationChannel(
            'orders',
            'Thungthong - ออเดอร์',
            description: 'การแจ้งเตือนออเดอร์ใหม่จาก Thungthong',
            importance: Importance.max, // Must match notification importance
            playSound: false, // No beep sound, only TTS
            enableVibration: true,
          );

          const feedChannel = AndroidNotificationChannel(
            'feed',
            'Thungthong - Feed',
            description: 'การแจ้งเตือนจาก Feed ของ Thungthong',
            importance: Importance.defaultImportance,
            playSound: true,
            enableVibration: true,
          );

          final androidImplementation = _notifications
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >();

          await androidImplementation?.createNotificationChannel(ordersChannel);
          await androidImplementation?.createNotificationChannel(feedChannel);
        }
      } catch (e) {
        // Platform not available (web) - ignore
      }
    }

    const androidSettings = AndroidInitializationSettings(
      '@drawable/notification_icon', // ใช้ notification icon แยกต่างหาก
    );
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _notifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (details) {
        // Handle notification tap
      },
    );

    _isInitialized = true;
  }

  Future<void> _requestAndroidPermissions() async {
    if (kIsWeb) return;

    try {
      // Use Platform from dart:io (only available on mobile)
      // ignore: undefined_identifier
      // ignore: undefined_class
      if (Platform.isAndroid) {
        final androidImplementation = _notifications
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();

        if (androidImplementation != null) {
          // Request notification permission for ALL Android versions
          // For Android 13+ (API 33+), this will show permission dialog
          // For Android < 13, notifications work by default (no permission needed)
          try {
            final granted = await androidImplementation
                .requestNotificationsPermission();
            debugPrint('📱 Android notification permission result: $granted');

            if (granted == true) {
              debugPrint('✅ Notification permission granted');
            } else if (granted == false) {
              debugPrint('❌ Notification permission denied');
            } else {
              // For Android < 13, this may return null (permission not needed)
              debugPrint(
                'ℹ️ Notification permission not required (Android < 13)',
              );
            }
          } catch (e) {
            // For Android < 13, requestNotificationsPermission may throw error
            // This is normal - notifications work by default on older Android
            debugPrint('ℹ️ Permission request not needed (Android < 13): $e');
          }
        } else {
          debugPrint('⚠️ Android notification implementation not available');
        }
      }
    } catch (e) {
      // Platform not available (web) - ignore
      debugPrint('Android permission request error: $e');
    }
  }

  Future<void> notifyNewOrder({
    required String restaurantId,
    required String tableNumber,
    required double totalPrice,
  }) async {
    await initialize();

    // Show notification pop-up IMMEDIATELY (don't wait for sound)
    // Use unique ID based on timestamp to allow multiple notifications
    final notificationId = DateTime.now().millisecondsSinceEpoch.remainder(
      1000000,
    );

    final androidDetails = AndroidNotificationDetails(
      'orders', // Must match channel ID
      'Thungthong - ออเดอร์',
      channelDescription: 'การแจ้งเตือนออเดอร์ใหม่จาก Thungthong',
      importance: Importance.max, // Max importance for pop-up
      priority: Priority.max, // Max priority for immediate display
      playSound: false, // No beep sound, only TTS
      enableVibration: true,
      showWhen: true,
      enableLights: true,
      color: const Color(0xFFFF5722), // deepOrange color
      icon: '@drawable/notification_icon', // ใช้ ThungThong icon
      styleInformation: BigTextStyleInformation(
        'โต๊ะ $tableNumber - ${totalPrice.toStringAsFixed(2)} บาท',
        contentTitle: 'มีออเดอร์ใหม่!',
        summaryText: 'Thungthong',
      ),
      // CRITICAL: Add fullScreenIntent for heads-up notification
      fullScreenIntent:
          false, // Set to true if you want full screen on lock screen
      category: AndroidNotificationCategory.message,
      visibility: NotificationVisibility.public,
      ongoing: false,
      autoCancel: true,
      channelShowBadge: true,
      ticker: 'มีออเดอร์ใหม่!',
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true, // Show pop-up alert
      presentBadge: true,
      presentSound: true, // Enable sound for iOS (works automatically)
      interruptionLevel:
          InterruptionLevel.critical, // Critical for immediate pop-up
      // Use default sound (iOS will play default notification sound automatically)
      // For custom sound, you would need to add a sound file to iOS bundle
    );

    final details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    // Show notification pop-up immediately
    // This works for ALL Android versions:
    // - Android 13+: Requires permission (requested in initialize)
    // - Android < 13: Works by default (no permission needed)
    try {
      if (kIsWeb) {
        // Web: Use browser notification API
        await showWebNotification(
          'มีออเดอร์ใหม่!',
          'โต๊ะ $tableNumber - ${totalPrice.toStringAsFixed(2)} บาท',
        );
        debugPrint('✅ Web notification shown');
      } else {
        // Mobile: Use flutter_local_notifications
        // Show notification - works on ALL Android versions
        try {
          await _notifications.show(
            notificationId,
            'มีออเดอร์ใหม่!',
            'โต๊ะ $tableNumber - ${totalPrice.toStringAsFixed(2)} บาท',
            details,
          );
          debugPrint('✅ Mobile notification shown (ID: $notificationId)');
        } catch (showError) {
          debugPrint('❌ Error showing notification: $showError');
          // Try to show again without await (non-blocking)
          // This ensures notification attempts even if first try fails
          _notifications
              .show(
                notificationId,
                'มีออเดอร์ใหม่!',
                'โต๊ะ $tableNumber - ${totalPrice.toStringAsFixed(2)} บาท',
                details,
              )
              .catchError((e) {
                debugPrint('❌ Notification show failed completely: $e');
              });
        }
      }
    } catch (e, stackTrace) {
      debugPrint('❌ Error showing notification: $e');
      debugPrint('Stack trace: $stackTrace');
    }

    // CRITICAL FIX: Run TTS in background but ensure it actually starts
    // Don't await to not block notification, but ensure it executes
    // Use unawaited pattern to run async without blocking
    Future.microtask(() async {
      try {
        await speakOrderNotification(tableNumber);
      } catch (e) {
        debugPrint('❌ Error in speakOrderNotification: $e');
      }
    });
  }

  Future<void> speakOrderNotification(String tableNumber) async {
    // Play TTS only (no beep sound)
    // CRITICAL: Ensure TTS actually plays by properly awaiting and handling errors
    try {
      debugPrint('🔊 Starting TTS: ออเดอร์มาแล้ว');

      // Ensure TTS service is ready before speaking
      await Future.delayed(const Duration(milliseconds: 100));

      // Speak the text and await completion
      await TtsService.speak('ออเดอร์มาแล้ว', language: 'th-TH');

      debugPrint('✅ TTS completed successfully');
    } catch (e, stackTrace) {
      debugPrint('❌ TTS error: $e');
      debugPrint('Stack trace: $stackTrace');

      // Try again after a short delay
      try {
        debugPrint('🔄 Retrying TTS...');
        await Future.delayed(const Duration(milliseconds: 500));
        await TtsService.speak('ออเดอร์มาแล้ว', language: 'th-TH');
        debugPrint('✅ TTS retry completed');
      } catch (e2) {
        debugPrint('❌ TTS retry also failed: $e2');
      }
    }
  }

  Future<void> notifyFeedActivity({
    required String title,
    required String body,
  }) async {
    await initialize();

    const androidDetails = AndroidNotificationDetails(
      'feed',
      'Thungthong - Feed',
      channelDescription: 'การแจ้งเตือนจาก Feed ของ Thungthong',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
      playSound: true,
      enableVibration: true,
      icon: '@drawable/notification_icon', // ใช้ ThungThong icon
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _notifications.show(
      DateTime.now().millisecondsSinceEpoch.remainder(100000),
      title,
      body,
      details,
    );
  }

  /// แสดงการแจ้งเตือนทั่วไป (สำหรับสต๊อกและอื่นๆ)
  Future<void> showNotification({
    required String title,
    required String body,
    String? payload,
  }) async {
    await initialize();

    const androidDetails = AndroidNotificationDetails(
      'orders',
      'Thungthong - ออเดอร์',
      channelDescription: 'การแจ้งเตือนจาก Thungthong',
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
      channelShowBadge: true,
      icon: '@drawable/notification_icon', // ใช้ ThungThong icon
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
      interruptionLevel: InterruptionLevel.active,
    );

    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    final notificationId = payload != null
        ? payload.hashCode.abs()
        : DateTime.now().millisecondsSinceEpoch.remainder(100000);

    try {
      if (kIsWeb) {
        await showWebNotification(title, body);
      } else {
        await _notifications.show(notificationId, title, body, details);
      }
    } catch (e) {
      debugPrint('❌ Error showing notification: $e');
    }
  }

  /// [DEPRECATED] Set callback for auto-printing when new order arrives
  /// @deprecated Use OrderPrintListener instead (event-based architecture)
  @Deprecated('Use OrderPrintListener instead - this method will be removed in future versions')
  void setAutoPrintCallback(Future<bool> Function(OrderModel) callback) {
    debugPrint('⚠️ [DEPRECATED] setAutoPrintCallback is deprecated - use OrderPrintListener instead');
    _onNewOrderCallback = callback;
    debugPrint('🖨️ ตั้งค่าการพิมพ์อัตโนมัติแล้ว');
  }

  /// [DEPRECATED] Remove auto-print callback
  /// @deprecated Use OrderPrintListener instead (event-based architecture)
  @Deprecated('Use OrderPrintListener instead - this method will be removed in future versions')
  void removeAutoPrintCallback() {
    debugPrint('⚠️ [DEPRECATED] removeAutoPrintCallback is deprecated - use OrderPrintListener instead');
    _onNewOrderCallback = null;
    debugPrint('🖨️ ยกเลิกการพิมพ์อัตโนมัติแล้ว');
  }

  /// [DEPRECATED] Start listening for new orders for a restaurant
  /// @deprecated Use NotificationListener instead (event-based architecture)
  /// This method is kept for backward compatibility but will be removed in future versions
  @Deprecated('Use NotificationListener instead - this method will be removed in future versions')
  void startOrderListener(String restaurantId) {
    debugPrint('⚠️ [DEPRECATED] startOrderListener is deprecated - use NotificationListener instead');
    // Don't setup again if already listening to the same restaurant
    if (_currentRestaurantId == restaurantId && _orderListener != null) {
      debugPrint(
        '🔔 Order listener already active for restaurant: $restaurantId',
      );
      return;
    }

    // Stop existing listener
    stopOrderListener();
    _currentRestaurantId = restaurantId;

    // Clear notified order IDs when starting new listener
    // This ensures we can detect new orders even if they have the same ID pattern
    _notifiedOrderIds.clear();
    debugPrint(
      '🔔 Starting global order listener for restaurant: $restaurantId (cleared ${_notifiedOrderIds.length} old IDs)',
    );

    // Track if this is the first load to avoid notifying existing orders
    bool isFirstLoad = true;
    DateTime? firstLoadTime;

    // Listen to pending orders stream for real-time notifications
    // This works globally - no matter which screen the user is on
    _orderListener = DatabaseService()
        .getPendingOrdersByRestaurant(restaurantId)
        .listen(
          (orders) {
            final currentOrderIds = orders.map((o) => o.id).toSet();

            // On first load, just record the order IDs without notifying
            // This prevents notifying about orders that already existed when listener started
            // แต่ถ้าออเดอร์ใหม่ถูกสร้างหลังจาก listener เริ่มแล้ว (ภายใน 1 วินาที) จะถือว่าเป็นออเดอร์ใหม่
            if (isFirstLoad) {
              firstLoadTime = DateTime.now();
              _notifiedOrderIds.addAll(currentOrderIds);
              isFirstLoad = false;
              debugPrint(
                '📋 Initial load: ${orders.length} pending orders (no notification)',
              );
              return;
            }

            // ตรวจสอบออเดอร์ที่ถูกสร้างหลังจาก listener เริ่ม (ภายใน 1 วินาที) - ถือว่าเป็นออเดอร์ใหม่
            if (firstLoadTime != null) {
              final timeSinceFirstLoad = DateTime.now().difference(
                firstLoadTime!,
              );
              if (timeSinceFirstLoad < const Duration(seconds: 1)) {
                // ยังอยู่ในช่วง 1 วินาทีแรก - ตรวจสอบออเดอร์ที่ถูกสร้างหลังจาก listener เริ่ม
                for (final order in orders) {
                  if (!_notifiedOrderIds.contains(order.id)) {
                    final orderAge = DateTime.now().difference(order.createdAt);
                    // ถ้าออเดอร์ถูกสร้างหลังจาก listener เริ่ม (หรืออายุน้อยกว่า 2 วินาที) ถือว่าเป็นออเดอร์ใหม่
                    if (orderAge < const Duration(seconds: 2)) {
                      _notifiedOrderIds.add(order.id);

                      // 📊 LOG: วัดเวลาที่ใช้ในการส่งข้อมูลจากลูกค้าไปหาร้านค้า
                      final now = DateTime.now();
                      final timeToReceive = now.difference(order.createdAt);
                      final timeToReceiveSeconds =
                          timeToReceive.inMilliseconds / 1000.0;
                      debugPrint(
                        '📡 [Order Delivery Time] ออเดอร์ ${order.id} (โต๊ะ ${order.tableNumber})',
                      );
                      debugPrint(
                        '   ⏰ สร้างเมื่อ: ${order.createdAt.toString().substring(11, 19)}',
                      );
                      debugPrint(
                        '   ⏰ รับเมื่อ: ${now.toString().substring(11, 19)}',
                      );
                      debugPrint(
                        '   ⚡ ใช้เวลา: ${timeToReceiveSeconds.toStringAsFixed(2)} วินาที',
                      );
                      if (timeToReceiveSeconds > 2.0) {
                        debugPrint(
                          '   ⚠️ ใช้เวลานานเกินไป! (มากกว่า 2 วินาที)',
                        );
                      } else {
                        debugPrint('   ✅ เร็วมาก!');
                      }

                      try {
                        notifyNewOrder(
                          restaurantId: restaurantId,
                          tableNumber: order.tableNumber,
                          totalPrice: order.totalPrice,
                        );
                      } catch (e) {
                        debugPrint('❌ Error playing notification sound: $e');
                      }
                      debugPrint(
                        '🚨 New order detected (within first second): ${order.id} - Table ${order.tableNumber}',
                      );
                      _handleAutoPrint(order);
                    }
                  }
                }
                return;
              } else {
                // ผ่าน 1 วินาทีแล้ว - ปิดการตรวจสอบพิเศษ
                firstLoadTime = null;
              }
            }

            // Check for new orders that we haven't notified yet
            for (final order in orders) {
              if (!_notifiedOrderIds.contains(order.id)) {
                // This is a new order - notify immediately
                _notifiedOrderIds.add(order.id);

                // 📊 LOG: วัดเวลาที่ใช้ในการส่งข้อมูลจากลูกค้าไปหาร้านค้า
                final now = DateTime.now();
                final timeToReceive = now.difference(order.createdAt);
                final timeToReceiveSeconds =
                    timeToReceive.inMilliseconds / 1000.0;
                debugPrint(
                  '📡 [Order Delivery Time] ออเดอร์ ${order.id} (โต๊ะ ${order.tableNumber})',
                );
                debugPrint(
                  '   ⏰ สร้างเมื่อ: ${order.createdAt.toString().substring(11, 19)}',
                );
                debugPrint(
                  '   ⏰ รับเมื่อ: ${now.toString().substring(11, 19)}',
                );
                debugPrint(
                  '   ⚡ ใช้เวลา: ${timeToReceiveSeconds.toStringAsFixed(2)} วินาที',
                );
                if (timeToReceiveSeconds > 2.0) {
                  debugPrint('   ⚠️ ใช้เวลานานเกินไป! (มากกว่า 2 วินาที)');
                } else {
                  debugPrint('   ✅ เร็วมาก!');
                }

                // Play sound immediately - works from any screen!
                try {
                  notifyNewOrder(
                    restaurantId: restaurantId,
                    tableNumber: order.tableNumber,
                    totalPrice: order.totalPrice,
                  );
                } catch (e) {
                  debugPrint('❌ Error playing notification sound: $e');
                  // ไม่ throw - แค่ log error
                }

                debugPrint(
                  '🚨 New order detected globally: ${order.id} - Table ${order.tableNumber}',
                );

                // พิมพ์บิลอัตโนมัติ (ถ้ามี callback) - ป้องกัน duplicate และ debounce
                _handleAutoPrint(order);
              }
            }

            // Clean up old order IDs that are no longer in pending list
            // This allows re-notification if the same order comes back
            _notifiedOrderIds.removeWhere(
              (id) => !currentOrderIds.contains(id),
            );
          },
          onError: (error) {
            debugPrint('❌ Error in global order listener: $error');
          },
        );
  }

  /// Stop listening for new orders
  /// [DEPRECATED] Stop order listener
  /// @deprecated Use NotificationListener instead
  @Deprecated('Use NotificationListener instead - this method will be removed in future versions')
  void stopOrderListener() {
    debugPrint('⚠️ [DEPRECATED] stopOrderListener is deprecated - use NotificationListener instead');
    _orderListener?.cancel();
    _orderListener = null;
    _currentRestaurantId = null;
    // Don't clear _notifiedOrderIds here - keep them in case listener restarts
    debugPrint('🔕 Stopped global order listener');
  }

  /// [DEPRECATED] Reset notified order IDs
  /// @deprecated Use NotificationListener instead
  @Deprecated('Use NotificationListener instead - this method will be removed in future versions')
  void resetNotifiedOrders() {
    debugPrint('⚠️ [DEPRECATED] resetNotifiedOrders is deprecated - use NotificationListener instead');
    final count = _notifiedOrderIds.length;
    _notifiedOrderIds.clear();
    _printingOrderIds.clear();
    _lastPrintTime.clear();
    debugPrint('🔄 Reset notified order IDs (cleared $count IDs)');
  }

  /// [DEPRECATED] จัดการการพิมพ์อัตโนมัติ
  /// @deprecated Use OrderPrintListener instead (event-based architecture)
  @Deprecated('Use OrderPrintListener instead - this method will be removed in future versions')
  void _handleAutoPrint(OrderModel order) {
    // ตรวจสอบว่ามี callback หรือไม่
    if (_onNewOrderCallback == null) {
      debugPrint('⚠️ [AutoPrint] ไม่มี callback สำหรับพิมพ์อัตโนมัติ');
      return;
    }

    // ตรวจสอบ order ID
    if (order.id.isEmpty) {
      debugPrint('⚠️ [AutoPrint] ออเดอร์ไม่มี ID - ข้ามการพิมพ์');
      return;
    }

    // ป้องกันการพิมพ์ซ้ำ (ถ้ากำลังพิมพ์อยู่แล้ว) - ใช้ in-memory set
    if (_printingOrderIds.contains(order.id)) {
      debugPrint(
        '⚠️ [AutoPrint] ออเดอร์ ${order.id} กำลังพิมพ์อยู่แล้ว - ข้ามการพิมพ์ซ้ำ',
      );
      return;
    }

    // Debounce: ตรวจสอบว่าพิมพ์ออเดอร์นี้ไปแล้วเร็วเกินไปหรือไม่ (in-memory)
    final lastPrintTime = _lastPrintTime[order.id];
    if (lastPrintTime != null) {
      final timeSinceLastPrint = DateTime.now().difference(lastPrintTime);
      if (timeSinceLastPrint < _printDebounceDuration) {
        debugPrint(
          '⚠️ [AutoPrint] ออเดอร์ ${order.id} พิมพ์ไปแล้วเมื่อ ${timeSinceLastPrint.inSeconds} วินาทีที่แล้ว - ข้าม (debounce)',
        );
        return;
      }
    }

    // ตรวจสอบ order status (พิมพ์เฉพาะ pending)
    if (order.status != OrderStatus.pending) {
      debugPrint(
        '⚠️ [AutoPrint] ออเดอร์ ${order.id} ไม่ใช่ pending (status: ${order.status}) - ข้ามการพิมพ์',
      );
      return;
    }

    // หมายเหตุ: ไม่ตรวจสอบ order.printedAt เพราะ order จาก stream อาจยังไม่ update
    // จะใช้ Firestore transaction ใน markOrderAsPrinted() เพื่อตรวจสอบและ set printedAt จาก Firestore โดยตรง

    // เริ่มพิมพ์ (เพิ่มเข้า queue)
    _printingOrderIds.add(order.id);
    _lastPrintTime[order.id] = DateTime.now();

    // เรียก callback แบบ async (ไม่ block) - ใช้ Future.microtask เพื่อให้ทำงานทันที
    Future.microtask(() async {
      try {
        debugPrint(
          '🖨️ [AutoPrint] เริ่มพิมพ์บิลอัตโนมัติสำหรับออเดอร์: ${order.id}',
        );

        // 📊 LOG: วัดเวลาจากการได้รับออเดอร์ถึงเริ่มพิมพ์
        final autoPrintStartTime = DateTime.now();
        final timeFromOrderToPrint = autoPrintStartTime.difference(
          order.createdAt,
        );
        final timeFromOrderToPrintSeconds =
            timeFromOrderToPrint.inMilliseconds / 1000.0;
        debugPrint(
          '   ⏰ เวลาจากออเดอร์ถึงเริ่มพิมพ์: ${timeFromOrderToPrintSeconds.toStringAsFixed(2)} วินาที',
        );

        // เรียก callback เพื่อตรวจสอบและพิมพ์
        // Callback จะตรวจสอบว่ามี printer ที่สามารถพิมพ์ได้จริงหรือไม่
        // และจะ return true ถ้าพิมพ์สำเร็จ, false ถ้าข้าม (ไม่มี printer หรือพิมพ์ไม่ได้)
        final printSucceeded = await _onNewOrderCallback!(order);

        if (!printSucceeded) {
          debugPrint(
            '⚠️ [AutoPrint] ออเดอร์ ${order.id} ไม่สามารถพิมพ์ได้ (ไม่มี printer หรือข้าม) - ไม่ mark เป็น printed',
          );
          return; // ไม่ mark เป็น printed เพราะพิมพ์ไม่ได้จริง
        }

        // พิมพ์สำเร็จ - ใช้ Firestore transaction เพื่อ mark order as printed (ป้องกันการพิมพ์ซ้ำจากหลายเครื่อง)
        // Transaction จะตรวจสอบ printedAt จาก Firestore โดยตรง และ set ถ้ายังไม่มี
        // ถ้า printedAt มีแล้ว → return false (เครื่องอื่นพิมพ์ไปแล้ว - ไม่ควรเกิดขึ้นเพราะ callback return true แล้ว)
        // ถ้า printedAt ยังไม่มี → set และ return true (เครื่องนี้พิมพ์สำเร็จแล้ว)
        final databaseService = DatabaseService();
        final marked = await databaseService.markOrderAsPrinted(order.id);

        if (!marked) {
          debugPrint(
            '⚠️ [AutoPrint] ออเดอร์ ${order.id} ถูก mark เป็น printed แล้วโดยเครื่องอื่น (race condition)',
          );
        } else {
          debugPrint(
            '✅ [AutoPrint] Mark ออเดอร์ ${order.id} เป็น printed สำเร็จ',
          );
        }

        debugPrint('✅ [AutoPrint] พิมพ์และ mark ออเดอร์ ${order.id} เรียบร้อย');
      } catch (e, stackTrace) {
        debugPrint('❌ [AutoPrint] เกิดข้อผิดพลาดในการพิมพ์อัตโนมัติ: $e');
        debugPrint('   Stack trace: $stackTrace');
        // ไม่ throw error - แค่ log
      } finally {
        // ลบออกจาก queue หลังจาก delay สักครู่ (ให้เวลา printer ทำงาน)
        // ลด delay จาก 5 วินาทีเป็น 2 วินาทีเพื่อให้เร็วขึ้น
        Future.delayed(const Duration(seconds: 2), () {
          _printingOrderIds.remove(order.id);
          debugPrint('🧹 [AutoPrint] ลบออเดอร์ ${order.id} ออกจาก queue');
        });
      }
    });
  }
}
