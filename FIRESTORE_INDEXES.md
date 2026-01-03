# Firestore Indexes สำหรับฟีเจอร์ "เมนูแนะนำ"

## Required Indexes

### 1. Composite Index สำหรับ Orders Query (ถ้าใช้ MenuSalesService แบบเดิม)

```json
{
  "collectionGroup": "orders",
  "queryScope": "COLLECTION",
  "fields": [
    {
      "fieldPath": "restaurantId",
      "order": "ASCENDING"
    },
    {
      "fieldPath": "status",
      "order": "ASCENDING"
    },
    {
      "fieldPath": "paidAt",
      "order": "DESCENDING"
    }
  ]
}
```

**วิธีสร้าง:**
1. ไปที่ Firebase Console > Firestore > Indexes
2. คลิก "Create Index"
3. Collection ID: `orders`
4. Fields:
   - `restaurantId` (Ascending)
   - `status` (Ascending)
   - `paidAt` (Descending) - optional สำหรับ date filtering
5. Query scope: Collection
6. คลิก "Create"

**หรือใช้ link จาก error message:**
- เมื่อ query แล้ว Firestore จะแสดง error พร้อม link สำหรับสร้าง index
- คลิก link เพื่อสร้าง index อัตโนมัติ

---

## Security Rules

### Firestore Rules

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    
    // Menu Sales Aggregate Collection
    match /menu_sales/{restaurantId} {
      // ทุกคนอ่านได้ (public data สำหรับแสดงเมนูแนะนำ)
      allow read: if true;
      
      // เขียนได้เฉพาะ authenticated users หรือ server
      // ควรใช้ Cloud Functions สำหรับเขียน (แนะนำ)
      allow write: if request.auth != null 
        && request.resource.data.restaurantId == restaurantId
        && request.resource.data.diff(resource.data).affectedKeys()
          .hasOnly(['sales', 'lastUpdated', 'restaurantId']);
      
      // Deny all other operations
      allow delete: if false;
    }
    
    // Orders Collection (existing rules)
    match /orders/{orderId} {
      // ... existing rules
      
      // สำหรับ menu sales service ต้องอ่านได้
      allow read: if request.auth != null 
        || resource.data.restaurantId != null;
    }
  }
}
```

---

## Cloud Functions (Optional - สำหรับ Production Scale)

### functions/index.js

```javascript
const functions = require('firebase-functions');
const admin = require('firebase-admin');
admin.initializeApp();

/**
 * Aggregate menu sales when order status changes to paid
 * This runs server-side and is more efficient for large scale
 */
exports.aggregateMenuSales = functions.firestore
  .document('orders/{orderId}')
  .onUpdate(async (change, context) => {
    const after = change.after.data();
    const before = change.before.data();
    
    // เช็คว่าเปลี่ยนเป็น paid หรือไม่
    if (after.status !== 'paid' || before.status === 'paid') {
      return null; // ไม่ต้อง aggregate
    }
    
    const restaurantId = after.restaurantId;
    const items = after.items || [];
    
    if (!restaurantId || items.length === 0) {
      console.log('Skipping aggregation: invalid data');
      return null;
    }
    
    try {
      const salesRef = admin.firestore()
        .collection('menu_sales')
        .doc(restaurantId);
      
      const updates = {
        restaurantId: restaurantId,
        lastUpdated: admin.firestore.FieldValue.serverTimestamp(),
      };
      
      // Aggregate sales from order items
      items.forEach(item => {
        if (item.menuId && item.quantity > 0) {
          updates[`sales.${item.menuId}`] = admin.firestore.FieldValue.increment(item.quantity);
        }
      });
      
      await salesRef.set(updates, { merge: true });
      
      console.log(`Updated menu sales for restaurant: ${restaurantId}`);
      return null;
    } catch (error) {
      console.error('Error aggregating menu sales:', error);
      throw error;
    }
  });
```

**Deploy:**
```bash
firebase deploy --only functions:aggregateMenuSales
```

---

## Migration Guide (ถ้าเปลี่ยนจาก MenuSalesService เป็น MenuSalesAggregator)

### Step 1: Backfill Existing Data

สร้าง script สำหรับ aggregate ข้อมูลเก่า:

```dart
// scripts/backfill_menu_sales.dart
Future<void> backfillMenuSales(String restaurantId) async {
  final orders = await _firestore
      .collection('orders')
      .where('restaurantId', isEqualTo: restaurantId)
      .where('status', isEqualTo: 'paid')
      .get();
  
  final salesMap = <String, int>{};
  
  for (var doc in orders.docs) {
    final data = doc.data();
    final items = data['items'] as List<dynamic>? ?? [];
    
    for (var item in items) {
      final menuId = item['menuId'] as String? ?? '';
      final quantity = (item['quantity'] as num?)?.toInt() ?? 0;
      
      if (menuId.isNotEmpty && quantity > 0) {
        salesMap[menuId] = (salesMap[menuId] ?? 0) + quantity;
      }
    }
  }
  
  // Save to menu_sales collection
  final salesRef = _firestore.collection('menu_sales').doc(restaurantId);
  final updates = <String, dynamic>{
    'restaurantId': restaurantId,
    'lastUpdated': FieldValue.serverTimestamp(),
  };
  
  salesMap.forEach((menuId, quantity) {
    updates['sales.$menuId'] = quantity;
  });
  
  await salesRef.set(updates, SetOptions(merge: true));
}
```

### Step 2: Update Code

1. แทนที่ `MenuSalesService` ด้วย `MenuSalesAggregator`
2. Update `MenuViewScreen` ให้ใช้ `MenuSalesAggregator`
3. Initialize aggregator ใน `RestaurantHomeScreen` หรือ `main.dart`

### Step 3: Test

1. Test ว่าอันดับถูกต้อง
2. Test real-time updates
3. Test performance (ควรเร็วขึ้นมาก)

---

## Performance Comparison

### MenuSalesService (เดิม)
- Query: ~1000+ documents (all paid orders)
- Read operations: ~1000+ reads per update
- Cost: High (especially with many orders)
- Speed: Slow (calculates every time)

### MenuSalesAggregator (ใหม่)
- Query: 1 document (aggregate data)
- Read operations: 1 read per update
- Cost: Low (1 read vs 1000+ reads)
- Speed: Fast (pre-calculated)

**Savings:**
- Cost: ลด ~99% (1 read vs 1000+ reads)
- Speed: เร็วขึ้น ~100x
- Scalability: รองรับได้หลายพันออเดอร์

