import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:convert';
import '../models/order_model.dart';
import 'order_event_service.dart';
import 'database_service.dart';
import 'printer_service.dart';
import '../models/printer_model.dart';
import '../models/restaurant_model.dart';
import 'printer_repository.dart';
import 'network_service.dart';
import 'offline_queue_service.dart';
import 'logger_service.dart';

/// Listener สำหรับพิมพ์บิลอัตโนมัติเมื่อ order ถูกสร้าง
/// Decoupled จาก Order creation - ใช้ event system แทน
class OrderPrintListener {
  static final OrderPrintListener _instance = OrderPrintListener._internal();
  factory OrderPrintListener() => _instance;
  OrderPrintListener._internal();

  final OrderEventService _eventService = OrderEventService();
  final DatabaseService _databaseService = DatabaseService();
  final PrinterRepository _printerRepository = PrinterRepository();
  final PrinterService _printerService = PrinterService();
  final NetworkService _networkService = NetworkService();
  final OfflineQueueService _offlineQueueService = OfflineQueueService();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  String? _restaurantId;
  RestaurantModel? _restaurant;
  List<PrinterDevice> _printers = [];
  StreamSubscription<List<PrinterDevice>>? _printerSub;
  StreamSubscription<RestaurantModel?>? _restaurantSub;
  StreamSubscription<List<OrderModel>>?
  _ordersSub; // Firestore stream สำหรับ backup

  // สำหรับป้องกันการพิมพ์ซ้ำ (in-memory - สำหรับ session ปัจจุบัน)
  final Set<String> _printingOrderIds = {};

  // Removed persistent storage constants - ใช้ Firestore printedAt เป็น Single Source of Truth

  // Retry configuration
  static const _maxTransactionRetries = 3;
  static const _transactionRetryDelay = Duration(milliseconds: 300);
  static const _maxPrintRetries = 2;
  static const _printRetryDelay = Duration(seconds: 1);
  static const _networkCheckTimeout = Duration(
    milliseconds: 500,
  ); // ลดจาก 5 วินาทีเป็น 0.5 วินาที

  // Callback สำหรับ alert user (optional - set จาก UI)
  void Function(String message, {String? details})? onPrintErrorAlert;

  // Printer assignment tracking (reserved for future round-robin if needed)
  // int _lastAssignedPrinterIndex = 0;

  bool _isInitialized = false;
  void Function(OrderCreatedEvent)? _eventListener;

  // Cleanup flag เพื่อป้องกัน listener ซ้ำ
  bool _isDisposed = false;

