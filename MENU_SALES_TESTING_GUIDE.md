# คู่มือการทดสอบฟีเจอร์ "เมนูยอดนิยม" (Menu Sales Feature)

## 📋 สรุปการทดสอบ

คู่มือนี้ครอบคลุมการทดสอบทุกด้านของฟีเจอร์ "เมนูยอดนิยม" เพื่อให้แน่ใจว่าระบบทำงานถูกต้องก่อนนำไป production

---

## 🎯 สิ่งที่ต้องทดสอบ

### 1. ✅ ฟังก์ชันหลัก
- ✅ การคำนวณยอดขายเมนู
- ✅ การจัดอันดับเมนู (Top 5)
- ✅ การแสดง badge 🔥 พร้อมตัวเลขอันดับ
- ✅ Real-time updates เมื่อมีออเดอร์ใหม่

### 2. ✅ Performance
- ✅ ความเร็วในการคำนวณ
- ✅ การใช้ cache
- ✅ Firestore read operations

### 3. ✅ UI/UX
- ✅ Badge แสดงถูกต้อง
- ✅ Responsive layout (มือถือ/tablet/web)
- ✅ Loading states
- ✅ Error handling

### 4. ✅ Edge Cases
- ✅ ไม่มีออเดอร์
- ✅ ไม่มีเมนู
- ✅ ออเดอร์ไม่มี items
- ✅ เมนูไม่ติดอันดับ

---

## 🧪 วิธีทดสอบ

### ขั้นตอนที่ 1: ทดสอบด้วย Manual Testing

#### 1.1 ทดสอบการคำนวณยอดขายพื้นฐาน

**Scenario 1: สร้างออเดอร์และจ่ายเงิน**

1. **เตรียมข้อมูล**:
   - สร้างร้านอาหาร (restaurant)
   - สร้างเมนู 3-5 รายการ (เช่น "ข้าวผัด", "ผัดไทย", "ต้มยำกุ้ง")
   - ตั้งโต๊ะ

2. **สร้างออเดอร์**:
   - ลูกค้าสั่งอาหาร (ตัวอย่าง):
     - ข้าวผัด x 2 จาน
     - ผัดไทย x 1 จาน
     - ต้มยำกุ้ง x 1 จาน
   - ยืนยันออเดอร์
   - **จ่ายเงิน** (เปลี่ยน status เป็น `paid`)

3. **ตรวจสอบผลลัพธ์**:
   - เปิดหน้าเมนู (MenuViewScreen)
   - ตรวจสอบว่ามี badge 🔥 แสดงหรือไม่
   - ตรวจสอบอันดับ:
     - อันดับ 1: ข้าวผัด (2 จาน)
     - อันดับ 2: ผัดไทย (1 จาน)
     - อันดับ 3: ต้มยำกุ้ง (1 จาน)

**Expected Result**: Badge 🔥 แสดงบนเมนูที่ติด Top 5 พร้อมตัวเลขอันดับที่ถูกต้อง

---

#### 1.2 ทดสอบ Real-time Updates

**Scenario 2: ออเดอร์ใหม่เปลี่ยนอันดับ**

1. **สถานะเริ่มต้น**:
   - มีออเดอร์เดิม: ข้าวผัด (2 จาน) = อันดับ 1

2. **สร้างออเดอร์ใหม่**:
   - ลูกค้าคนใหม่สั่ง:
     - ผัดไทย x 3 จาน (ยอดรวม = 4 จาน)
   - จ่ายเงิน

3. **ตรวจสอบ Real-time Update**:
   - ดูหน้าเมนู (ไม่ต้อง refresh)
   - ตรวจสอบว่าอันดับเปลี่ยนแปลงทันที:
     - อันดับ 1: ผัดไทย (4 จาน)
     - อันดับ 2: ข้าวผัด (2 จาน)

**Expected Result**: อันดับอัปเดตแบบ real-time โดยไม่ต้อง refresh หน้า

---

#### 1.3 ทดสอบ Top 5 Only

**Scenario 3: มีเมนูมากกว่า 5 รายการ**

1. **สร้างออเดอร์หลายออเดอร์**:
   - สร้างออเดอร์ 10+ เมนูที่แตกต่างกัน
   - จ่ายเงินทั้งหมด

