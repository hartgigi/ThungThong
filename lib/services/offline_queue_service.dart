import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'network_service.dart';
import 'database_service.dart';
import '../models/order_model.dart';

/// Service สำหรับจัดการ queue ของ operations ที่ต้องทำเมื่อมี network
/// รองรับ offline-first architecture
class OfflineQueueService {
  static final OfflineQueueService _instance = OfflineQueueService._internal();
  factory OfflineQueueService() => _instance;
  OfflineQueueService._internal();

  final NetworkService _networkService = NetworkService();
  final DatabaseService _databaseService = DatabaseService();
  
  static const String _queueKey = 'offline_queue';
  static const String _printQueueKey = 'print_queue';
  static const String _statusLogKey = 'status_logs';
  
  Timer? _processTimer;
  bool _isProcessing = false;
  
  final StreamController<QueueStatus> _statusController = 
      StreamController<QueueStatus>.broadcast();
  Stream<QueueStatus> get statusStream => _statusController.stream;
  
  /// เริ่มต้น service และเริ่ม process queue
  Future<void> initialize() async {
    debugPrint('🔄 [OfflineQueue] Initializing...');
    
    // ตรวจสอบ network และ process queue ทันที
    _checkAndProcessQueue();
    
    // ตั้ง timer เพื่อ process queue ทุก 5 วินาที
    _processTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      _checkAndProcessQueue();
    });
    
    // ฟัง network status changes
    _networkService.connectionStream.listen((connected) async {
      if (connected) {
        debugPrint('🌐 [OfflineQueue] Network connected - processing queue');
        _checkAndProcessQueue();
      } else {
        debugPrint('📡 [OfflineQueue] Network disconnected');
        _updateStatus(QueueStatus(
          pendingOrders: await getPendingOrderCount(),
          pendingPrints: await getPendingPrintCount(),
          isProcessing: false,
          lastProcessed: null,
        ));
      }
    });
    
    debugPrint('✅ [OfflineQueue] Initialized');
  }
  
  /// เพิ่ม order เข้า queue (สำหรับ offline)
  Future<void> queueOrder(OrderModel order) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final queueJson = prefs.getString(_queueKey) ?? '[]';
      final queue = (jsonDecode(queueJson) as List)
          .map((e) => QueuedOrder.fromJson(e))
          .toList();
      
      // ตรวจสอบว่า order นี้มีใน queue แล้วหรือยัง
      if (queue.any((q) => q.orderId == order.id)) {
        debugPrint('⚠️ [OfflineQueue] Order ${order.id} already in queue');
        return;
      }
      
      queue.add(QueuedOrder(
        orderId: order.id,
        orderData: order.toMap(),
        createdAt: DateTime.now(),
        retryCount: 0,
      ));
      
      await prefs.setString(_queueKey, jsonEncode(
        queue.map((q) => q.toJson()).toList(),
      ));
      
      debugPrint('✅ [OfflineQueue] Queued order ${order.id}');
      _checkAndProcessQueue();
    } catch (e) {
      debugPrint('❌ [OfflineQueue] Error queueing order: $e');
    }
  }
  
  /// เพิ่ม print job เข้า queue
  Future<void> queuePrint({
    required String orderId,
    required String printerId,
    required Map<String, dynamic> printData,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final queueJson = prefs.getString(_printQueueKey) ?? '[]';
      final queue = (jsonDecode(queueJson) as List)
          .map((e) => QueuedPrint.fromJson(e))
          .toList();
      
      // ตรวจสอบว่า print job นี้มีใน queue แล้วหรือยัง
      if (queue.any((q) => q.orderId == orderId && q.printerId == printerId)) {
        debugPrint('⚠️ [OfflineQueue] Print job already in queue');
        return;
      }
      
      queue.add(QueuedPrint(
        orderId: orderId,
        printerId: printerId,
        printData: printData,
        createdAt: DateTime.now(),
        retryCount: 0,
      ));
      
      await prefs.setString(_printQueueKey, jsonEncode(
        queue.map((q) => q.toJson()).toList(),
      ));
      
      debugPrint('✅ [OfflineQueue] Queued print job for order $orderId');
      _checkAndProcessQueue();
    } catch (e) {
      debugPrint('❌ [OfflineQueue] Error queueing print: $e');
    }
  }
  
  /// Process queue (ถ้ามี network)
  Future<void> _checkAndProcessQueue() async {
    if (_isProcessing) return;
    
    final isConnected = await _networkService.checkConnection();
    if (!isConnected) {
      debugPrint('📡 [OfflineQueue] No network - skipping queue processing');
      return;
    }
    
    _isProcessing = true;
    
    try {
      // Process orders
      await _processOrderQueue();
      
      // Process prints
      await _processPrintQueue();
      
      _updateStatus(QueueStatus(
        pendingOrders: await getPendingOrderCount(),
        pendingPrints: await getPendingPrintCount(),
        isProcessing: false,
        lastProcessed: DateTime.now(),
      ));
    } catch (e) {
      debugPrint('❌ [OfflineQueue] Error processing queue: $e');
    } finally {
      _isProcessing = false;
    }
  }
  
  /// Process order queue
  Future<void> _processOrderQueue() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final queueJson = prefs.getString(_queueKey) ?? '[]';
      final queue = (jsonDecode(queueJson) as List)
          .map((e) => QueuedOrder.fromJson(e))
          .toList();
      
      if (queue.isEmpty) return;
      
      debugPrint('🔄 [OfflineQueue] Processing ${queue.length} queued orders');
      
      final processed = <String>[];
      
      for (final queuedOrder in queue) {
        try {
          // ใช้ retry with exponential backoff
          await retryWithBackoff<void>(
            operation: () async {
              final order = OrderModel.fromMap(queuedOrder.orderData);
              await _databaseService.createOrder(order);
              debugPrint('✅ [OfflineQueue] Processed order ${queuedOrder.orderId}');
            },
            maxRetries: 3,
            initialDelay: const Duration(milliseconds: 500),
            shouldRetry: (error) {
              final errorStr = error.toString().toLowerCase();
              return errorStr.contains('network') ||
                  errorStr.contains('timeout') ||
                  errorStr.contains('unavailable');
            },
          );
          
          processed.add(queuedOrder.orderId);
        } catch (e) {
          debugPrint('❌ [OfflineQueue] Failed to process order ${queuedOrder.orderId}: $e');
          
          // เพิ่ม retry count
          queuedOrder.retryCount++;
          
          // ถ้า retry เกิน 5 ครั้ง ให้ลบออกจาก queue
          if (queuedOrder.retryCount >= 5) {
            debugPrint('⚠️ [OfflineQueue] Removing order ${queuedOrder.orderId} after max retries');
            processed.add(queuedOrder.orderId);
          }
        }
      }
      
      // ลบ processed orders ออกจาก queue
      queue.removeWhere((q) => processed.contains(q.orderId));
      
      await prefs.setString(_queueKey, jsonEncode(
        queue.map((q) => q.toJson()).toList(),
      ));
      
      if (processed.isNotEmpty) {
        debugPrint('✅ [OfflineQueue] Processed ${processed.length} orders');
      }
    } catch (e) {
      debugPrint('❌ [OfflineQueue] Error processing order queue: $e');
    }
  }
  
  /// Process print queue
  Future<void> _processPrintQueue() async {
    // Print queue จะถูก process โดย BackgroundPrintWorker
    // ฟังก์ชันนี้เป็น placeholder สำหรับ future enhancement
  }
  
  /// จำนวน orders ที่รออยู่ใน queue
  Future<int> getPendingOrderCount() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final queueJson = prefs.getString(_queueKey) ?? '[]';
      final queue = jsonDecode(queueJson) as List;
      return queue.length;
    } catch (e) {
      return 0;
    }
  }
  
  /// จำนวน print jobs ที่รออยู่ใน queue
  Future<int> getPendingPrintCount() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final queueJson = prefs.getString(_printQueueKey) ?? '[]';
      final queue = jsonDecode(queueJson) as List;
      return queue.length;
    } catch (e) {
      return 0;
    }
  }
  
  /// Log status สำหรับ tracking
  Future<void> logStatus({
    required String orderId,
    required String status,
    String? message,
    Map<String, dynamic>? metadata,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final logsJson = prefs.getString(_statusLogKey) ?? '[]';
      final logs = (jsonDecode(logsJson) as List)
          .map((e) => StatusLog.fromJson(e))
          .toList();
      
      logs.add(StatusLog(
        orderId: orderId,
        status: status,
        message: message,
        metadata: metadata ?? {},
        timestamp: DateTime.now(),
      ));
      
      // เก็บแค่ 100 logs ล่าสุด
      if (logs.length > 100) {
        logs.removeRange(0, logs.length - 100);
      }
      
      await prefs.setString(_statusLogKey, jsonEncode(
        logs.map((l) => l.toJson()).toList(),
      ));
    } catch (e) {
      debugPrint('❌ [OfflineQueue] Error logging status: $e');
    }
  }
  
  /// ดึง status logs สำหรับ order
  Future<List<StatusLog>> getStatusLogs(String orderId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final logsJson = prefs.getString(_statusLogKey) ?? '[]';
      final logs = (jsonDecode(logsJson) as List)
          .map((e) => StatusLog.fromJson(e))
          .toList();
      
      return logs.where((l) => l.orderId == orderId).toList()
        ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    } catch (e) {
      return [];
    }
  }
  
  void _updateStatus(QueueStatus status) {
    _statusController.add(status);
  }
  
  void dispose() {
    _processTimer?.cancel();
    _statusController.close();
  }
}