  /// Initialize listener สำหรับร้านนี้
  /// ต้องเรียกเมื่อ restaurant login หรือเปลี่ยนร้าน
  Future<void> initialize(String? restaurantId) async {
    // ถ้า restaurantId เดิมและยังไม่ถูก dispose ไม่ต้อง initialize ใหม่
    if (_restaurantId == restaurantId && _isInitialized && !_isDisposed) {
      debugPrint(
        '🖨️ [OrderPrintListener] Already initialized for restaurant: $restaurantId',
      );
      return;
    }

    // Cleanup old listener ก่อน (ป้องกัน listener ซ้ำ)
    if (_isInitialized) {
      _internalDispose(keepRestaurantId: restaurantId == _restaurantId);
    }

    _isDisposed = false;

    _restaurantId = restaurantId;

    if (restaurantId == null) {
      debugPrint(
        '🖨️ [OrderPrintListener] Restaurant ID is null - listener disabled',
      );
      return;
    }

    debugPrint(
      '🖨️ [OrderPrintListener] Initializing for restaurant: $restaurantId',
    );

    // Load restaurant data
    _restaurant = await _databaseService.getRestaurant(restaurantId);
    if (_restaurant == null) {
      debugPrint('⚠️ [OrderPrintListener] Restaurant not found: $restaurantId');
      return;
    }

    // Setup printer stream (real-time sync)
    _printerSub = _printerRepository
        .streamPrinters(restaurantId)
        .listen(
          (printers) {
            // บนเว็บ: กรอง network printers ออก (เพราะไม่รองรับบนเว็บ)
            if (kIsWeb) {
              _printers = printers
                  .where(
                    (printer) =>
                        printer.connectionType != PrinterConnectionType.network,
                  )
                  .toList();
            } else {
              _printers = printers;
            }
            debugPrint(
              '🖨️ [OrderPrintListener] Printers updated: ${_printers.length} printers',
            );
          },
          onError: (error) {
            debugPrint(
              '❌ [OrderPrintListener] Error in printer stream: $error',
            );
          },
        );

    // Setup restaurant stream (real-time sync)
    _restaurantSub = _databaseService
        .streamRestaurant(restaurantId)
        .listen(
          (restaurant) {
            _restaurant = restaurant;
            debugPrint('🖨️ [OrderPrintListener] Restaurant data updated');
          },
          onError: (error) {
            debugPrint(
              '❌ [OrderPrintListener] Error in restaurant stream: $error',
            );
          },
        );

    // Subscribe to order created events (ป้องกัน listener ซ้ำ)
    // Event system ทำงานเฉพาะใน client เดียวกัน - ใช้สำหรับ local order creation
    if (_eventListener == null) {
      _eventListener = (event) => _handleOrderCreated(event);
      _eventService.onOrderCreated(_eventListener!);
      debugPrint(
        '✅ [OrderPrintListener] Subscribed to order events (local) for restaurant: $restaurantId',
      );
    } else {
      debugPrint(
        '⚠️ [OrderPrintListener] Event listener already exists - skipping duplicate subscription',
      );
      // Re-subscribe ใหม่เพื่อให้แน่ใจว่า listener ยังทำงาน
      _eventService.onOrderCreated(_eventListener!);
      debugPrint('🔄 [OrderPrintListener] Re-subscribed to order events');
    }

    // CRITICAL: Listen to Firestore stream สำหรับรับ orders จาก clients อื่น (web, mobile อื่น)
    // วิธีนี้ทำงานข้าม clients ได้ แม้ว่า order จะถูกสร้างจาก web browser
    _ordersSub = _databaseService
        .getPendingOrdersByRestaurant(restaurantId)
        .listen(
          (orders) {
            // ตรวจสอบ orders ใหม่ที่ยังไม่ได้พิมพ์
            // ใช้ Firestore printedAt เป็นหลัก - ไม่ใช้ order age check
            for (var order in orders) {
              // Skip ถ้า order นี้พิมพ์ไปแล้ว (printedAt != null) หรือกำลังพิมพ์อยู่
              if (order.status == OrderStatus.pending &&
                  order.printedAt == null &&
                  !_printingOrderIds.contains(order.id)) {
                debugPrint(
                  '📡 [OrderPrintListener] Firestore stream detected new pending order: ${order.id} (printedAt: ${order.printedAt})',
                );
                // สร้าง event เพื่อใช้ logic เดียวกัน
                final event = OrderCreatedEvent(order: order);
                _handleOrderCreated(event);
              }
            }
          },
          onError: (error) {
            debugPrint('❌ [OrderPrintListener] Error in orders stream: $error');
          },
        );
    debugPrint(
      '✅ [OrderPrintListener] Subscribed to Firestore orders stream (cross-client) for restaurant: $restaurantId',
    );

    // ไม่ต้อง load persistent printed IDs - ใช้ Firestore printedAt เป็นหลักเท่านั้น
    // await _loadPrintedOrderIds(); // REMOVED: ใช้ Firestore printedAt แทน

    // Start monitoring tasks (periodic cleanup)
    _startMonitoringTasks();

    _isInitialized = true;
    debugPrint('✅ [OrderPrintListener] Initialized successfully');
  }

  /// Start periodic monitoring tasks
  void _startMonitoringTasks() {
    // Monitor และ cleanup ทุก 1 ชั่วโมง
    Timer.periodic(const Duration(hours: 1), (_) async {
      try {
        // Monitor offline queue
        final queueResult = await monitorOfflineQueue();
        logger.info(
          'Offline queue monitored',
          data: {
            'queueSize': queueResult.queueSize,
            'cleanedCount': queueResult.cleanedCount,
            'oldestItemAgeHours': queueResult.oldestItemAge?.inHours,
          },
        );

        // Removed persistent storage monitoring - ใช้ Firestore printedAt เป็น Single Source of Truth
      } catch (e) {
        logger.error('Monitoring task error', error: e);
      }
    });
  }