2. **ตรวจสอบ**:
   - เปิดหน้าเมนู
   - ตรวจสอบว่ามี badge 🔥 แสดงเพียงแค่ Top 5 เท่านั้น
   - เมนูที่อยู่อันดับ 6+ ไม่มี badge

**Expected Result**: Badge แสดงเฉพาะ Top 5 เมนูเท่านั้น

---

#### 1.4 ทดสอบ Edge Cases

**Scenario 4: ไม่มีออเดอร์**

1. **สถานะ**: ร้านอาหารไม่มีออเดอร์ที่ paid เลย

2. **ตรวจสอบ**:
   - เปิดหน้าเมนู
   - ตรวจสอบว่าไม่มี badge 🔥 แสดงบนเมนูใดๆ

**Expected Result**: ไม่มี badge แสดง (ไม่มี error)

---

**Scenario 5: ออเดอร์ไม่มี items**

1. **สร้างออเดอร์**: สร้างออเดอร์ว่าง (ไม่มี items)
2. **จ่ายเงิน**
3. **ตรวจสอบ**: ไม่มี error, ระบบยังทำงานปกติ

**Expected Result**: ระบบไม่ crash, ไม่มี badge แสดง

---

**Scenario 6: เมนูเดียวกันขายหลายครั้ง**

1. **สร้างออเดอร์**:
   - ออเดอร์ที่ 1: ข้าวผัด x 1
   - ออเดอร์ที่ 2: ข้าวผัด x 2
   - ออเดอร์ที่ 3: ข้าวผัด x 1
   - จ่ายเงินทั้งหมด

2. **ตรวจสอบ**:
   - ยอดขายรวม: ข้าวผัด = 4 จาน (1+2+1)
   - Badge แสดงตัวเลขที่ถูกต้อง

**Expected Result**: ยอดขายรวมถูกต้อง, badge แสดงอันดับที่ถูกต้อง

---

### ขั้นตอนที่ 2: ทดสอบ Performance

#### 2.1 ทดสอบความเร็ว

**วิธีทดสอบ**:

1. **สร้างข้อมูลจำนวนมาก**:
   - สร้างออเดอร์ 100+ ออเดอร์
   - จ่ายเงินทั้งหมด

2. **วัดเวลาโหลด**:
   ```dart
   // เพิ่มในโค้ดเพื่อ debug
   final stopwatch = Stopwatch()..start();
   await MenuSalesService().getTopSellingMenus(restaurantId).first;
   stopwatch.stop();
   debugPrint('⏱️ Menu sales calculation took: ${stopwatch.elapsedMilliseconds}ms');
   ```

3. **Expected Result**: 
   - ถ้าใช้ `MenuSalesService`: อาจใช้เวลา 500ms - 2s (ขึ้นกับจำนวนออเดอร์)
   - ถ้าใช้ `MenuSalesAggregator`: ควรใช้เวลา < 100ms

---

#### 2.2 ทดสอบ Firestore Read Operations

**วิธีตรวจสอบ**:

1. **เปิด Firebase Console**:
   - ไปที่ Firebase Console > Usage and Billing
   - ดู Firestore Read Operations

2. **สร้างออเดอร์**:
   - สร้างออเดอร์ 10 ออเดอร์
   - จ่ายเงินทั้งหมด
   - เปิดหน้าเมนู (refresh 5 ครั้ง)

3. **ตรวจสอบ Read Operations**:
   - **ถ้าใช้ MenuSalesService**: 
     - ควรอ่าน ~10 documents (จำนวนออเดอร์)
     - ถ้า refresh 5 ครั้ง = 50 reads
   
   - **ถ้าใช้ MenuSalesAggregator**:
     - ควรอ่าน 1 document (aggregate data)
     - ถ้า refresh 5 ครั้ง = 5 reads

**Expected Result**: Read operations ควรต่ำที่สุด (ใช้ aggregation)

---

### ขั้นตอนที่ 3: ทดสอบ UI/UX

#### 3.1 ทดสอบ Badge Design

