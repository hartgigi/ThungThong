import 'package:flutter/foundation.dart';
import '../models/order_model.dart';
import '../models/menu_model.dart';
import 'database_service.dart';
import 'unit_converter.dart';

// Service สำหรับหัก stock อัตโนมัติเมื่อออเดอร์เปลี่ยนสถานะเป็น completed หรือ paid
class StockDeductionService {
  final DatabaseService _databaseService = DatabaseService();

  // หัก stock เมื่อออเดอร์ถูกจ่ายเงิน (OrderPaidEvent)
  // เรียกจาก StockDeductionListener เท่านั้น
  Future<void> deductStockForOrder(OrderModel order) async {
    try {
      // ตรวจสอบ orderId
      if (order.id.isEmpty) {
        debugPrint('⚠️ Cannot deduct stock for order without ID');
        throw Exception('Order ID is required');
      }

      // ตรวจสอบว่าออเดอร์นี้หัก stock ไปแล้วหรือยัง (ป้องกันการหักซ้ำ)
      if (order.stockDeducted) {
        debugPrint(
          '⚠️ Stock already deducted for order: ${order.id}. Skipping...',
        );
        return;
      }

      // ตรวจสอบสถานะ (ต้องเป็น paid)
      if (order.status != OrderStatus.paid) {
        debugPrint(
          '⚠️ Order ${order.id} is not paid (status: ${order.status}) - skipping stock deduction',
        );
        return; // ไม่หัก stock ถ้ายังไม่ได้จ่ายเงิน
      }

      // ดึงข้อมูล menu ทั้งหมดที่ใช้ในออเดอร์
      final menuIds = order.items.map((item) => item.menuId).toSet();
      debugPrint(
        '📋 Order has ${order.items.length} items, ${menuIds.length} unique menu IDs',
      );
      debugPrint('📋 Menu IDs in order: ${menuIds.join(", ")}');

      final menus = <String, MenuModel>{};

      for (final menuId in menuIds) {
        debugPrint('🔍 Fetching menu with ID: $menuId');
        final menu = await _databaseService.getMenu(menuId);
        if (menu != null) {
          menus[menuId] = menu;
          debugPrint('✅ Menu found: ${menu.name} (ID: ${menu.id})');
        } else {
          debugPrint('❌ Menu not found for ID: $menuId');
        }
      }

      debugPrint('📚 Total menus loaded: ${menus.length}');

      debugPrint('Processing ${order.items.length} order items...');

      // หัก stock สำหรับแต่ละ item ในออเดอร์
      for (final orderItem in order.items) {
        debugPrint(
          'Processing order item: ${orderItem.menuName} (menuId: ${orderItem.menuId}, quantity: ${orderItem.quantity})',
        );

        final menu = menus[orderItem.menuId];
        if (menu == null) {
          debugPrint(
            '⚠️ Menu not found for menuId: ${orderItem.menuId}, menuName: ${orderItem.menuName}',
          );
          continue;
        }

        debugPrint('Menu found: ${menu.name} (ID: ${menu.id})');
        debugPrint('Menu has ${menu.stockIngredients.length} stockIngredients');

        // ถ้า menu มี stockIngredients ให้ใช้ข้อมูลจาก menu
        if (menu.stockIngredients.isNotEmpty) {
          debugPrint('Using stockIngredients from menu');
          // หัก stock ตามจำนวนจานที่สั่ง
          for (final ingredient in menu.stockIngredients) {
            await _deductStockItem(
              stockId: ingredient.stockId,
              quantityPerDish: ingredient.quantityPerDish,
              dishQuantity: orderItem.quantity,
              ingredientUnit: ingredient.unit,
            );
          }
        } else {
          debugPrint(
            'Menu has no stockIngredients, searching for stocks by menuId/menuName',
          );

          // ถ้า menu ไม่มี stockIngredients ให้หาว่า menu นี้ใช้ stock อะไรบ้าง
          // โดยค้นหาจาก stock items ที่มี menuId ตรงกับ menu.id
          final stockItems = await _databaseService.getStockItemsByRestaurant(
            order.restaurantId,
          );

          debugPrint(
            '🔍 Looking for stocks for menu: ${menu.name} (ID: ${menu.id})',
          );
          debugPrint('📦 Total stocks available: ${stockItems.length}');

          if (stockItems.isEmpty) {
            debugPrint('⚠️ No stocks found in restaurant at all!');
            continue;
          }

          // หา stock items ที่เชื่อมโยงกับ menu นี้
          // ตรวจสอบทั้ง menuId และ menuName เพื่อให้แน่ใจว่าจับคู่ถูกต้อง
          final relatedStocks = stockItems.where((stock) {
            final matchesMenuId = stock.menuId == menu.id;
            final matchesMenuName =
                stock.menuName?.toLowerCase().trim() ==
                menu.name.toLowerCase().trim();

            debugPrint(
              'Stock: ${stock.name} - menuId: ${stock.menuId}, menuName: ${stock.menuName}, matchesId: $matchesMenuId, matchesName: $matchesMenuName',
            );

            return matchesMenuId || matchesMenuName;
          }).toList();

          debugPrint(
            'Found ${relatedStocks.length} stock items for menu: ${menu.name}',
          );

          if (relatedStocks.isEmpty) {
            debugPrint(
              '⚠️ No stock items found for menu: ${menu.name} (${menu.id})\n'
              'Please make sure you have added stock for this menu in the stock management screen.',
            );
            continue;
          }

          // หัก stock สำหรับแต่ละ stock item ที่เชื่อมโยงกับ menu นี้
          for (final stock in relatedStocks) {
            if (stock.servingUnitsPerDish != null &&
                stock.servingUnitsPerDish! > 0) {
              final servingUnit = stock.servingUnitsPerDishUnit ?? stock.unit;
              debugPrint(
                'Deducting stock: ${stock.name} - ${stock.servingUnitsPerDish} $servingUnit per dish × ${orderItem.quantity} dishes',
              );
              await _deductStockItem(
                stockId: stock.id,
                quantityPerDish: stock.servingUnitsPerDish!,
                dishQuantity: orderItem.quantity,
                ingredientUnit: servingUnit,
              );
            } else {
              debugPrint(
                '⚠️ Stock ${stock.name} has no servingUnitsPerDish set. Skipping deduction.',
              );
            }
          }
        }
      }

      // อัปเดต stockDeducted เป็น true หลังจากหัก stock สำเร็จ
      // (จะอัปเดตหลังจากหัก stock ทั้งหมดเสร็จแล้ว)
      try {
        await _databaseService.updateOrderStockDeducted(order.id, true);
        debugPrint('✅ Marked order ${order.id} as stockDeducted');
      } catch (e) {
        debugPrint('⚠️ Failed to update stockDeducted flag: $e');
      }
    } catch (e) {
      // Log error แต่ไม่ throw เพื่อไม่ให้กระทบการอัปเดตสถานะออเดอร์
      debugPrint('Error deducting stock for order ${order.id}: $e');
    }
  }

