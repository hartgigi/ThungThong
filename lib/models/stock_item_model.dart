class StockItem {
  final String id;
  final String restaurantId;
  final String name;
  final String description;
  final double currentQuantity;
  final double minQuantity; // จำนวนขั้นต่ำที่ต้องแจ้งเตือน
  final String unit; // หน่วย เช่น กิโลกรัม, กรัม, ชิ้น, ขวด, แพ็ค
  final double? pricePerUnit; // ราคาต่อหน่วย (ถ้ามี)
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? category; // หมวดหมู่ เช่น วัตถุดิบ, เครื่องดื่ม, ของใช้
  final double? servingUnitsPerDish; // จำนวนหน่วยต่อจานที่จัดเสริฟ์ (ถ้ามี)
  final String? servingUnitsPerDishUnit; // หน่วยของ servingUnitsPerDish (ถ้ามี)
  final String? menuId; // ID ของเมนูที่ใช้ stock นี้
  final String? menuName; // ชื่อเมนูที่ใช้ stock นี้ (เก็บไว้เพื่อแสดงผล)

  StockItem({
    required this.id,
    required this.restaurantId,
    required this.name,
    this.description = '',
    required this.currentQuantity,
    required this.minQuantity,
    required this.unit,
    this.pricePerUnit,
    required this.createdAt,
    required this.updatedAt,
    this.category,
    this.servingUnitsPerDish,
    this.servingUnitsPerDishUnit,
    this.menuId,
    this.menuName,
  });

  // คำนวณว่าใกล้หมดหรือไม่ (ถ้า currentQuantity <= minQuantity * 1.2)
  bool get isLowStock {
    return currentQuantity <= minQuantity * 1.2;
  }

  // คำนวณว่าใกล้หมดมากหรือไม่ (ถ้า currentQuantity <= minQuantity)
  bool get isVeryLowStock {
    return currentQuantity <= minQuantity;
  }

  // คำนวณเปอร์เซ็นต์ที่เหลือ
  double get stockPercentage {
    if (minQuantity == 0) return 100.0;
    return (currentQuantity / (minQuantity * 2)) * 100;
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'restaurantId': restaurantId,
      'name': name,
      'description': description,
      'currentQuantity': currentQuantity,
      'minQuantity': minQuantity,
      'unit': unit,
      'pricePerUnit': pricePerUnit,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'category': category,
      'servingUnitsPerDish': servingUnitsPerDish,
      'servingUnitsPerDishUnit': servingUnitsPerDishUnit,
      'menuId': menuId,
      'menuName': menuName,
    };
  }

  factory StockItem.fromMap(Map<String, dynamic> map) {
    return StockItem(
      id: map['id'] ?? '',
      restaurantId: map['restaurantId'] ?? '',
      name: map['name'] ?? '',
      description: map['description'] ?? '',
      currentQuantity: (map['currentQuantity'] ?? 0).toDouble(),
      minQuantity: (map['minQuantity'] ?? 0).toDouble(),
      unit: map['unit'] ?? 'ชิ้น',
      pricePerUnit: map['pricePerUnit'] != null
          ? (map['pricePerUnit'] as num).toDouble()
          : null,
      createdAt: map['createdAt'] != null
          ? DateTime.parse(map['createdAt'])
          : DateTime.now(),
      updatedAt: map['updatedAt'] != null
          ? DateTime.parse(map['updatedAt'])
          : DateTime.now(),
      category: map['category'],
      servingUnitsPerDish: map['servingUnitsPerDish'] != null
          ? (map['servingUnitsPerDish'] as num).toDouble()
          : null,
      servingUnitsPerDishUnit: map['servingUnitsPerDishUnit'],
      menuId: map['menuId'],
      menuName: map['menuName'],
    );
  }

  StockItem copyWith({
    String? id,
    String? restaurantId,
    String? name,
    String? description,
    double? currentQuantity,
    double? minQuantity,
    String? unit,
    double? pricePerUnit,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? category,
    double? servingUnitsPerDish,
    String? servingUnitsPerDishUnit,
    String? menuId,
    String? menuName,
  }) {
    return StockItem(
      id: id ?? this.id,
      restaurantId: restaurantId ?? this.restaurantId,
      name: name ?? this.name,
      description: description ?? this.description,
      currentQuantity: currentQuantity ?? this.currentQuantity,
      minQuantity: minQuantity ?? this.minQuantity,
      unit: unit ?? this.unit,
      pricePerUnit: pricePerUnit ?? this.pricePerUnit,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      category: category ?? this.category,
      servingUnitsPerDish: servingUnitsPerDish ?? this.servingUnitsPerDish,
      servingUnitsPerDishUnit:
          servingUnitsPerDishUnit ?? this.servingUnitsPerDishUnit,
      menuId: menuId ?? this.menuId,
      menuName: menuName ?? this.menuName,
    );
  }
}

// รายการหน่วยที่ใช้ได้
class StockUnits {
  static const List<String> units = [
    'ชิ้น',
    'กิโลกรัม',
    'กรัม',
    'ขวด',
    'แพ็ค',
    'ลัง',
    'ถุง',
    'กล่อง',
    'ลิตร',
    'มิลลิลิตร',
    'ถ้วย',
    'แก้ว',
    'กระป๋อง',
    'ห่อ',
    'มัด',
    'คู่',
    'ตัว',
    'อัน',
    'แผ่น',
    'เส้น',
  ];

  static bool isValidUnit(String unit) {
    return units.contains(unit);
  }
}