**ตรวจสอบ**:
- [ ] Badge แสดงสัญลักษณ์ 🔥
- [ ] ตัวเลขอันดับแสดงถูกต้อง (1-5)
- [ ] Gradient สีส้ม-แดงสวยงาม
- [ ] Shadow มี depth
- [ ] Badge ไม่บังรูปภาพมากเกินไป
- [ ] Badge responsive (ขนาดเหมาะสมทุกหน้าจอ)

---

#### 3.2 ทดสอบ Responsive Layout

**ทดสอบบน**:
- [ ] Mobile (Android/iOS)
- [ ] Tablet (iPad/Android Tablet)
- [ ] Web Desktop (> 1024px)
- [ ] Web Mobile (< 768px)

**ตรวจสอบ**:
- [ ] Badge แสดงถูกต้องทุกขนาดหน้าจอ
- [ ] Layout ไม่แตก
- [ ] Menu card responsive

---

#### 3.3 ทดสอบ Loading States

**Scenario**:
1. ลบ cache
2. เปิดหน้าเมนู (internet ช้า)
3. ตรวจสอบว่ามี loading indicator หรือไม่

**Expected Result**: มี loading indicator, ไม่แสดง error ก่อน data มา

---

#### 3.4 ทดสอบ Error Handling

**Scenario**:
1. ปิด internet
2. เปิดหน้าเมนู
3. ตรวจสอบ error state

**Expected Result**: แสดง error message หรือ fallback UI, ไม่ crash

---

### ขั้นตอนที่ 4: ทดสอบด้วย Automated Tests

#### 4.1 Unit Tests

สร้างไฟล์: `test/services/menu_sales_service_test.dart`

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/services/menu_sales_service.dart';

void main() {
  group('MenuSalesService', () {
    test('should calculate sales correctly from orders', () {
      // Mock Firestore snapshot
      // Test calculation logic
      // Expected: ยอดขายถูกต้อง
    });
    
    test('should sort menus by quantity descending', () {
      // Test sorting
      // Expected: เรียงจากมากไปน้อย
    });
    
    test('should return top N menus only', () {
      // Test limit
      // Expected: ส่งคืนแค่ 5 อันดับแรก
    });
    
    test('should handle empty orders', () {
      // Test edge case
      // Expected: return empty list
    });
    
    test('should handle orders without items', () {
      // Test edge case
      // Expected: ไม่ error, return empty list
    });
  });
}
```

---

#### 4.2 Widget Tests

สร้างไฟล์: `test/widgets/instagram_menu_card_test.dart`

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/widgets/instagram_menu_card.dart';

void main() {
  testWidgets('should display rank badge when rank is provided', (tester) async {
    // Build widget with rank
    // Find badge widget
    // Verify badge is displayed with correct rank
  });
  
  testWidgets('should not display badge when rank is null', (tester) async {
    // Build widget without rank
    // Verify badge is not displayed
  });
}
```

---

### ขั้นตอนที่ 5: ทดสอบ Integration

#### 5.1 ทดสอบ End-to-End Flow

**Scenario**:
1. ลูกค้าสั่งอาหาร → สร้างออเดอร์
2. ร้านยืนยันออเดอร์
3. ร้านจ่ายเงิน (status = paid)
4. เปิดหน้าเมนู (ลูกค้า)
5. ตรวจสอบ badge แสดง

**Expected Result**: Flow ครบถ้วน, badge แสดงถูกต้อง

---

## 📊 Test Checklist

### ✅ Functional Tests
- [ ] การคำนวณยอดขายถูกต้อง
- [ ] การจัดอันดับถูกต้อง (Top 5)
- [ ] Badge แสดงตัวเลขอันดับถูกต้อง (1-5)
- [ ] Real-time updates ทำงาน
- [ ] Top 5 only (อันดับ 6+ ไม่มี badge)

### ✅ Edge Cases
- [ ] ไม่มีออเดอร์ (ไม่มี error)
- [ ] ไม่มีเมนู (ไม่มี error)
- [ ] ออเดอร์ไม่มี items (ไม่มี error)
- [ ] เมนูเดียวกันหลายออเดอร์ (ยอดรวมถูกต้อง)
- [ ] เมนูไม่ติดอันดับ (ไม่มี badge)

### ✅ Performance
- [ ] ความเร็วในการคำนวณ (< 2s สำหรับ 100 orders)
- [ ] Firestore reads ต่ำ (ควรใช้ aggregation)
- [ ] Cache ทำงาน

