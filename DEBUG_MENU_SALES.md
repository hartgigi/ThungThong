# Debug Guide - เมนูยอดนิยมไม่แสดง Badge 🔥

## 🔍 วิธี Debug

### Step 1: ตรวจสอบ Debug Logs

หลังจากรันโค้ดที่ update แล้ว ให้ดู logs ใน console:

#### Logs ที่ควรเห็น:

```
🔥 [MenuSalesService] Starting getTopSellingMenus for restaurant: <restaurantId>
🔥 [MenuSalesService] Orders query result: X paid orders
🔥 [MenuSalesService] Calculated sales for X unique menus
   - Menu <menuId>: X items
🔥 [MenuSalesService] Top 5 menus: <menuId>(quantity), ...
🔥 [MenuViewScreen] Sales stream state: ...
🔥 [MenuViewScreen] Top selling menus count: X
   - Rank 1: <menuId> (X items)
```

---

### Step 2: ตรวจสอบใน Firestore Console

1. **เปิด Firebase Console** → Firestore Database
2. **ตรวจสอบ Orders Collection**:
   - ดู order ที่เพิ่งจ่ายเงิน
   - ตรวจสอบว่า `status` = `"paid"` (string ไม่ใช่ enum)
   - ตรวจสอบว่า `restaurantId` ถูกต้อง
   - ตรวจสอบว่า `items` array มีข้อมูล

**ตัวอย่าง Order Document ที่ถูกต้อง**:
```json
{
  "id": "order_123",
  "restaurantId": "rest_123",
  "status": "paid",  // ← ต้องเป็น string "paid"
  "items": [
    {
      "menuId": "menu_1",
      "menuName": "ข้าวผัด",
      "quantity": 2,
      "price": 50
    },
    {
      "menuId": "menu_2",
      "menuName": "ผัดไทย",
      "quantity": 1,
      "price": 60
    }
  ],
  "paidAt": "2024-01-01T00:00:00Z"
}
```

---

### Step 3: ตรวจสอบปัญหา

#### ❌ ถ้าเห็น log: "Orders query result: 0 paid orders"

**สาเหตุ**: Query ไม่เจอ orders ที่ status = "paid"

**วิธีแก้**:
1. ตรวจสอบใน Firestore ว่า order มี status = "paid" หรือไม่
2. ตรวจสอบว่า restaurantId ถูกต้อง
3. ตรวจสอบ Firestore Index (อาจต้องสร้าง composite index)

**วิธีสร้าง Index**:
- Firebase Console → Firestore → Indexes
- หรือดู error message ใน logs จะมี link สำหรับสร้าง index

---

#### ❌ ถ้าเห็น log: "Calculated sales for 0 unique menus"

**สาเหตุ**: Orders ไม่มี items หรือ items ไม่มี menuId

**วิธีแก้**:
1. ตรวจสอบว่า order.items มีข้อมูลหรือไม่
2. ตรวจสอบว่า items มี menuId และ quantity หรือไม่

---

#### ❌ ถ้าเห็น log: "Sales stream state: waiting" หรือไม่มี logs เลย

**สาเหตุ**: Stream ไม่ได้ถูก listen หรือมี error

**วิธีแก้**:
1. ตรวจสอบว่า StreamBuilder ถูกเรียกหรือไม่
2. ตรวจสอบ error logs
3. ตรวจสอบว่า restaurantId ไม่เป็น null หรือ empty

---

#### ❌ ถ้าเห็น log: "Top selling menus count: X" แต่ badge ไม่แสดง

**สาเหตุ**: rankMap ไม่ match กับ menu.id

**วิธีแก้**:
1. ตรวจสอบว่า menu.id ตรงกับ menuId ใน orders.items หรือไม่
2. เพิ่ม debug log ใน itemBuilder เพื่อตรวจสอบ rank:

```dart
itemBuilder: (context, index) {
  final menu = menusToShow[index];
  final rank = rankMap[menu.id] ?? 0;
  debugPrint('🔥 Menu ${menu.name} (${menu.id}): rank = $rank');
  // ...
}
```

---

## 🐛 Common Issues

### Issue 1: Firestore Index Missing

**Error Message**: 
```
FirebaseError: The query requires an index
```

**Solution**: 
1. คลิก link ใน error message เพื่อสร้าง index
2. หรือสร้าง manual:
   - Collection: `orders`
   - Fields: `restaurantId` (Ascending), `status` (Ascending)

---

### Issue 2: Status Format ไม่ตรง

**Problem**: 
- Order status ใน Firestore อาจเป็น enum format เช่น `OrderStatus.paid` แทนที่จะเป็น `"paid"`

**Solution**: 
- ตรวจสอบ `OrderModel.toMap()` ว่าใช้ `status.toString().split('.').last` หรือไม่
- ถ้าไม่ใช่ แก้ให้ตรงกับ format ที่ Firestore เก็บ

---

### Issue 3: Menu ID ไม่ตรง

**Problem**: 
- menuId ใน orders.items ไม่ตรงกับ menu.id ใน menus collection

**Solution**: 
- ตรวจสอบว่าเมื่อสร้าง order ใช้ menu.id ที่ถูกต้องหรือไม่
- ตรวจสอบว่า menu.id ใน Firestore ตรงกับ menuId ใน order items

---

## 🔧 Quick Fix Checklist

- [ ] ตรวจสอบ logs ว่ามี paid orders หรือไม่
- [ ] ตรวจสอบ Firestore ว่า order status = "paid"
- [ ] ตรวจสอบว่า order.items มีข้อมูล
- [ ] ตรวจสอบว่า menu.id ตรงกับ menuId ใน orders
- [ ] ตรวจสอบ Firestore Index
- [ ] ตรวจสอบว่า StreamBuilder ทำงาน
- [ ] ตรวจสอบว่า rankMap มีข้อมูล
- [ ] ตรวจสอบว่า InstagramMenuCard รับ rank parameter

---

## 📝 Debug Code Snippet

เพิ่มใน `MenuViewScreen` เพื่อ debug:

```dart
itemBuilder: (context, index) {
  final menu = menusToShow[index];
  final rank = rankMap[menu.id] ?? 0;
  
  // Debug log
  if (rank > 0) {
    debugPrint('🔥 ✅ Menu "${menu.name}" (${menu.id}) has rank: $rank');
  } else {
    debugPrint('❌ Menu "${menu.name}" (${menu.id}) has no rank. Available ranks: ${rankMap.keys.join(', ')}');
  }
  
  return InstagramMenuCard(
    menu: menu,
    rank: rank > 0 ? rank : null,
    // ...
  );
}
```

---

ลองรันแอปอีกครั้งและดู logs แล้วส่ง logs มาให้ดูครับ!

