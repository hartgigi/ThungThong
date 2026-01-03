// Service สำหรับแปลงหน่วยต่างๆ
class UnitConverter {
  // แปลงหน่วยให้เป็นหน่วยเดียวกัน (แปลงเป็นหน่วยฐาน)
  // หน่วยฐาน: กิโลกรัม, ลิตร, ชิ้น
  static double convertToBaseUnit(double value, String unit) {
    switch (unit) {
      // น้ำหนัก
      case 'กิโลกรัม':
        return value;
      case 'กรัม':
        return value / 1000.0; // แปลงเป็นกิโลกรัม
      // ปริมาตร
      case 'ลิตร':
        return value;
      case 'มิลลิลิตร':
        return value / 1000.0; // แปลงเป็นลิตร
      // จำนวน
      case 'ชิ้น':
      case 'ขวด':
      case 'แพ็ค':
      case 'ลัง':
      case 'ถุง':
      case 'กล่อง':
      case 'ถ้วย':
      case 'แก้ว':
      case 'กระป๋อง':
      case 'ห่อ':
      case 'มัด':
      case 'คู่':
      case 'ตัว':
      case 'อัน':
      case 'แผ่น':
      case 'เส้น':
        return value; // หน่วยจำนวนไม่ต้องแปลง
      default:
        return value; // ถ้าไม่รู้จักหน่วย ให้คืนค่าเดิม
    }
  }

  // แปลงจากหน่วยฐานกลับเป็นหน่วยที่ต้องการ
  static double convertFromBaseUnit(double baseValue, String targetUnit) {
    switch (targetUnit) {
      // น้ำหนัก
      case 'กิโลกรัม':
        return baseValue;
      case 'กรัม':
        return baseValue * 1000.0; // แปลงจากกิโลกรัมเป็นกรัม
      // ปริมาตร
      case 'ลิตร':
        return baseValue;
      case 'มิลลิลิตร':
        return baseValue * 1000.0; // แปลงจากลิตรเป็นมิลลิลิตร
      // จำนวน
      case 'ชิ้น':
      case 'ขวด':
      case 'แพ็ค':
      case 'ลัง':
      case 'ถุง':
      case 'กล่อง':
      case 'ถ้วย':
      case 'แก้ว':
      case 'กระป๋อง':
      case 'ห่อ':
      case 'มัด':
      case 'คู่':
      case 'ตัว':
      case 'อัน':
      case 'แผ่น':
      case 'เส้น':
        return baseValue; // หน่วยจำนวนไม่ต้องแปลง
      default:
        return baseValue; // ถ้าไม่รู้จักหน่วย ให้คืนค่าเดิม
    }
  }

  // แปลงหน่วยจาก unit1 เป็น unit2
  // ตัวอย่าง: convert(150, 'กรัม', 'กิโลกรัม') = 0.15
  static double convert(double value, String fromUnit, String toUnit) {
    if (fromUnit == toUnit) return value;

    // แปลงเป็นหน่วยฐานก่อน
    final baseValue = convertToBaseUnit(value, fromUnit);

    // แปลงจากหน่วยฐานเป็นหน่วยเป้าหมาย
    return convertFromBaseUnit(baseValue, toUnit);
  }

  // ตรวจสอบว่าหน่วยทั้งสองสามารถแปลงกันได้หรือไม่
  static bool canConvert(String unit1, String unit2) {
    if (unit1 == unit2) return true;

    // กลุ่มหน่วยน้ำหนัก
    final weightUnits = ['กิโลกรัม', 'กรัม'];
    if (weightUnits.contains(unit1) && weightUnits.contains(unit2)) {
      return true;
    }

    // กลุ่มหน่วยปริมาตร
    final volumeUnits = ['ลิตร', 'มิลลิลิตร'];
    if (volumeUnits.contains(unit1) && volumeUnits.contains(unit2)) {
      return true;
    }

    // กลุ่มหน่วยจำนวน (ไม่สามารถแปลงกันได้)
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
    if (countUnits.contains(unit1) && countUnits.contains(unit2)) {
      return true; // หน่วยจำนวนเดียวกันสามารถแปลงกันได้ (1 ชิ้น = 1 ชิ้น)
    }

    return false;
  }
}
