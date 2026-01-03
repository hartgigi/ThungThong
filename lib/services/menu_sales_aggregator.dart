import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/order_model.dart';
import 'order_event_service.dart';
import 'logger_service.dart';

/// Service สำหรับ aggregate menu sales data
/// ใช้ collection แยกเพื่อ performance ที่ดีขึ้น
/// แนะนำสำหรับ production use
class MenuSalesAggregator {
  static final MenuSalesAggregator _instance = MenuSalesAggregator._internal();
  factory MenuSalesAggregator() => _instance;
  MenuSalesAggregator._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final LoggerService _logger = LoggerService();
  final OrderEventService _eventService = OrderEventService();

  bool _isInitialized = false;
  void Function(OrderPaidEvent)? _orderPaidListener;

  /// Initialize aggregator - subscribe to OrderPaidEvent
  void initialize() {
    if (_isInitialized) {
      debugPrint('⚠️ [MenuSalesAggregator] Already initialized');
      return;
    }

    // Subscribe to OrderPaidEvent
    _orderPaidListener = (event) => _handleOrderPaid(event);
    _eventService.onOrderPaid(_orderPaidListener!);

    _isInitialized = true;
    debugPrint('✅ [MenuSalesAggregator] Initialized');
  }

  /// Handle OrderPaidEvent - update sales aggregate
  Future<void> _handleOrderPaid(OrderPaidEvent event) async {
    final order = event.order;

    if (order.status != OrderStatus.paid || order.items.isEmpty) {
      return;
    }

    try {
      await updateSalesOnOrderPaid(order);
      debugPrint(
        '✅ [MenuSalesAggregator] Updated sales for order: ${order.id}',
      );
    } catch (e, stackTrace) {
      debugPrint('❌ [MenuSalesAggregator] Error updating sales: $e');
      _logger.error(
        'Error updating menu sales aggregate',
        error: e,
        stackTrace: stackTrace,
        data: {'orderId': order.id, 'restaurantId': order.restaurantId},
      );
      // Don't throw - aggregation failure shouldn't block order flow
    }
  }

  /// Update sales aggregate when order is paid
  /// Structure: menu_sales/{restaurantId}
  Future<void> updateSalesOnOrderPaid(OrderModel order) async {
    if (order.restaurantId.isEmpty || order.items.isEmpty) {
      return;
    }

    try {
      final salesRef = _firestore
          .collection('menu_sales')
          .doc(order.restaurantId);

      // Prepare updates using FieldValue.increment for atomic updates
      final updates = <String, dynamic>{
        'restaurantId': order.restaurantId,
        'lastUpdated': FieldValue.serverTimestamp(),
      };

      // Aggregate sales from order items
      for (var item in order.items) {
        if (item.menuId.isNotEmpty && item.quantity > 0) {
          updates['sales.${item.menuId}'] = FieldValue.increment(item.quantity);
        }
      }

      // Use set with merge to update or create
      await salesRef.set(updates, SetOptions(merge: true));

      debugPrint(
        '✅ [MenuSalesAggregator] Updated sales for restaurant: ${order.restaurantId}',
      );
    } catch (e, stackTrace) {
      debugPrint(
        '❌ [MenuSalesAggregator] Error updating sales aggregate: $e',
      );
      _logger.error(
        'Error updating menu sales aggregate',
        error: e,
        stackTrace: stackTrace,
        data: {
          'orderId': order.id,
          'restaurantId': order.restaurantId,
        },
      );
      rethrow;
    }
  }

  /// Get top selling menus from aggregate collection (เร็วกว่ามาก)
  /// Structure: menu_sales/{restaurantId} -> { sales: { menuId: quantity } }
  Stream<List<MenuSaleRank>> getTopSellingMenus(
    String restaurantId, {
    int limit = 5,
  }) {
    if (restaurantId.isEmpty) {
      return Stream.value([]);
    }

    return _firestore
        .collection('menu_sales')
        .doc(restaurantId)
        .snapshots()
        .map((doc) {
      try {
        if (!doc.exists || !doc.data()!.containsKey('sales')) {
          return [];
        }

        final data = doc.data()!;
        final sales = data['sales'] as Map<String, dynamic>? ?? {};

        if (sales.isEmpty) {
          return [];
        }

        // Convert to MenuSaleRank list
        final ranks = sales.entries
            .map((entry) => MenuSaleRank(
                  menuId: entry.key,
                  totalQuantity: (entry.value as num).toInt(),
                ))
            .toList();

        // Sort by quantity descending
        ranks.sort((a, b) => b.totalQuantity.compareTo(a.totalQuantity));

        // Return top N
        return ranks.take(limit).toList();
      } catch (e, stackTrace) {
        debugPrint(
          '⚠️ [MenuSalesAggregator] Error parsing sales data: $e',
        );
        _logger.error(
          'Error parsing menu sales aggregate',
          error: e,
          stackTrace: stackTrace,
          data: {'restaurantId': restaurantId},
        );
        return [];
      }
    });
  }

  /// Get sales count for specific menu
  Future<int> getMenuSalesCount(
    String restaurantId,
    String menuId,
  ) async {
    if (restaurantId.isEmpty || menuId.isEmpty) {
      return 0;
    }

    try {
      final doc = await _firestore
          .collection('menu_sales')
          .doc(restaurantId)
          .get();

      if (!doc.exists) {
        return 0;
      }

      final data = doc.data()!;
      final sales = data['sales'] as Map<String, dynamic>? ?? {};
      return (sales[menuId] as num?)?.toInt() ?? 0;
    } catch (e) {
      debugPrint('⚠️ [MenuSalesAggregator] Error getting sales count: $e');
      return 0;
    }
  }

  /// Dispose - unsubscribe from events
  void dispose() {
    if (_orderPaidListener != null) {
      _eventService.removeOrderPaidListener(_orderPaidListener!);
      _orderPaidListener = null;
    }
    _isInitialized = false;
    debugPrint('🔕 [MenuSalesAggregator] Disposed');
  }
}

/// Model สำหรับเก็บข้อมูลยอดขายและอันดับของเมนู
class MenuSaleRank {
  final String menuId;
  final int totalQuantity; // จำนวนที่ขายได้ทั้งหมด

  MenuSaleRank({required this.menuId, required this.totalQuantity});

  @override
  String toString() =>
      'MenuSaleRank(menuId: $menuId, totalQuantity: $totalQuantity)';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MenuSaleRank &&
          runtimeType == other.runtimeType &&
          menuId == other.menuId &&
          totalQuantity == other.totalQuantity;

  @override
  int get hashCode => menuId.hashCode ^ totalQuantity.hashCode;
}