  // หัก stock item ตามจำนวนที่ใช้
  Future<void> _deductStockItem({
    required String stockId,
    required double quantityPerDish,
    required int dishQuantity,
    required String ingredientUnit,
  }) async {
    try {
      // ดึงข้อมูล stock item
      final stockItem = await _databaseService.getStockItem(stockId);
      if (stockItem == null) {
        debugPrint('Stock item not found: $stockId');
        return;
      }

      debugPrint(
        '📊 Calculating deduction:\n'
        '  - Stock: ${stockItem.name}\n'
        '  - Current quantity: ${stockItem.currentQuantity} ${stockItem.unit}\n'
        '  - Quantity per dish: $quantityPerDish $ingredientUnit\n'
        '  - Number of dishes: $dishQuantity\n'
        '  - Stock unit: ${stockItem.unit}',
      );

      // คำนวณจำนวนที่ต้องหัก (จำนวนต่อจาน × จำนวนจาน)
      final totalQuantityToDeduct = quantityPerDish * dishQuantity;
      debugPrint(
        '  - Total to deduct (before unit conversion): $totalQuantityToDeduct $ingredientUnit',
      );

      // แปลงหน่วยให้ตรงกับหน่วยของ stock item
      double quantityToDeductInStockUnit;
      if (ingredientUnit == stockItem.unit) {
        // หน่วยเดียวกัน ไม่ต้องแปลง
        quantityToDeductInStockUnit = totalQuantityToDeduct;
        debugPrint('  - Units match, no conversion needed');
      } else if (UnitConverter.canConvert(ingredientUnit, stockItem.unit)) {
        // แปลงหน่วย
        quantityToDeductInStockUnit = UnitConverter.convert(
          totalQuantityToDeduct,
          ingredientUnit,
          stockItem.unit,
        );
        debugPrint(
          '  - Converted: $totalQuantityToDeduct $ingredientUnit = $quantityToDeductInStockUnit ${stockItem.unit}',
        );
      } else {
        // ไม่สามารถแปลงหน่วยได้
        debugPrint(
          '❌ Cannot convert unit: $ingredientUnit to ${stockItem.unit} for stock ${stockItem.name}',
        );
        return;
      }

      // ตรวจสอบว่ามี stock เพียงพอหรือไม่
      if (stockItem.currentQuantity < quantityToDeductInStockUnit) {
        debugPrint(
          '⚠️ Insufficient stock for ${stockItem.name}!\n'
          '  Required: $quantityToDeductInStockUnit ${stockItem.unit}\n'
          '  Available: ${stockItem.currentQuantity} ${stockItem.unit}\n'
          '  Shortage: ${quantityToDeductInStockUnit - stockItem.currentQuantity} ${stockItem.unit}',
        );
        // หักเท่าที่มี (หรือจะ throw error ก็ได้ ขึ้นอยู่กับ business logic)
        quantityToDeductInStockUnit = stockItem.currentQuantity;
        debugPrint(
          '  ⚠️ Adjusting deduction to available quantity: $quantityToDeductInStockUnit ${stockItem.unit}',
        );
      }

      // คำนวณจำนวนใหม่
      final newQuantity =
          stockItem.currentQuantity - quantityToDeductInStockUnit;
      // ตรวจสอบว่าไม่ติดลบ
      final finalQuantity = newQuantity < 0.0 ? 0.0 : newQuantity;

      debugPrint(
        '📊 Calculation result:\n'
        '  - Before: ${stockItem.currentQuantity} ${stockItem.unit}\n'
        '  - Deduct: $quantityToDeductInStockUnit ${stockItem.unit}\n'
        '  - After: $finalQuantity ${stockItem.unit}',
      );

      // อัปเดต stock
      final updatedStock = stockItem.copyWith(
        currentQuantity: finalQuantity,
        updatedAt: DateTime.now(),
      );

      await _databaseService.updateStockItem(updatedStock);

      debugPrint(
        'Deducted stock: ${stockItem.name} - $quantityToDeductInStockUnit ${stockItem.unit} ($dishQuantity dishes × $quantityPerDish $ingredientUnit per dish). Remaining: $finalQuantity ${stockItem.unit}',
      );
    } catch (e) {
      debugPrint('Error deducting stock item $stockId: $e');
      rethrow;
    }
  }
}
