import 'package:flutter/foundation.dart';
import '../models/order_model.dart';

// Re-export OrderStatus for convenience
export '../models/order_model.dart' show OrderStatus;

/// Event ที่ถูก emit เมื่อ order ถูกสร้าง
class OrderCreatedEvent {
  final OrderModel order;
  final DateTime timestamp;

  OrderCreatedEvent({required this.order, DateTime? timestamp})
    : timestamp = timestamp ?? DateTime.now();
}

/// Event ที่ถูก emit เมื่อ order status เปลี่ยนแปลง
class OrderStatusChangedEvent {
  final String orderId;
  final OrderStatus oldStatus;
  final OrderStatus newStatus;
  final OrderModel order;
  final DateTime timestamp;

  OrderStatusChangedEvent({
    required this.orderId,
    required this.oldStatus,
    required this.newStatus,
    required this.order,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();
}

/// Event ที่ถูก emit เมื่อ order ถูกจ่ายเงิน
class OrderPaidEvent {
  final OrderModel order;
  final DateTime timestamp;

  OrderPaidEvent({required this.order, DateTime? timestamp})
    : timestamp = timestamp ?? DateTime.now();
}

/// Service สำหรับจัดการ order events
/// ใช้สำหรับ decouple Order creation กับ Printer/Notification logic
class OrderEventService {
  static final OrderEventService _instance = OrderEventService._internal();
  factory OrderEventService() => _instance;
  OrderEventService._internal();

  // Listener สำหรับ order created event
  final List<void Function(OrderCreatedEvent)> _orderCreatedListeners = [];

  // Listener สำหรับ order status changed event
  final List<void Function(OrderStatusChangedEvent)>
  _orderStatusChangedListeners = [];

  // Listener สำหรับ order paid event
  final List<void Function(OrderPaidEvent)> _orderPaidListeners = [];

  /// Subscribe to order created events
  void onOrderCreated(void Function(OrderCreatedEvent) listener) {
    _orderCreatedListeners.add(listener);
    debugPrint(
      '✅ [OrderEvent] Added order created listener (total: ${_orderCreatedListeners.length})',
    );
  }

  /// Unsubscribe from order created events
  void removeOrderCreatedListener(void Function(OrderCreatedEvent) listener) {
    _orderCreatedListeners.remove(listener);
    debugPrint(
      '✅ [OrderEvent] Removed order created listener (remaining: ${_orderCreatedListeners.length})',
    );
  }

  /// Emit order created event
  /// เรียกจาก database_service.dart เมื่อ order ถูกสร้าง
  void emitOrderCreated(OrderModel order) {
    if (order.id.isEmpty) {
      debugPrint('⚠️ [OrderEvent] Cannot emit event for order without ID');
      return;
    }

    final event = OrderCreatedEvent(order: order);
    debugPrint(
      '📢 [OrderEvent] Emitting order created event: ${order.id} (Table ${order.tableNumber}, Restaurant: ${order.restaurantId})',
    );
    debugPrint('   👂 Listeners registered: ${_orderCreatedListeners.length}');

    if (_orderCreatedListeners.isEmpty) {
      debugPrint(
        '⚠️⚠️⚠️ [OrderEvent] WARNING: No listeners registered! Print and notification will not work!',
      );
    }

    // Notify all listeners
    for (int i = 0; i < _orderCreatedListeners.length; i++) {
      try {
        debugPrint('   🔔 [OrderEvent] Notifying listener #${i + 1}/${_orderCreatedListeners.length}');
        _orderCreatedListeners[i](event);
        debugPrint('   ✅ [OrderEvent] Listener #${i + 1} completed');
      } catch (e, stackTrace) {
        debugPrint('❌ [OrderEvent] Error in listener #${i + 1}: $e');
        debugPrint('   Stack trace: $stackTrace');
        // Continue with other listeners even if one fails
      }
    }
    
    debugPrint('✅ [OrderEvent] Finished notifying all listeners');
  }

  /// Subscribe to order status changed events
  void onOrderStatusChanged(void Function(OrderStatusChangedEvent) listener) {
    _orderStatusChangedListeners.add(listener);
    debugPrint(
      '✅ [OrderEvent] Added order status changed listener (total: ${_orderStatusChangedListeners.length})',
    );
  }

  /// Unsubscribe from order status changed events
  void removeOrderStatusChangedListener(
    void Function(OrderStatusChangedEvent) listener,
  ) {
    _orderStatusChangedListeners.remove(listener);
    debugPrint(
      '✅ [OrderEvent] Removed order status changed listener (remaining: ${_orderStatusChangedListeners.length})',
    );
  }

  /// Emit order status changed event
  /// เรียกจาก database_service.dart เมื่อ order status เปลี่ยนแปลง
  void emitOrderStatusChanged({
    required String orderId,
    required OrderStatus oldStatus,
    required OrderStatus newStatus,
    required OrderModel order,
  }) {
    if (orderId.isEmpty) {
      debugPrint(
        '⚠️ [OrderEvent] Cannot emit status changed event for order without ID',
      );
      return;
    }

    final event = OrderStatusChangedEvent(
      orderId: orderId,
      oldStatus: oldStatus,
      newStatus: newStatus,
      order: order,
    );
    debugPrint(
      '📢 [OrderEvent] Emitting order status changed event: $orderId ($oldStatus → $newStatus)',
    );
    debugPrint('   👂 Listeners: ${_orderStatusChangedListeners.length}');

    // Notify all listeners
    for (final listener in _orderStatusChangedListeners) {
      try {
        listener(event);
      } catch (e, stackTrace) {
        debugPrint('❌ [OrderEvent] Error in status changed listener: $e');
        debugPrint('   Stack trace: $stackTrace');
        // Continue with other listeners even if one fails
      }
    }
  }

  /// Subscribe to order paid events
  void onOrderPaid(void Function(OrderPaidEvent) listener) {
    _orderPaidListeners.add(listener);
    debugPrint(
      '✅ [OrderEvent] Added order paid listener (total: ${_orderPaidListeners.length})',
    );
  }

  /// Unsubscribe from order paid events
  void removeOrderPaidListener(void Function(OrderPaidEvent) listener) {
    _orderPaidListeners.remove(listener);
    debugPrint(
      '✅ [OrderEvent] Removed order paid listener (remaining: ${_orderPaidListeners.length})',
    );
  }

  /// Emit order paid event
  /// เรียกจาก database_service.dart เมื่อ order ถูกจ่ายเงิน
  void emitOrderPaid(OrderModel order) {
    if (order.id.isEmpty) {
      debugPrint('⚠️ [OrderEvent] Cannot emit paid event for order without ID');
      return;
    }

    final event = OrderPaidEvent(order: order);
    debugPrint(
      '📢 [OrderEvent] Emitting order paid event: ${order.id} (Table ${order.tableNumber})',
    );
    debugPrint('   👂 Listeners: ${_orderPaidListeners.length}');

    // Notify all listeners
    for (final listener in _orderPaidListeners) {
      try {
        listener(event);
      } catch (e, stackTrace) {
        debugPrint('❌ [OrderEvent] Error in paid listener: $e');
        debugPrint('   Stack trace: $stackTrace');
        // Continue with other listeners even if one fails
      }
    }
  }

  /// Clear all listeners (for testing or cleanup)
  void clearAllListeners() {
    final createdCount = _orderCreatedListeners.length;
    final statusChangedCount = _orderStatusChangedListeners.length;
    final paidCount = _orderPaidListeners.length;
    _orderCreatedListeners.clear();
    _orderStatusChangedListeners.clear();
    _orderPaidListeners.clear();
    debugPrint(
      '🧹 [OrderEvent] Cleared all listeners (created: $createdCount, statusChanged: $statusChangedCount, paid: $paidCount)',
    );
  }
}
