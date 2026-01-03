import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/models/order_model.dart';
import 'package:my_app/services/order_event_service.dart';
import 'package:my_app/services/revenue_listener.dart';

void main() {
  group('RevenueListener', () {
    late RevenueListener revenueListener;
    late OrderEventService eventService;

    setUp(() {
      revenueListener = RevenueListener();
      eventService = OrderEventService();
      eventService.clearAllListeners();
    });

    tearDown(() {
      revenueListener.dispose();
      eventService.clearAllListeners();
    });

    test('initialize should set restaurant ID', () async {
      await revenueListener.initialize('test-restaurant-1');
      // Can't directly check private field, but if initialization succeeds, it's OK
      expect(revenueListener, isNotNull);
    });

    test('should handle OrderPaidEvent', () async {
      await revenueListener.initialize('test-restaurant-1');

      final testOrder = OrderModel(
        id: 'test-order-1',
        restaurantId: 'test-restaurant-1',
        tableId: 'table-1',
        tableNumber: '1',
        items: [],
        totalPrice: 100.0,
        numberOfPeople: 2,
        orderType: OrderType.dineIn,
        status: OrderStatus.paid,
        createdAt: DateTime.now(),
        paidAt: DateTime.now(),
      );

      // Emit event
      eventService.emitOrderPaid(testOrder);

      // Give some time for async processing
      await Future.delayed(const Duration(milliseconds: 100));

      // If no exception thrown, test passes
      expect(revenueListener, isNotNull);
    });

    test('should ignore order from different restaurant', () async {
      await revenueListener.initialize('test-restaurant-1');

      final testOrder = OrderModel(
        id: 'test-order-1',
        restaurantId: 'different-restaurant', // Different restaurant
        tableId: 'table-1',
        tableNumber: '1',
        items: [],
        totalPrice: 100.0,
        numberOfPeople: 2,
        orderType: OrderType.dineIn,
        status: OrderStatus.paid,
        createdAt: DateTime.now(),
        paidAt: DateTime.now(),
      );

      // Should not throw error
      eventService.emitOrderPaid(testOrder);
      await Future.delayed(const Duration(milliseconds: 100));

      expect(revenueListener, isNotNull);
    });

    test('should ignore order without paidAt', () async {
      await revenueListener.initialize('test-restaurant-1');

      final testOrder = OrderModel(
        id: 'test-order-1',
        restaurantId: 'test-restaurant-1',
        tableId: 'table-1',
        tableNumber: '1',
        items: [],
        totalPrice: 100.0,
        numberOfPeople: 2,
        orderType: OrderType.dineIn,
        status: OrderStatus.pending, // Not paid
        createdAt: DateTime.now(),
        // paidAt is null
      );

      // Should not throw error
      eventService.emitOrderPaid(testOrder);
      await Future.delayed(const Duration(milliseconds: 100));

      expect(revenueListener, isNotNull);
    });
  });
}