### ✅ UI/UX
- [ ] Badge design สวยงาม
- [ ] Responsive (ทุกขนาดหน้าจอ)
- [ ] Loading states
- [ ] Error handling

### ✅ Integration
- [ ] End-to-end flow ทำงาน
- [ ] ไม่มี memory leaks
- [ ] Dispose resources correctly

---

## 🔍 วิธีตรวจสอบข้อมูลใน Firestore

### ตรวจสอบ Orders Collection

1. เปิด Firebase Console
2. ไปที่ Firestore Database
3. ดู `orders` collection
4. ตรวจสอบ:
   - `status` = `paid`
   - `items` array มี menuId และ quantity
   - `restaurantId` ถูกต้อง

### ตรวจสอบ Menu Sales (ถ้าใช้ Aggregation)

1. ดู `menu_sales` collection
2. ตรวจสอบ document `{restaurantId}`:
   ```json
   {
     "restaurantId": "rest_123",
     "sales": {
       "menu_1": 10,
       "menu_2": 5,
       "menu_3": 3
     },
     "lastUpdated": "2024-01-01T00:00:00Z"
   }
   ```
3. ตรวจสอบว่ายอดขายถูกต้อง

---

## 🐛 Debug Tips

### 1. เพิ่ม Logging

```dart
// ใน MenuSalesService
debugPrint('📊 [MenuSales] Calculating sales for restaurant: $restaurantId');
debugPrint('   Orders count: ${snapshot.docs.length}');
debugPrint('   Sales map: $salesMap');
debugPrint('   Top 5: ${ranks.take(5).map((r) => '${r.menuId}: ${r.totalQuantity}').join(', ')}');
```

### 2. ตรวจสอบ Stream

```dart
stream: _menuSalesService.getTopSellingMenus(restaurantId, limit: 5)
  .listen((ranks) {
    debugPrint('🔥 Top 5 menus: ${ranks.map((r) => r.menuId).join(', ')}');
  }),
```

### 3. ตรวจสอบ UI State

```dart
StreamBuilder<List<MenuSaleRank>>(
  stream: ...,
  builder: (context, snapshot) {
    debugPrint('📱 Stream state: ${snapshot.connectionState}');
    debugPrint('   Has data: ${snapshot.hasData}');
    debugPrint('   Has error: ${snapshot.hasError}');
    // ...
  },
);
```

---

## ✅ Acceptance Criteria

ฟีเจอร์ผ่านการทดสอบเมื่อ:

1. ✅ **Functional**: คำนวณยอดขายและจัดอันดับถูกต้อง 100%
2. ✅ **Real-time**: อัปเดตทันทีเมื่อมีออเดอร์ใหม่ (ภายใน 2 วินาที)
3. ✅ **Performance**: โหลดเร็ว (< 2s), Firestore reads ต่ำ
4. ✅ **UI/UX**: Badge แสดงสวยงาม, responsive, ไม่มี error
5. ✅ **Edge Cases**: จัดการทุกกรณีได้ (ไม่มี crash)
6. ✅ **Integration**: ทำงานร่วมกับระบบอื่นได้

---

## 📝 Test Report Template

```markdown
## Test Report - Menu Sales Feature

**Date**: 2024-01-01
**Tester**: [Name]
**Version**: 1.0.0

### Test Results

#### Functional Tests
- [ ] Pass / [ ] Fail - การคำนวณยอดขาย
- [ ] Pass / [ ] Fail - การจัดอันดับ
- [ ] Pass / [ ] Fail - Badge display
- [ ] Pass / [ ] Fail - Real-time updates

#### Performance Tests
- [ ] Pass / [ ] Fail - Calculation speed (< 2s)
- [ ] Pass / [ ] Fail - Firestore reads (< 10 reads per update)

#### UI/UX Tests
- [ ] Pass / [ ] Fail - Badge design
- [ ] Pass / [ ] Fail - Responsive layout
- [ ] Pass / [ ] Fail - Loading states
- [ ] Pass / [ ] Fail - Error handling

### Issues Found
1. [Issue description]
2. [Issue description]

### Recommendations
1. [Recommendation]
2. [Recommendation]
```

---

**Happy Testing! 🧪✨**

