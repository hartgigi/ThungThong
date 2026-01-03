# Debug Guide - Listeners ไม่ทำงาน

## 🔍 วิธี Debug

### Step 1: ตรวจสอบ Logs เมื่อ App เริ่มต้น

เมื่อเปิด Restaurant Home Screen ควรเห็น logs:

```
🔧 [RestaurantHomeScreen] Starting listener setup...
🔔 [RestaurantHomeScreen] Initializing NotificationListener for restaurant: <restaurantId>
✅ [NotificationListener] Initialized for restaurant: <restaurantId>
✅ [NotificationListener] Subscribed to OrderCreatedEvent for restaurant: <restaurantId>
✅ [NotificationListener] Subscribed to OrderStatusChangedEvent for restaurant: <restaurantId>
🖨️ [RestaurantHomeScreen] Initializing OrderPrintListener for restaurant: <restaurantId>
✅ [OrderPrintListener] Subscribed to order events for restaurant: <restaurantId>
✅ [OrderPrintListener] Initialized successfully
✅ [RestaurantHomeScreen] All listeners setup complete
```

---

### Step 2: ตรวจสอบ Logs เมื่อสร้าง Order

เมื่อลูกค้าสั่งอาหาร ควรเห็น logs:

```
📢 [OrderEvent] Emitting order created event: <orderId> (Table <tableNumber>, Restaurant: <restaurantId>)
   👂 Listeners registered: 2
   🔔 [OrderEvent] Notifying listener #1/2
🖨️ [OrderPrintListener] Received OrderCreatedEvent for order: <orderId>
✅ [OrderEvent] Listener #1 completed
   🔔 [OrderEvent] Notifying listener #2/2
🔔 [NotificationListener] Received OrderCreatedEvent for order: <orderId>
✅ [OrderEvent] Listener #2 completed
✅ [OrderEvent] Finished notifying all listeners
```

---

### ❌ ถ้าเห็น log: "WARNING: No listeners registered!"

**สาเหตุ**: Listeners ยังไม่ได้ initialize หรือถูก dispose ไปแล้ว

**วิธีแก้**:
1. ตรวจสอบว่า Restaurant Home Screen ถูกเปิดหรือไม่
2. ตรวจสอบว่า `initState()` ถูกเรียกหรือไม่
3. ตรวจสอบ logs ว่า listeners ถูก initialize หรือไม่

---

### ❌ ถ้าไม่เห็น logs: "[OrderPrintListener] Received OrderCreatedEvent"

**สาเหตุ**: Listener ไม่ได้ subscribe หรือ event ไม่ถูก emit

**วิธีแก้**:
1. ตรวจสอบว่า `emitOrderCreated` ถูกเรียกหรือไม่ (ควรเห็น log: `📢 [OrderEvent] Emitting`)
2. ตรวจสอบว่า listener ถูก subscribe หรือไม่ (ควรเห็น log: `✅ [OrderPrintListener] Subscribed`)
3. ตรวจสอบว่า restaurantId ตรงกันหรือไม่

---

### ❌ ถ้าไม่เห็น logs: "[NotificationListener] Received OrderCreatedEvent"

**สาเหตุ**: NotificationListener ไม่ได้ subscribe หรือ event ไม่ถูก emit

**วิธีแก้**:
1. ตรวจสอบว่า `emitOrderCreated` ถูกเรียกหรือไม่
2. ตรวจสอบว่า NotificationListener ถูก initialize หรือไม่
3. ตรวจสอบว่า restaurantId ตรงกันหรือไม่

---

## 🐛 Common Issues

### Issue 1: Listeners ไม่ถูก Initialize

**Problem**: เมื่อเปิด Restaurant Home Screen ไม่เห็น logs ของ listeners

**Solution**: 
- ตรวจสอบว่า `initState()` ทำงาน
- ตรวจสอบว่า `addPostFrameCallback` ถูกเรียก
- ตรวจสอบว่า restaurantId ไม่เป็น null

---

### Issue 2: Event ไม่ถูก Emit

**Problem**: ไม่เห็น log `📢 [OrderEvent] Emitting`

**Solution**:
- ตรวจสอบว่า `createOrder` ใน `database_service.dart` ถูกเรียก
- ตรวจสอบว่า order.id ไม่ว่าง
- ตรวจสอบว่า Firestore write สำเร็จ

---

### Issue 3: Restaurant ID ไม่ตรง

**Problem**: เห็น logs แต่ listeners ไม่ทำงาน

**Solution**:
- ตรวจสอบว่า restaurantId ใน order ตรงกับ restaurantId ที่ listener initialize หรือไม่
- ดู logs: `⚠️ [OrderPrintListener] Order ... is not for this restaurant`

---

## 📝 Checklist

- [ ] App เริ่มต้น → เห็น logs listeners initialize
- [ ] สร้าง order → เห็น log `📢 [OrderEvent] Emitting`
- [ ] เห็น log `👂 Listeners registered: 2` (อย่างน้อย 2 listeners)
- [ ] เห็น log `[OrderPrintListener] Received OrderCreatedEvent`
- [ ] เห็น log `[NotificationListener] Received OrderCreatedEvent`
- [ ] เห็น log `[OrderPrintListener] Starting auto-print`
- [ ] เห็น log `🔔 [NotificationListener] Sending notification`

---

**รันแอปอีกครั้งและส่ง logs ทั้งหมดมาดูครับ!** 🔍

