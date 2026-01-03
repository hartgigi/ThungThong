class OrderModel {
  final String id;
  final String restaurantId;
  final String tableId;
  final String tableNumber;
  final String? customerId; // null ถ้าไม่ได้ login
  final List<OrderItem> items;
  final double totalPrice;
  final int numberOfPeople;
  final OrderType orderType; // ทานที่ร้าน/ซื้อกลับ/มารับเอง/จัดส่ง
  final OrderStatus status;
  final DateTime createdAt;
  final DateTime? confirmedAt;
  final DateTime? completedAt;
  final DateTime? paidAt;
  final DateTime? printedAt; // เวลาที่พิมพ์บิล (ใช้ป้องกันการพิมพ์ซ้ำ)
  final String? deliveryRecipientPhone; // เบอร์โทรของผู้รับ (สำหรับจัดส่ง)
  final String? deliveryPlaceName; // ชื่อสถานที่ (สำหรับจัดส่ง)
  final int? deliveryGrillCount; // จำนวนเตา/กระทะ (สำหรับจัดส่ง)
  final String? customerName; // ชื่อลูกค้า (สำหรับ pickup และ takeaway)
  final bool
  stockDeducted; // ตรวจสอบว่า stock ถูกหักไปแล้วหรือยัง (ป้องกันการหักซ้ำ)

  OrderModel({
    required this.id,
    required this.restaurantId,
    required this.tableId,
    required this.tableNumber,
    this.customerId,
    required this.items,
    required this.totalPrice,
    required this.numberOfPeople,
    required this.orderType,
    required this.status,
    required this.createdAt,
    this.confirmedAt,
    this.completedAt,
    this.paidAt,
    this.printedAt,
    this.deliveryRecipientPhone,
    this.deliveryPlaceName,
    this.deliveryGrillCount,
    this.customerName,
    this.stockDeducted = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'restaurantId': restaurantId,
      'tableId': tableId,
      'tableNumber': tableNumber,
      'customerId': customerId,
      'items': items.map((item) => item.toMap()).toList(),
      'totalPrice': totalPrice,
      'numberOfPeople': numberOfPeople,
      'orderType': orderType.toString().split('.').last,
      'status': status.toString().split('.').last,
      'createdAt': createdAt.toIso8601String(),
      'confirmedAt': confirmedAt?.toIso8601String(),
      'completedAt': completedAt?.toIso8601String(),
      'paidAt': paidAt?.toIso8601String(),
      'printedAt': printedAt?.toIso8601String(),
      'deliveryRecipientPhone': deliveryRecipientPhone,
      'deliveryPlaceName': deliveryPlaceName,
      'deliveryGrillCount': deliveryGrillCount,
      'customerName': customerName,
      'stockDeducted': stockDeducted,
    };
  }

  factory OrderModel.fromMap(Map<String, dynamic> map) {
    return OrderModel(
      id: map['id'] ?? '',
      restaurantId: map['restaurantId'] ?? '',
      tableId: map['tableId'] ?? '',
      tableNumber: map['tableNumber'] ?? '',
      customerId: map['customerId'],
      items:
          (map['items'] as List<dynamic>?)
              ?.map((item) => OrderItem.fromMap(item as Map<String, dynamic>))
              .toList() ??
          [],
      totalPrice: (map['totalPrice'] ?? 0).toDouble(),
      numberOfPeople: map['numberOfPeople'] ?? 1,
      orderType: OrderType.values.firstWhere(
        (e) => e.toString().split('.').last == (map['orderType'] ?? 'dineIn'),
        orElse: () => OrderType.dineIn,
      ),
      status: OrderStatus.values.firstWhere(
        (e) => e.toString().split('.').last == map['status'],
        orElse: () => OrderStatus.pending,
      ),
      createdAt: DateTime.parse(map['createdAt']),
      confirmedAt: map['confirmedAt'] != null
          ? DateTime.parse(map['confirmedAt'])
          : null,
      completedAt: map['completedAt'] != null
          ? DateTime.parse(map['completedAt'])
          : null,
      paidAt: map['paidAt'] != null ? DateTime.parse(map['paidAt']) : null,
      printedAt: map['printedAt'] != null
          ? DateTime.parse(map['printedAt'])
          : null,
      deliveryRecipientPhone: map['deliveryRecipientPhone'],
      deliveryPlaceName: map['deliveryPlaceName'],
      deliveryGrillCount: map['deliveryGrillCount'] != null
          ? (map['deliveryGrillCount'] as num).toInt()
          : null,
      customerName: map['customerName'],
      stockDeducted: map['stockDeducted'] ?? false,
    );
  }

  OrderModel copyWith({
    String? id,
    String? restaurantId,
    String? tableId,
    int? tableNumber,
    String? customerId,
    List<OrderItem>? items,
    double? totalPrice,
    int? numberOfPeople,
    OrderType? orderType,
    OrderStatus? status,
    DateTime? createdAt,
    DateTime? confirmedAt,
    DateTime? completedAt,
    DateTime? paidAt,
    DateTime? printedAt,
    String? deliveryRecipientPhone,
    String? deliveryPlaceName,
    int? deliveryGrillCount,
    String? customerName,
    bool? stockDeducted,
  }) {
    return OrderModel(
      id: id ?? this.id,
      restaurantId: restaurantId ?? this.restaurantId,
      tableId: tableId ?? this.tableId,
      tableNumber: tableNumber as String? ?? this.tableNumber,
      customerId: customerId ?? this.customerId,
      items: items ?? this.items,
      totalPrice: totalPrice ?? this.totalPrice,
      numberOfPeople: numberOfPeople ?? this.numberOfPeople,
      orderType: orderType ?? this.orderType,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      confirmedAt: confirmedAt ?? this.confirmedAt,
      completedAt: completedAt ?? this.completedAt,
      paidAt: paidAt ?? this.paidAt,
      printedAt: printedAt ?? this.printedAt,
      deliveryRecipientPhone:
          deliveryRecipientPhone ?? this.deliveryRecipientPhone,
      deliveryPlaceName: deliveryPlaceName ?? this.deliveryPlaceName,
      deliveryGrillCount: deliveryGrillCount ?? this.deliveryGrillCount,
      customerName: customerName ?? this.customerName,
      stockDeducted: stockDeducted ?? this.stockDeducted,
    );
  }
}

class OrderItem {
  final String menuId;
  final String menuName;
  final double price;
  final int quantity;
  final String? notes; // หมายเหตุพิเศษ

  OrderItem({
    required this.menuId,
    required this.menuName,
    required this.price,
    required this.quantity,
    this.notes,
  });

  Map<String, dynamic> toMap() {
    return {
      'menuId': menuId,
      'menuName': menuName,
      'price': price,
      'quantity': quantity,
      'notes': notes,
    };
  }

  factory OrderItem.fromMap(Map<String, dynamic> map) {
    return OrderItem(
      menuId: map['menuId'] ?? '',
      menuName: map['menuName'] ?? '',
      price: (map['price'] ?? 0).toDouble(),
      quantity: map['quantity'] ?? 1,
      notes: map['notes'],
    );
  }

  double get subtotal => price * quantity;
}

enum OrderType {
  dineIn, // ทานที่ร้าน
  takeaway, // ซื้อกลับ
  pickup, // มารับเอง
  delivery, // จัดส่ง
}

enum OrderStatus {
  pending, // รอการยืนยัน
  confirmed, // ยืนยันแล้ว
  preparing, // กำลังทำ
  ready, // พร้อมเสิร์ฟ
  completed, // เสร็จสิ้น
  paid, // จ่ายเงินแล้ว
  cancelled, // ยกเลิก
}
