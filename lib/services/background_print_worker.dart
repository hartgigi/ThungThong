import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'network_service.dart';
import 'offline_queue_service.dart';
import 'printer_service.dart';
import 'database_service.dart';
import '../models/order_model.dart';
import '../providers/printer_provider.dart';

/// Background worker สำหรับ auto-print ที่ทำงานต่อเนื่อง
/// รองรับ offline queue และ retry mechanism
class BackgroundPrintWorker {
  static final BackgroundPrintWorker _instance = BackgroundPrintWorker._internal();
  factory BackgroundPrintWorker() => _instance;
  BackgroundPrintWorker._internal();

  final NetworkService _networkService = NetworkService();
  final OfflineQueueService _queueService = OfflineQueueService();
  final DatabaseService _databaseService = DatabaseService();
  final PrinterService _printerService = PrinterService();
  
  Timer? _processTimer;
  bool _isProcessing = false;
  PrinterProvider? _printerProvider;
  
  /// เริ่มต้น worker
  void initialize(PrinterProvider printerProvider) {
    _printerProvider = printerProvider;
    debugPrint('🖨️ [BackgroundPrintWorker] Initializing...');
    
    // Process print queue ทันที
    _processPrintQueue();
    
    // ตั้ง timer เพื่อ process queue ทุก 3 วินาที
    _processTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      _processPrintQueue();
    });
    
    // ฟัง network status changes
    _networkService.connectionStream.listen((connected) {
      if (connected) {
        debugPrint('🌐 [BackgroundPrintWorker] Network connected - processing queue');
        _processPrintQueue();
      }
    });
    
    debugPrint('✅ [BackgroundPrintWorker] Initialized');
  }
  
  /// Process print queue
  Future<void> _processPrintQueue() async {
    if (_isProcessing || _printerProvider == null) return;
    
    final isConnected = await _networkService.checkConnection();
    if (!isConnected) {
      debugPrint('📡 [BackgroundPrintWorker] No network - skipping');
      return;
    }
    
    _isProcessing = true;
    
    try {
      // ดึง pending orders ที่ยังไม่ได้พิมพ์
      final pendingOrders = await _getPendingOrders();
      
      if (pendingOrders.isEmpty) return;
      
      debugPrint('🖨️ [BackgroundPrintWorker] Processing ${pendingOrders.length} pending prints');
      
      for (final order in pendingOrders) {
        try {
          // ตรวจสอบว่า order นี้พิมพ์ไปแล้วหรือยัง (ใช้ transaction)
          final shouldPrint = await _databaseService.markOrderAsPrinted(order.id);
          
          if (!shouldPrint) {
            debugPrint('⚠️ [BackgroundPrintWorker] Order ${order.id} already printed');
            continue;
          }
          
          // พิมพ์ไปยังทุก printer
          await _printOrder(order);
          
          // Log success
          await _queueService.logStatus(
            orderId: order.id,
            status: 'printed',
            message: 'Printed successfully',
          );
          
        } catch (e) {
          debugPrint('❌ [BackgroundPrintWorker] Error printing order ${order.id}: $e');
          
          // Log error
          await _queueService.logStatus(
            orderId: order.id,
            status: 'print_failed',
            message: e.toString(),
          );
          
          // Queue print job สำหรับ retry
          await _queueService.queuePrint(
            orderId: order.id,
            printerId: 'all',
            printData: order.toMap(),
          );
        }
      }
    } catch (e) {
      debugPrint('❌ [BackgroundPrintWorker] Error processing queue: $e');
    } finally {
      _isProcessing = false;
    }
  }
  
  /// ดึง pending orders ที่ยังไม่ได้พิมพ์
  Future<List<OrderModel>> _getPendingOrders() async {
    try {
      if (_printerProvider?.restaurantId == null) return [];
      
      // ดึง pending orders จาก Firestore
      final orders = await _databaseService.getOrdersByRestaurant(
        _printerProvider!.restaurantId!,
      ).first.timeout(
        const Duration(seconds: 10),
        onTimeout: () => <OrderModel>[],
      );
      
      // กรองเฉพาะ orders ที่:
      // 1. Status เป็น pending
      // 2. ยังไม่มี printedAt
      return orders.where((order) {
        return order.status == OrderStatus.pending &&
            order.printedAt == null;
      }).toList();
    } catch (e) {
      debugPrint('❌ [BackgroundPrintWorker] Error getting pending orders: $e');
      return [];
    }
  }
  
  /// พิมพ์ order ไปยังทุก printer
  Future<void> _printOrder(OrderModel order) async {
    if (_printerProvider == null) return;
    
    final printers = _printerProvider!.printers;
    if (printers.isEmpty) {
      debugPrint('⚠️ [BackgroundPrintWorker] No printers available');
      return;
    }
    
    // ดึง restaurant data
    final restaurant = await _databaseService.getRestaurant(order.restaurantId);
    
    // พิมพ์ไปยังทุก printer พร้อมกัน
    final futures = printers.map((printer) async {
      try {
        await retryWithBackoff<void>(
          operation: () => _printerService.printOrder(
            printer: printer,
            order: order,
            restaurant: restaurant,
          ),
          maxRetries: 3,
          initialDelay: const Duration(milliseconds: 500),
          shouldRetry: (error) {
            final errorStr = error.toString().toLowerCase();
            return errorStr.contains('network') ||
                errorStr.contains('timeout') ||
                errorStr.contains('connection');
          },
        );
        
        debugPrint('✅ [BackgroundPrintWorker] Printed order ${order.id} to ${printer.name}');
        return true;
      } catch (e) {
        debugPrint('❌ [BackgroundPrintWorker] Failed to print to ${printer.name}: $e');
        return false;
      }
    });
    
    final results = await Future.wait(futures);
    final successCount = results.where((r) => r).length;
    
    if (successCount == 0) {
      throw Exception('All printers failed');
    }
    
    debugPrint('✅ [BackgroundPrintWorker] Printed to $successCount/${printers.length} printers');
  }
  
  /// Process queued print jobs (จาก offline queue)
  Future<void> processQueuedPrints() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final queueJson = prefs.getString('print_queue') ?? '[]';
      final queue = (jsonDecode(queueJson) as List)
          .map((e) => QueuedPrint.fromJson(e))
          .toList();
      
      if (queue.isEmpty) return;
      
      debugPrint('🔄 [BackgroundPrintWorker] Processing ${queue.length} queued prints');
      
      final processed = <String>[];
      
      for (final queuedPrint in queue) {
        try {
          // ดึง order
          final order = await _databaseService.getOrder(queuedPrint.orderId);
          if (order == null) {
            processed.add('${queuedPrint.orderId}_${queuedPrint.printerId}');
            continue;
          }
          
          // ตรวจสอบว่า order นี้พิมพ์ไปแล้วหรือยัง
          if (order.printedAt != null) {
            processed.add('${queuedPrint.orderId}_${queuedPrint.printerId}');
            continue;
          }
          
          // พิมพ์ order
          await _printOrder(order);
          
          processed.add('${queuedPrint.orderId}_${queuedPrint.printerId}');
          
        } catch (e) {
          debugPrint('❌ [BackgroundPrintWorker] Failed to process queued print: $e');
          
          queuedPrint.retryCount++;
          
          // ถ้า retry เกิน 5 ครั้ง ให้ลบออกจาก queue
          if (queuedPrint.retryCount >= 5) {
            debugPrint('⚠️ [BackgroundPrintWorker] Removing print job after max retries');
            processed.add('${queuedPrint.orderId}_${queuedPrint.printerId}');
          }
        }
      }
      
      // ลบ processed prints ออกจาก queue
      queue.removeWhere((q) => processed.contains('${q.orderId}_${q.printerId}'));
      
      await prefs.setString('print_queue', jsonEncode(
        queue.map((q) => q.toJson()).toList(),
      ));
      
      if (processed.isNotEmpty) {
        debugPrint('✅ [BackgroundPrintWorker] Processed ${processed.length} print jobs');
      }
    } catch (e) {
      debugPrint('❌ [BackgroundPrintWorker] Error processing queued prints: $e');
    }
  }
  
  void dispose() {
    _processTimer?.cancel();
    _printerProvider = null;
  }
}

