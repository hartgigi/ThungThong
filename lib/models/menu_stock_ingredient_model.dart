// Model สำหรับเก็บข้อมูลวัตถุดิบที่ใช้ในเมนู
class MenuStockIngredient {
  final String stockId; // ID ของ stock item
  final String stockName; // ชื่อ stock item (เก็บไว้เพื่อแสดงผล)
  final double quantityPerDish; // จำนวนหน่วยต่อจาน
  final String unit; // หน่วย (ต้องตรงกับ unit ของ stock item)

  MenuStockIngredient({
    required this.stockId,
    required this.stockName,
    required this.quantityPerDish,
    required this.unit,
  });

  Map<String, dynamic> toMap() {
    return {
      'stockId': stockId,
      'stockName': stockName,
      'quantityPerDish': quantityPerDish,
      'unit': unit,
    };
  }

  factory MenuStockIngredient.fromMap(Map<String, dynamic> map) {
    return MenuStockIngredient(
      stockId: map['stockId'] ?? '',
      stockName: map['stockName'] ?? '',
      quantityPerDish: (map['quantityPerDish'] ?? 0).toDouble(),
      unit: map['unit'] ?? 'ชิ้น',
    );
  }

  MenuStockIngredient copyWith({
    String? stockId,
    String? stockName,
    double? quantityPerDish,
    String? unit,
  }) {
    return MenuStockIngredient(
      stockId: stockId ?? this.stockId,
      stockName: stockName ?? this.stockName,
      quantityPerDish: quantityPerDish ?? this.quantityPerDish,
      unit: unit ?? this.unit,
    );
  }
}