/// Model สำหรับ queued order
class QueuedOrder {
  final String orderId;
  final Map<String, dynamic> orderData;
  final DateTime createdAt;
  int retryCount;
  
  QueuedOrder({
    required this.orderId,
    required this.orderData,
    required this.createdAt,
    this.retryCount = 0,
  });
  
  Map<String, dynamic> toJson() => {
    'orderId': orderId,
    'orderData': orderData,
    'createdAt': createdAt.toIso8601String(),
    'retryCount': retryCount,
  };
  
  factory QueuedOrder.fromJson(Map<String, dynamic> json) => QueuedOrder(
    orderId: json['orderId'] as String,
    orderData: json['orderData'] as Map<String, dynamic>,
    createdAt: DateTime.parse(json['createdAt'] as String),
    retryCount: json['retryCount'] as int? ?? 0,
  );
}

/// Model สำหรับ queued print
class QueuedPrint {
  final String orderId;
  final String printerId;
  final Map<String, dynamic> printData;
  final DateTime createdAt;
  int retryCount;
  
  QueuedPrint({
    required this.orderId,
    required this.printerId,
    required this.printData,
    required this.createdAt,
    this.retryCount = 0,
  });
  
  Map<String, dynamic> toJson() => {
    'orderId': orderId,
    'printerId': printerId,
    'printData': printData,
    'createdAt': createdAt.toIso8601String(),
    'retryCount': retryCount,
  };
  