  /// Handle order created event
  Future<void> _handleOrderCreated(OrderCreatedEvent event) async {
    final order = event.order;

    debugPrint(
      '🖨️ [OrderPrintListener] Received OrderCreatedEvent for order: ${order.id} (restaurant: ${order.restaurantId})',
    );

    // ตรวจสอบว่า listener ยัง initialize อยู่หรือไม่
    if (!_isInitialized || _isDisposed) {
      debugPrint(
        '⚠️ [OrderPrintListener] Listener not initialized or disposed - skipping print for order: ${order.id}',
      );
      return;
    }

    // ตรวจสอบว่าเป็นออเดอร์ของร้านนี้หรือไม่
    if (order.restaurantId != _restaurantId) {
      debugPrint(
        '⚠️ [OrderPrintListener] Order ${order.id} is not for this restaurant (${order.restaurantId} != $_restaurantId)',
      );
      return;
    }

    // ตรวจสอบ order ID
    if (order.id.isEmpty) {
      debugPrint('⚠️ [OrderPrintListener] Order has no ID - skipping print');
      return;
    }

    // ป้องกันการพิมพ์ซ้ำ (ถ้ากำลังพิมพ์อยู่แล้ว)
    if (_printingOrderIds.contains(order.id)) {
      debugPrint(
        '⚠️ [OrderPrintListener] Order ${order.id} is already printing - skipping duplicate',
      );
      return;
    }

    // ตรวจสอบ Firestore printedAt เป็นหลัก (Single Source of Truth)
    // ไม่ใช้ persistent storage หรือ debounce - ใช้ Firestore transaction เพื่อป้องกันการพิมพ์ซ้ำ
    if (order.printedAt != null) {
      debugPrint(
        '⚠️ [OrderPrintListener] Order ${order.id} already printed (Firestore printedAt: ${order.printedAt}) - skipping',
      );
      return;
    }

    // ตรวจสอบ order status (พิมพ์เฉพาะ pending)
    if (order.status != OrderStatus.pending) {
      debugPrint(
        '⚠️ [OrderPrintListener] Order ${order.id} is not pending (status: ${order.status}) - skipping print',
      );
      return;
    }

    // ตรวจสอบว่ามีเครื่องพิมพ์หรือไม่
    if (_printers.isEmpty) {
      debugPrint(
        '⚠️ [OrderPrintListener] No printers available - skipping print',
      );
      return;
    }

    // ตรวจสอบ restaurant data
    if (_restaurant == null) {
      debugPrint(
        '⚠️ [OrderPrintListener] Restaurant data not loaded - skipping print',
      );
      return;
    }

    // เริ่มพิมพ์ (async, non-blocking)
    _printingOrderIds.add(order.id);

    Future.microtask(() async {
      try {
        debugPrint(
          '🖨️ [OrderPrintListener] Starting auto-print for order: ${order.id}',
        );

        // ใช้ idempotency check - ตรวจสอบว่า order นี้พิมพ์ไปแล้วหรือยัง (ใช้ Firestore transaction with retry)
        // ถ้าเครื่องอื่นพิมพ์ไปแล้ว จะ return false และจะไม่พิมพ์ซ้ำ
        // Firestore transaction เป็น Single Source of Truth - ไม่ใช้ persistent storage
        final canPrint = await _markOrderAsPrintedWithRetry(order.id);

        if (!canPrint) {
          debugPrint(
            '⚠️ [OrderPrintListener] Order ${order.id} already printed by another device (Firestore printedAt exists) - skipping',
          );
          // ไม่ต้อง mark ใน persistent storage - ใช้ Firestore printedAt เป็นหลัก
          return;
        }

        debugPrint(
          '✅ [OrderPrintListener] This device has permission to print order ${order.id}',
        );

        // เลือกเครื่องพิมพ์ที่จะพิมพ์ (printer assignment) - ทำก่อน network check เพื่อความเร็ว
        final printersToPrint = _selectPrinters(order);

        if (printersToPrint.isEmpty) {
          debugPrint(
            '⚠️ [OrderPrintListener] No printers available for order ${order.id}',
          );
          // ถ้าไม่มี printer → rollback Firestore transaction (ลบ printedAt)
          // เพื่อให้ order นี้สามารถพิมพ์ได้อีกครั้ง
          await _rollbackPrintedAt(order.id);
          return;
        }

        // ตรวจสอบว่าเป็น local network printer หรือไม่ (192.168.x.x, 10.x.x.x, 172.16-31.x.x)
        // ถ้าเป็น local network printer ไม่ต้อง check network เพราะเป็น local network อยู่แล้ว
        final isLocalNetworkPrinter = printersToPrint.any((printer) {
          if (printer.connectionType == PrinterConnectionType.network &&
              printer.host != null) {
            final host = printer.host!;
            return host.startsWith('192.168.') ||
                host.startsWith('10.') ||
                (host.startsWith('172.') &&
                    host.split('.').length > 1 &&
                    int.tryParse(host.split('.')[1]) != null &&
                    int.parse(host.split('.')[1]) >= 16 &&
                    int.parse(host.split('.')[1]) <= 31);
          }
          return false;
        });

        // พิมพ์ไปยังเครื่องพิมพ์ที่เลือก (with retry)
        PrintResult result;
        if (isLocalNetworkPrinter) {
          // Local network printer - ข้าม network check และพิมพ์เลย (เร็วกว่า)
          debugPrint(
            '🚀 [OrderPrintListener] Local network printer detected - printing immediately without network check',
          );
          result = await _printToPrintersWithRetry(
            order,
            _restaurant!,
            printersToPrint,
          );
        } else {
          // Non-local printer หรือ PDF printer - ตรวจสอบ network ก่อน (quick check)
          final isConnected = await _checkNetworkWithTimeout();
          if (isConnected) {
            // Online: พิมพ์ตรงๆ (with retry)
            result = await _printToPrintersWithRetry(
              order,
              _restaurant!,
              printersToPrint,
            );
          } else {
            // Offline: เก็บเข้า offline queue
            debugPrint(
              '📡 [OrderPrintListener] Network offline - queueing print for order ${order.id}',
            );
            await _queuePrintJobs(order, printersToPrint);
            result = PrintResult(
              successCount: 0,
              failCount: printersToPrint.length,
              queuedCount: printersToPrint.length,
            );
          }
        }

        if (result.successCount > 0) {
          debugPrint(
            '✅ [OrderPrintListener] Auto-print successful: ${result.successCount} printers, failed: ${result.failCount} printers',
          );
          // พิมพ์สำเร็จแล้ว - Firestore printedAt ถูก set แล้วจาก transaction
          // ไม่ต้อง mark ใน persistent storage - ใช้ Firestore printedAt เป็นหลัก
        } else if (result.queuedCount > 0) {
          debugPrint(
            '📡 [OrderPrintListener] Print queued for ${result.queuedCount} printers (offline)',
          );
          // ยังไม่ mark เพราะยังไม่ได้พิมพ์จริง - จะ mark เมื่อ replay queue สำเร็จ
          // Firestore transaction จะ rollback ถ้าไม่พิมพ์สำเร็จ
        } else {
          debugPrint(
            '⚠️ [OrderPrintListener] Auto-print failed: all ${result.failCount} printers failed',
          );
          // พิมพ์ไม่สำเร็จ → rollback Firestore transaction (ลบ printedAt)
          // เพื่อให้ order นี้สามารถพิมพ์ได้อีกครั้ง
          await _rollbackPrintedAt(order.id);

          // Alert user ถ้ามี print failures
          if (onPrintErrorAlert != null) {
            onPrintErrorAlert!(
              'ไม่สามารถพิมพ์บิลได้สำหรับออเดอร์ ${order.tableNumber}',
              details: 'ระบบจะพยายามพิมพ์อีกครั้งอัตโนมัติ',
            );
          }
        }
      } catch (e, stackTrace) {
        debugPrint('❌ [OrderPrintListener] Error in auto-print: $e');
        debugPrint('   Stack trace: $stackTrace');
        // ไม่ throw error - แค่ log (order flow ต้องไม่พังแม้ printer error)
        // Rollback Firestore transaction (ลบ printedAt) เพื่อให้ retry ได้
        await _rollbackPrintedAt(order.id);

        // Alert user ถ้ามี error
        if (onPrintErrorAlert != null) {
          onPrintErrorAlert!(
            'เกิดข้อผิดพลาดในการพิมพ์บิลสำหรับออเดอร์ ${order.tableNumber}',
            details: 'ระบบจะพยายามพิมพ์อีกครั้งอัตโนมัติ',
          );
        }
      } finally {
        // ลบออกจาก printing queue หลังจาก delay
        Future.delayed(const Duration(seconds: 2), () {
          _printingOrderIds.remove(order.id);
          debugPrint(
            '🧹 [OrderPrintListener] Removed order ${order.id} from printing queue',
          );
        });
      }
    });
  }

