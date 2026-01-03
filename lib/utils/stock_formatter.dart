// Utility สำหรับ format stock quantity ตาม unit
class StockFormatter {
  // Format quantity ตาม unit
  // - จำนวนชิ้น (ชิ้น, ขวด, แพ็ค, ลัง, ถุง, กล่อง, ถ้วย, แก้ว, กระป๋อง, ห่อ, มัด, คู่, ตัว, อัน, แผ่น, เส้น) → ไม่มีทศนิยม
  // - น้ำหนัก/ปริมาตร (กิโลกรัม, กรัม, ลิตร, มิลลิลิตร) → 2 ทศนิยม
  static String formatQuantity(double quantity, String unit) {
    // หน่วยจำนวนชิ้น
    final countUnits = [
      'ชิ้น',
      'ขวด',
      'แพ็ค',
      'ลัง',
      'ถุง',
      'กล่อง',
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

    if (countUnits.contains(unit)) {
      // จำนวนชิ้น → ไม่มีทศนิยม
      return quantity.toInt().toString();
    } else {
      // น้ำหนัก/ปริมาตร → 2 ทศนิยม
      return quantity.toStringAsFixed(2);
    }
  }

  // Format quantity with unit
  static String formatQuantityWithUnit(double quantity, String unit) {
    return '${formatQuantity(quantity, unit)} $unit';
  }
}
