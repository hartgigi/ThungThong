# Troubleshooting Guide - เมนูยอดนิยมไม่แสดง Badge

## 🔍 ขั้นตอนการ Debug

### Step 1: รันแอปและดู Logs

หลังจาก update code แล้ว ให้:

1. **Restart แอป** (hot reload อาจไม่พอ)
2. **สร้างออเดอร์ใหม่และจ่ายเงิน**
3. **เปิดหน้าเมนู** (MenuViewScreen)
4. **ดู logs ใน console**

---

## 📋 Logs ที่ควรเห็น

### ✅ ถ้าทุกอย่างทำงานถูกต้อง จะเห็น:

```
🔥 [MenuSalesService] Starting getTopSellingMenus for restaurant: <restaurantId>
🔥 [MenuSalesService] Orders query result: 1 paid orders
🔥 [MenuSalesService] Calculated sales for 3 unique menus
   - Menu HPofXZQRuGk12WgISz4b: 10 items
   - Menu KFhZp0epXcnbmvsbCMsh: 5 items
   - Menu feDjPd0dudoY5B0m3Huo: 2 items
🔥 [MenuSalesService] Top 5 menus: HPofXZQRuGk12WgISz4b(10), KFhZp0epXcnbmvsbCMsh(5), feDjPd0dudoY5B0m3Huo(2)
🔥 [MenuViewScreen] Sales stream state: ConnectionState.active, hasData: true, hasError: false
🔥 [MenuViewScreen] Top selling menus count: 3
   - Rank 1: HPofXZQRuGk12WgISz4b (10 items)
   - Rank 2: KFhZp0epXcnbmvsbCMsh (5 items)
   - Rank 3: feDjPd0dudoY5B0m3Huo (2 items)
🔥 ✅ Menu "เส้นบุก" (HPofXZQRuGk12WgISz4b) has rank: 1
🔥 ✅ Menu "น้ำจิ้มซีฟู๊ด" (KFhZp0epXcnbmvsbCMsh) has rank: 2
🔥 ✅ Menu "น้ำจิ้มหมูกระทะ" (feDjPd0dudoY5B0m3Huo) has rank: 3
```

---

## ❌ ปัญหาที่พบบ่อย

### ปัญหา 1: "Orders query result: 0 paid orders"

**สาเหตุ**: Query ไม่เจอ orders ที่ status = "paid"

**วิธีแก้**:
1. ตรวจสอบใน Firestore Console:
   - ไปที่ Firebase Console → Firestore Database
   - ดู `orders` collection
   - ตรวจสอบว่า order มี `status = "paid"` (string) หรือไม่

2. ตรวจสอบว่า restaurantId ถูกต้อง:
   - ดู log: `Starting getTopSellingMenus for restaurant: <id>`
   - ตรวจสอบว่า id ตรงกับ restaurantId ใน order หรือไม่

3. **ถ้ามี error เกี่ยวกับ Firestore Index**:
   - Error message จะมี link สำหรับสร้าง index
   - คลิก link เพื่อสร้าง index อัตโนมัติ
   - หรือสร้าง manual:
     - Collection: `orders`
     - Fields: `restaurantId` (Ascending), `status` (Ascending)

---

### ปัญหา 2: "Calculated sales for 0 unique menus"

**สาเหตุ**: Orders ไม่มี items หรือ items ไม่มี menuId/quantity

**วิธีแก้**:
1. ตรวจสอบใน Firestore:
   - ดู order document
   - ตรวจสอบว่า `items` array มีข้อมูลหรือไม่
   - ตรวจสอบว่าแต่ละ item มี:
     - `menuId` (string)
     - `quantity` (number)

2. ตรวจสอบ logs:
   - ดู log: `📋 Order has X items, X unique menu IDs`
   - ดู log: `📋 Menu IDs in order: ...`
   - ตรวจสอบว่า menuIds ไม่ว่าง

---

### ปัญหา 3: "Menu ... has no rank. Available menuIds in ranks: ..."

**สาเหตุ**: menu.id ไม่ตรงกับ menuId ใน orders.items

**ตัวอย่าง log**:
```
❌ Menu "เส้นบุก" (HPofXZQRuGk12WgISz4b) has no rank. Available menuIds in ranks: menu_doc_id_1, menu_doc_id_2
```

**วิธีแก้**:
1. ตรวจสอบว่า menu.id ใน Firestore ตรงกับ menuId ที่ใช้ใน order items หรือไม่
2. **ปัญหาที่พบบ่อย**: menu.id อาจเป็น document ID ใน Firestore แต่ order items ใช้ field `id` ที่ต่างกัน