  /// เลือกเครื่องพิมพ์ที่จะพิมพ์ (printer assignment logic)
  /// เครื่องที่ชนะ Firestore transaction จะพิมพ์ไปยังทุกเครื่องพิมพ์ที่ autoPrint = true
  List<PrinterDevice> _selectPrinters(OrderModel order) {
    // บนเว็บ: ใช้ทุก printer (จะเปลี่ยนเป็น PDF printing อัตโนมัติใน PrinterService)
    // สำหรับ web, network printer จะถูก convert เป็น PDF printing โดยอัตโนมัติ
    final availablePrinters = _printers;

    if (availablePrinters.isEmpty) {
      debugPrint(
        '⚠️ [OrderPrintListener] No printers available for restaurant: $_restaurantId',
      );
      return [];
    }

    // พิมพ์ไปยังทุกเครื่องพิมพ์ที่ autoPrint = true (ไม่เลือกแค่ primary)
    // เพื่อให้พิมพ์ออกทุกเครื่องพิมพ์ที่เชื่อมต่อ (เช่น 5 เครื่อง = 5 บิล)
    final autoPrintPrinters = availablePrinters
        .where((p) => p.autoPrint)
        .toList();

    if (autoPrintPrinters.isNotEmpty) {
      debugPrint(
        '🖨️ [OrderPrintListener] Printing to ${autoPrintPrinters.length} auto-print printer(s): ${autoPrintPrinters.map((p) => p.name).join(", ")}',
      );
      return autoPrintPrinters;
    }

    // Fallback: ถ้าไม่มี autoPrint printer → ใช้ทุกเครื่องพิมพ์
    debugPrint(
      '🖨️ [OrderPrintListener] No auto-print printer found - using all ${availablePrinters.length} printers',
    );
    return availablePrinters;
  }

