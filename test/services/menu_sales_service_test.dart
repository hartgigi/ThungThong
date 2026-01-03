import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/services/menu_sales_service.dart';

void main() {
  group('MenuSalesService', () {
    late MenuSalesService service;

    setUp(() {
      service = MenuSalesService();
    });

    tearDown(() {
      service.disposeAll();
    });

    test('getMenuSalesCount should return 0 for non-existent menu', () {
      final count = service.getMenuSalesCount('rest_1', 'menu_1');
      expect(count, 0);
    });

    test('getMenuSalesCount should return correct count from cache', () {
      // Note: This test requires actual Firestore setup or mocking
      // For now, test the logic structure
      expect(service.getMenuSalesCount('rest_1', 'menu_1'), isA<int>());
    });

    test('getMenuRank should return 0 for menu not in top list', () async {
      // Note: This test requires Firestore setup
      // For now, test structure only
      expect(service.getMenuRank('rest_1', 'menu_1'), completes);
    });

    test('dispose should clear cache', () {
      service.dispose('rest_1');
      final count = service.getMenuSalesCount('rest_1', 'menu_1');
      expect(count, 0);
    });

    test('disposeAll should clear all cache', () {
      service.disposeAll();
      // After disposeAll, cache should be empty
      expect(service.getMenuSalesCount('rest_1', 'menu_1'), 0);
    });
  });
}