**วิธีตรวจสอบ**:
- ดู menu document ใน Firestore
- ตรวจสอบว่า:
  - Document ID = `HPofXZQRuGk12WgISz4b` (ใช่หรือไม่)
  - Field `id` (ถ้ามี) = `HPofXZQRuGk12WgISz4b` (ใช่หรือไม่)

**วิธีแก้**:
- ถ้า menu.id ใช้ document ID ให้ตรวจสอบว่า order items ใช้ document ID
- ถ้า menu.id ใช้ field `id` ให้ตรวจสอบว่า order items ใช้ field `id` เหมือนกัน

---

### ปัญหา 4: ไม่มี logs เลย (ไม่มี [MenuSalesService] logs)

**สาเหตุ**: Stream ไม่ได้ถูก listen หรือมี error

**วิธีแก้**:
1. ตรวจสอบว่า `getTopSellingMenus` ถูกเรียกหรือไม่
2. ตรวจสอบว่า `restaurantId` ไม่เป็น null หรือ empty
3. ตรวจสอบ error logs (อาจมี error ที่ซ่อนอยู่)

---

### ปัญหา 5: Stream state: waiting (ไม่มี data)

**สาเหตุ**: Stream ยังไม่ได้ emit data หรือ query ใช้เวลานาน

**วิธีแก้**:
1. รอสักครู่ (stream อาจใช้เวลาสักครู่)
2. ตรวจสอบ network connection
3. ตรวจสอบ Firestore rules (อาจ block read)

---

## 🔧 Quick Fixes

### Fix 1: ตรวจสอบ Firestore Data

```dart
// เพิ่มในโค้ดเพื่อ debug (ชั่วคราว)
void _debugFirestoreData(String restaurantId) async {
  final orders = await FirebaseFirestore.instance
      .collection('orders')
      .where('restaurantId', isEqualTo: restaurantId)
      .where('status', isEqualTo: 'paid')
      .get();
  
  debugPrint('📊 Found ${orders.docs.length} paid orders');
  for (var doc in orders.docs) {
    final data = doc.data();
    debugPrint('   Order ${doc.id}: status=${data['status']}, items=${data['items']?.length ?? 0}');
  }
}
```

### Fix 2: ตรวจสอบ Menu IDs

```dart
// เพิ่มในโค้ดเพื่อ debug (ชั่วคราว)
void _debugMenuIds(List<MenuModel> menus) {
  debugPrint('📋 All menu IDs:');
  for (var menu in menus) {
    debugPrint('   - ${menu.name}: id=${menu.id}');
  }
}
```

---

## ✅ Checklist

เมื่อ badge ไม่แสดง ให้ตรวจสอบตามลำดับ:

- [ ] **Step 1**: ดู logs ว่ามี paid orders หรือไม่
  - ถ้า 0 → ตรวจสอบ Firestore data และ status
  - ถ้ามี → ไปต่อ Step 2

- [ ] **Step 2**: ดู logs ว่ามี calculated sales หรือไม่
  - ถ้า 0 → ตรวจสอบ order items
  - ถ้ามี → ไปต่อ Step 3

- [ ] **Step 3**: ดู logs ว่า rankMap มีข้อมูลหรือไม่
  - ถ้าไม่มี → ตรวจสอบ stream
  - ถ้ามี → ไปต่อ Step 4

- [ ] **Step 4**: ดู logs ใน itemBuilder ว่า menu.id match กับ menuIds ใน rankMap หรือไม่
  - ถ้าไม่ match → ปัญหาคือ menu.id ไม่ตรงกับ menuId ใน orders
  - ถ้า match → ปัญหาอาจอยู่ที่ UI rendering

---

## 📝 ส่ง Logs มาให้ Debug

เมื่อรันแอปแล้ว ให้ copy logs ที่เกี่ยวข้องทั้งหมดมาด้วย โดยเฉพาะ:

1. Logs ที่ขึ้นต้นด้วย `🔥 [MenuSalesService]`
2. Logs ที่ขึ้นต้นด้วย `🔥 [MenuViewScreen]`
3. Logs ที่ขึ้นต้นด้วย `🔥 ✅` หรือ `❌`
4. Error logs (ถ้ามี)

---

**รันแอปอีกครั้งและส่ง logs มาให้ดูครับ!** 🔍