  /// พิมพ์ไปยังเครื่องพิมพ์ที่เลือก (with retry)
  Future<PrintResult> _printToPrintersWithRetry(
    OrderModel order,
    RestaurantModel restaurant,
    List<PrinterDevice> printers,
  ) async {
    int successCount = 0;
    int failCount = 0;
    final failedPrinters = <PrinterDevice>[];

    // พิมพ์ไปยังทุกเครื่องพิมพ์พร้อมกัน (isolated error handling)
    final printFutures = printers.map((printer) async {
      try {
        // Retry logic: พยายามพิมพ์สูงสุด _maxPrintRetries ครั้ง
        bool success = false;
        Exception? lastError;

        for (int attempt = 1; attempt <= _maxPrintRetries; attempt++) {
          try {
            await _printerService.printOrder(
              printer: printer,
              order: order,
              restaurant: restaurant,
            );
            success = true;
            successCount++;
            debugPrint(
              '✅ [OrderPrintListener] Printed order ${order.id} to ${printer.name} (attempt $attempt)',
            );
            logger.info(
              'Print successful',
              data: {
                'orderId': order.id,
                'printerId': printer.id,
                'printerName': printer.name,
                'attempt': attempt,
              },
            );
            break;
          } catch (e) {
            lastError = e is Exception ? e : Exception(e.toString());
            debugPrint(
              '⚠️ [OrderPrintListener] Print attempt $attempt failed for ${printer.name}: $e',
            );

            if (attempt < _maxPrintRetries) {
              // Wait before retry
              await Future.delayed(_printRetryDelay);
            }
          }
        }

        if (!success) {
          failCount++;
          failedPrinters.add(printer);
          final errorMsg = lastError?.toString() ?? 'Unknown error';
          debugPrint(
            '❌ [OrderPrintListener] Failed to print to ${printer.name} after $_maxPrintRetries attempts: $errorMsg',
          );

          // Log error to Crashlytics
          logger.error(
            'Print failed after retries',
            data: {
              'orderId': order.id,
              'printerId': printer.id,
              'printerName': printer.name,
              'attempts': _maxPrintRetries,
            },
            error: lastError,
          );
        }

        return success;
      } catch (e, stackTrace) {
        failCount++;
        failedPrinters.add(printer);
        debugPrint(
          '❌ [OrderPrintListener] Unexpected error printing to ${printer.name}: $e',
        );
        logger.error(
          'Unexpected print error',
          data: {
            'orderId': order.id,
            'printerId': printer.id,
            'printerName': printer.name,
          },
          error: e,
          stackTrace: stackTrace,
        );
        return false;
      }
    });

    await Future.wait(printFutures);

    // Alert user ถ้ามี print failures
    if (failCount > 0 && onPrintErrorAlert != null) {
      final printerNames = failedPrinters.map((p) => p.name).join(', ');
      onPrintErrorAlert!(
        'ไม่สามารถพิมพ์บิลได้ $failCount เครื่อง',
        details: 'เครื่องพิมพ์: $printerNames',
      );
    }

    return PrintResult(
      successCount: successCount,
      failCount: failCount,
      queuedCount: 0,
    );
  }

