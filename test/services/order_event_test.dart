import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/models/order_model.dart';
import 'package:my_app/services/order_event_service.dart';

void main() {
  group('OrderEventService', () {
    late OrderEventService eventService;

    setUp(() {
      eventService = OrderEventService();
      eventService.clearAllListeners();
    });

    tearDown(() {
      eventService.clearAllListeners();
    });

    test('emitOrderCreated should notify all listeners', () {
      bool listener1Called = false;
      bool listener2Called = false;

      eventService.onOrderCreated((event) {
        listener1Called = true;
        expect(event.order.id, 'test-order-1');
      });

      eventService.onOrderCreated((event) {
        listener2Called = true;
        expect(event.order.id, 'test-order-1');
      });

      final testOrder = OrderModel(
        id: 'test-order-1',
        restaurantId: 'restaurant-1',
        tableId: 'table-1',
        tableNumber: '1',
        items: [],
        totalPrice: 100.0,
        numberOfPeople: 2,
        orderType: OrderType.dineIn,
        status: OrderStatus.pending,
        createdAt: DateTime.now(),
      );

      eventService.emitOrderCreated(testOrder);

      expect(listener1Called, true);
      expect(listener2Called, true);
    });

    test('emitOrderStatusChanged should notify all listeners', () {
      bool listenerCalled = false;

      eventService.onOrderStatusChanged((event) {
        listenerCalled = true;
        expect(event.orderId, 'test-order-1');
        expect(event.oldStatus, OrderStatus.pending);
        expect(event.newStatus, OrderStatus.confirmed);
      });

      final testOrder = OrderModel(
        id: 'test-order-1',
        restaurantId: 'restaurant-1',
        tableId: 'table-1',
        tableNumber: '1',
        items: [],
        totalPrice: 100.0,
        numberOfPeople: 2,
        orderType: OrderType.dineIn,
        status: OrderStatus.confirmed,
        createdAt: DateTime.now(),
      );

      eventService.emitOrderStatusChanged(
        orderId: 'test-order-1',
        oldStatus: OrderStatus.pending,
        newStatus: OrderStatus.confirmed,
        order: testOrder,
      );

      expect(listenerCalled, true);
    });

    test('emitOrderPaid should notify all listeners', () {
      bool listenerCalled = false;

      eventService.onOrderPaid((event) {
        listenerCalled = true;
        expect(event.order.id, 'test-order-1');
        expect(event.order.status, OrderStatus.paid);
      });

      final testOrder = OrderModel(
        id: 'test-order-1',
        restaurantId: 'restaurant-1',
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

      eventService.emitOrderPaid(testOrder);

      expect(listenerCalled, true);
    });

    test('should not emit event for order without ID', () {
      bool listenerCalled = false;

      eventService.onOrderCreated((event) {
        listenerCalled = true;
      });

      final testOrder = OrderModel(
        id: '', // Empty ID
        restaurantId: 'restaurant-1',
        tableId: 'table-1',
        tableNumber: '1',
        items: [],
        totalPrice: 100.0,
        numberOfPeople: 2,
        orderType: OrderType.dineIn,
        status: OrderStatus.pending,
        createdAt: DateTime.now(),
      );

      eventService.emitOrderCreated(testOrder);

      expect(listenerCalled, false);
    });

    test('removeOrderCreatedListener should remove listener', () {
      bool listenerCalled = false;

      void listener(OrderCreatedEvent event) {
        listenerCalled = true;
      }

      eventService.onOrderCreated(listener);
      eventService.removeOrderCreatedListener(listener);

      final testOrder = OrderModel(
        id: 'test-order-1',
        restaurantId: 'restaurant-1',
        tableId: 'table-1',
        tableNumber: '1',
        items: [],
        totalPrice: 100.0,
        numberOfPeople: 2,
        orderType: OrderType.dineIn,
        status: OrderStatus.pending,
        createdAt: DateTime.now(),
      );

      eventService.emitOrderCreated(testOrder);

      expect(listenerCalled, false);
    });
  });
}

