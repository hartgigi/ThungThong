import 'package:flutter/foundation.dart';
import 'dart:async';
import '../models/stock_item_model.dart';
import 'database_service.dart';
import 'notification_service.dart';

class StockNotificationService {
  static final StockNotificationService _instance =
      StockNotificationService._internal();
  factory StockNotificationService() => _instance;
  StockNotificationService._internal();

  StreamSubscription<List<StockItem>>? _stockListener;
  String? _currentRestaurantId;
  final Set<String> _notifiedStockIds = {}; // สต๊อกที่แจ้งเตือนไปแล้ว
  final Map<String, DateTime> _lastNotificationTime =
      {}; // เวลาที่แจ้งเตือนล่าสุด
  static const Duration _notificationDebounceDuration = Duration(
    minutes: 30,
  ); // แจ้งเตือนซ้ำได้ทุก 30 นาที

  /// เริ่มฟังสต๊อกที่ใกล้หมดสำหรับร้านค้า
  void startStockListener(String restaurantId) {
    // ถ้ากำลังฟังร้านเดิมอยู่แล้ว ไม่ต้อง setup ใหม่
    if (_currentRestaurantId == restaurantId && _stockListener != null) {
      debugPrint('📦 [Stock] กำลังฟังสต๊อกอยู่แล้วสำหรับร้าน: $restaurantId');
      return;
    }

    // หยุดฟังร้านเก่า (ถ้ามี)
    stopStockListener();

    _currentRestaurantId = restaurantId;
    debugPrint('📦 [Stock] เริ่มฟังสต๊อกสำหรับร้าน: $restaurantId');

    _stockListener = DatabaseService()
        .getStockItemsByRestaurantStream(restaurantId)
        .listen(
          (stockItems) {
            _checkLowStockItems(stockItems, restaurantId);
          },
          onError: (error) {
            debugPrint('❌ [Stock] เกิดข้อผิดพลาดในการฟังสต๊อก: $error');
          },
        );
  }

  /// หยุดฟังสต๊อก
  void stopStockListener() {
    _stockListener?.cancel();
    _stockListener = null;
    _currentRestaurantId = null;
    debugPrint('📦 [Stock] หยุดฟังสต๊อก');
  }

  /// ตรวจสอบสต๊อกที่ใกล้หมดและแจ้งเตือน
  Future<void> _checkLowStockItems(
    List<StockItem> stockItems,
    String restaurantId,
  ) async {
    final now = DateTime.now();
    final lowStockItems = stockItems.where((item) => item.isLowStock).toList();

    for (final item in lowStockItems) {
      final stockId = item.id;
      final lastNotification = _lastNotificationTime[stockId];

      // ตรวจสอบว่าควรแจ้งเตือนหรือไม่
      final shouldNotify =
          lastNotification == null ||
          now.difference(lastNotification) >= _notificationDebounceDuration;

      if (shouldNotify && !_notifiedStockIds.contains(stockId)) {
        await _notifyLowStock(item);
        _notifiedStockIds.add(stockId);
        _lastNotificationTime[stockId] = now;
      }
    }

    // ลบสต๊อกที่ไม่อยู่ใน low stock ออกจาก set
    final lowStockIds = lowStockItems.map((item) => item.id).toSet();
    _notifiedStockIds.removeWhere((id) => !lowStockIds.contains(id));
  }

  /// แจ้งเตือนเมื่อสต๊อกใกล้หมด
  Future<void> _notifyLowStock(StockItem item) async {
    try {
      final notificationService = NotificationService();

      String title;
      String body;

      if (item.isVeryLowStock) {
        // สต๊อกใกล้หมดมาก
        title = '⚠️ สต๊อกใกล้หมดมาก!';
        body =
            '${item.name} เหลือเพียง ${item.currentQuantity.toStringAsFixed(2)} ${item.unit}';
      } else {
        // สต๊อกใกล้หมด
        title = '📦 สต๊อกใกล้หมด';
        body =
            '${item.name} เหลือ ${item.currentQuantity.toStringAsFixed(2)} ${item.unit} (ขั้นต่ำ: ${item.minQuantity.toStringAsFixed(2)} ${item.unit})';
      }

      await notificationService.showNotification(
        title: title,
        body: body,
        payload: 'stock_${item.id}',
      );

      debugPrint('📦 [Stock] แจ้งเตือนสต๊อกใกล้หมด: ${item.name}');
    } catch (e) {
      debugPrint('❌ [Stock] เกิดข้อผิดพลาดในการแจ้งเตือน: $e');
    }
  }

  /// ล้างสถานะการแจ้งเตือน (ใช้เมื่ออัปเดตสต๊อกแล้ว)
  void clearNotificationStatus(String stockId) {
    _notifiedStockIds.remove(stockId);
    _lastNotificationTime.remove(stockId);
  }

  /// ล้างสถานะการแจ้งเตือนทั้งหมด
  void clearAllNotificationStatus() {
    _notifiedStockIds.clear();
    _lastNotificationTime.clear();
  }
}