  /// Rollback printedAt (ลบ printedAt เพื่อให้ retry ได้)
  /// ใช้เมื่อพิมพ์ไม่สำเร็จ เพื่อให้ order นี้สามารถพิมพ์ได้อีกครั้ง
  Future<void> _rollbackPrintedAt(String orderId) async {
    try {
      final orderRef = _firestore.collection('orders').doc(orderId);
      await orderRef.update({'printedAt': FieldValue.delete()});
      debugPrint(
        '🔄 [OrderPrintListener] Rolled back printedAt for order $orderId - will retry',
      );
    } catch (e, stackTrace) {
      debugPrint(
        '⚠️ [OrderPrintListener] Failed to rollback printedAt for order $orderId: $e',
      );
      logger.error(
        'Failed to rollback printedAt',
        error: e,
        stackTrace: stackTrace,
        data: {'orderId': orderId},
      );
      // ไม่ throw error - แค่ log
    }
  }

  /// Mark order as printed with retry (Firestore transaction)
  Future<bool> _markOrderAsPrintedWithRetry(String orderId) async {
    int attempt = 0;
    Exception? lastError;

    while (attempt < _maxTransactionRetries) {
      attempt++;
      try {
        final result = await _databaseService.markOrderAsPrinted(orderId);

        if (result) {
          logger.info(
            'Order marked as printed',
            data: {'orderId': orderId, 'attempt': attempt},
          );
        }

        return result;
      } catch (e, stackTrace) {
        lastError = e is Exception ? e : Exception(e.toString());
        debugPrint(
          '⚠️ [OrderPrintListener] Transaction attempt $attempt failed for order $orderId: $e',
        );

        if (attempt < _maxTransactionRetries) {
          // Exponential backoff
          final delay = _transactionRetryDelay * attempt;
          await Future.delayed(delay);
        } else {
          // Log final failure
          logger.error(
            'Transaction failed after retries',
            data: {'orderId': orderId, 'attempts': _maxTransactionRetries},
            error: lastError,
            stackTrace: stackTrace,
          );
        }
      }
    }

    // Return false if all retries failed
    return false;
  }

  /// Check network connection with timeout
  Future<bool> _checkNetworkWithTimeout() async {
    try {
      final result = await _networkService.checkConnection().timeout(
        _networkCheckTimeout,
        onTimeout: () {
          debugPrint(
            '⚠️ [OrderPrintListener] Network check timeout after ${_networkCheckTimeout.inSeconds}s',
          );
          logger.warning(
            'Network check timeout',
            data: {'timeout': _networkCheckTimeout.inSeconds},
          );
          return false; // Fallback to offline mode
        },
      );

      return result;
    } catch (e) {
      debugPrint('⚠️ [OrderPrintListener] Network check error: $e');
      logger.warning('Network check error', error: e);
      return false; // Fallback to offline mode
    }
  }

  /// เก็บ print jobs เข้า offline queue
  Future<void> _queuePrintJobs(
    OrderModel order,
    List<PrinterDevice> printers,
  ) async {
    for (final printer in printers) {
      try {
        await _offlineQueueService.queuePrint(
          orderId: order.id,
          printerId: printer.id,
          printData: {
            'order': order.toMap(),
            'restaurantId': _restaurantId,
            'timestamp': DateTime.now().toIso8601String(),
          },
        );
      } catch (e) {
        debugPrint(
          '❌ [OrderPrintListener] Failed to queue print job for ${printer.name}: $e',
        );
      }
    }
  }

  // Removed persistent storage methods - ใช้ Firestore printedAt เป็น Single Source of Truth

