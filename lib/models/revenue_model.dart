/// Model สำหรับเก็บ revenue log entry
class RevenueEntry {
  final String id; // Order ID
  final String restaurantId;
  final String tableNumber;
  final double amount; // Total price ที่จ่ายจริง
  final DateTime paidAt; // เวลาที่จ่ายเงิน
  final DateTime loggedAt; // เวลาที่บันทึกรายได้
  final List<RevenueItem> items; // รายการสินค้าในออเดอร์

  RevenueEntry({
    required this.id,
    required this.restaurantId,
    required this.tableNumber,
    required this.amount,
    required this.paidAt,
    required this.loggedAt,
    required this.items,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'restaurantId': restaurantId,
      'tableNumber': tableNumber,
      'amount': amount,
      'paidAt': paidAt.toIso8601String(),
      'loggedAt': loggedAt.toIso8601String(),
      'items': items.map((item) => item.toMap()).toList(),
    };
  }

  factory RevenueEntry.fromMap(Map<String, dynamic> map) {
    return RevenueEntry(
      id: map['id'] as String,
      restaurantId: map['restaurantId'] as String,
      tableNumber: map['tableNumber'] as String,
      amount: (map['amount'] as num).toDouble(),
      paidAt: DateTime.parse(map['paidAt'] as String),
      loggedAt: DateTime.parse(map['loggedAt'] as String),
      items: (map['items'] as List)
          .map((item) => RevenueItem.fromMap(item as Map<String, dynamic>))
          .toList(),
    );
  }
}

/// Model สำหรับรายการสินค้าใน revenue entry
class RevenueItem {
  final String menuId;
  final String menuName;
  final double price;
  final int quantity;

  RevenueItem({
    required this.menuId,
    required this.menuName,
    required this.price,
    required this.quantity,
  });

  Map<String, dynamic> toMap() {
    return {
      'menuId': menuId,
      'menuName': menuName,
      'price': price,
      'quantity': quantity,
    };
  }

  factory RevenueItem.fromMap(Map<String, dynamic> map) {
    return RevenueItem(
      menuId: map['menuId'] as String,
      menuName: map['menuName'] as String,
      price: (map['price'] as num).toDouble(),
      quantity: (map['quantity'] as num).toInt(),
    );
  }
}

/// Model สำหรับ revenue report
class RevenueReport {
  final double totalRevenue;
  final int totalOrders;
  final DateTime startDate;
  final DateTime endDate;
  final List<RevenueEntry> entries;

  RevenueReport({
    required this.totalRevenue,
    required this.totalOrders,
    required this.startDate,
    required this.endDate,
    required this.entries,
  });
}