  factory QueuedPrint.fromJson(Map<String, dynamic> json) => QueuedPrint(
    orderId: json['orderId'] as String,
    printerId: json['printerId'] as String,
    printData: json['printData'] as Map<String, dynamic>,
    createdAt: DateTime.parse(json['createdAt'] as String),
    retryCount: json['retryCount'] as int? ?? 0,
  );
}

/// Model สำหรับ status log
class StatusLog {
  final String orderId;
  final String status;
  final String? message;
  final Map<String, dynamic> metadata;
  final DateTime timestamp;
  
  StatusLog({
    required this.orderId,
    required this.status,
    this.message,
    required this.metadata,
    required this.timestamp,
  });
  
  Map<String, dynamic> toJson() => {
    'orderId': orderId,
    'status': status,
    'message': message,
    'metadata': metadata,
    'timestamp': timestamp.toIso8601String(),
  };
  
  factory StatusLog.fromJson(Map<String, dynamic> json) => StatusLog(
    orderId: json['orderId'] as String,
    status: json['status'] as String,
    message: json['message'] as String?,
    metadata: json['metadata'] as Map<String, dynamic>? ?? {},
    timestamp: DateTime.parse(json['timestamp'] as String),
  );
}

/// Status ของ queue
class QueueStatus {
  final int pendingOrders;
  final int pendingPrints;
  final bool isProcessing;
  final DateTime? lastProcessed;
  
  QueueStatus({
    required this.pendingOrders,
    required this.pendingPrints,
    required this.isProcessing,
    this.lastProcessed,
  });
}