  /// Monitor offline queue size และ cleanup
  Future<QueueMonitorResult> monitorOfflineQueue() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final queueJson = prefs.getString('print_queue') ?? '[]';
      final queue = (jsonDecode(queueJson) as List).toList();

      final now = DateTime.now();
      final oldThreshold = now.subtract(const Duration(hours: 24));
      int cleanedCount = 0;

      // Cleanup items ที่เก่ากว่า 24 ชั่วโมง
      final cleanedQueue = <Map<String, dynamic>>[];
      for (final item in queue) {
        final itemMap = item as Map<String, dynamic>;
        final createdAtStr = itemMap['createdAt'] as String?;

        if (createdAtStr != null) {
          try {
            final createdAt = DateTime.parse(createdAtStr);
            if (createdAt.isAfter(oldThreshold)) {
              cleanedQueue.add(itemMap);
            } else {
              cleanedCount++;
            }
          } catch (e) {
            // Invalid date format - keep item
            cleanedQueue.add(itemMap);
          }
        } else {
          // No createdAt - keep item
          cleanedQueue.add(itemMap);
        }
      }

      // Save cleaned queue
      if (cleanedCount > 0) {
        await prefs.setString('print_queue', jsonEncode(cleanedQueue));
        debugPrint(
          '🧹 [OrderPrintListener] Cleaned $cleanedCount old items from offline queue',
        );
      }

      return QueueMonitorResult(
        queueSize: cleanedQueue.length,
        cleanedCount: cleanedCount,
        oldestItemAge: cleanedQueue.isEmpty
            ? null
            : _getOldestItemAge(cleanedQueue),
      );
    } catch (e) {
      debugPrint('⚠️ [OrderPrintListener] Error monitoring offline queue: $e');
      logger.error('Offline queue monitor error', error: e);
      return QueueMonitorResult(
        queueSize: 0,
        cleanedCount: 0,
        oldestItemAge: null,
      );
    }
  }

  /// Get oldest item age from queue
  Duration? _getOldestItemAge(List<Map<String, dynamic>> queue) {
    DateTime? oldestDate;
    for (final item in queue) {
      final createdAtStr = item['createdAt'] as String?;
      if (createdAtStr != null) {
        try {
          final createdAt = DateTime.parse(createdAtStr);
          if (oldestDate == null || createdAt.isBefore(oldestDate)) {
            oldestDate = createdAt;
          }
        } catch (e) {
          // Ignore invalid dates
        }
      }
    }
    return oldestDate != null ? DateTime.now().difference(oldestDate) : null;
  }

  // Removed persistent storage monitoring methods - ใช้ Firestore printedAt เป็น Single Source of Truth

  /// Internal dispose (สำหรับ cleanup โดยไม่ reset restaurantId)
  void _internalDispose({bool keepRestaurantId = false}) {
    if (_eventListener != null) {
      _eventService.removeOrderCreatedListener(_eventListener!);
      _eventListener = null;
      debugPrint('🧹 [OrderPrintListener] Removed event listener');
    }

    _printerSub?.cancel();
    _printerSub = null;

    _restaurantSub?.cancel();
    _restaurantSub = null;

    _ordersSub?.cancel();
    _ordersSub = null;

    if (!keepRestaurantId) {
      _restaurantId = null;
      _restaurant = null;
    }

    _printers = [];
    _printingOrderIds.clear();
    _isInitialized = false;
    _isDisposed = true;

    debugPrint('🧹 [OrderPrintListener] Internal disposed');
  }

  /// Dispose listener (cleanup)
  void dispose() {
    _internalDispose();
    debugPrint('🧹 [OrderPrintListener] Disposed');
  }
}

/// Result class สำหรับ print operation
class PrintResult {
  final int successCount;
  final int failCount;
  final int queuedCount;

  PrintResult({
    required this.successCount,
    required this.failCount,
    required this.queuedCount,
  });
}

/// Result class สำหรับ queue monitoring
class QueueMonitorResult {
  final int queueSize;
  final int cleanedCount;
  final Duration? oldestItemAge;

  QueueMonitorResult({
    required this.queueSize,
    required this.cleanedCount,
    required this.oldestItemAge,
  });
}

// Removed StorageMonitorResult - ใช้ Firestore printedAt เป็น Single Source of Truth
