# สาเหตุที่บิลไม่ออก - คู่มือแก้ปัญหา

## สรุป: มี **13 ปัญหาหลัก** ที่อาจทำให้บิลไม่ออก

---

## ปัญหาก่อนการพิมพ์ (Early Checks - Skip Printing)

### 1. **OrderPrintListener ไม่ Initialize หรือ Disposed**
- **อาการ**: `⚠️ [OrderPrintListener] Listener not initialized or disposed - skipping print`
- **สาเหตุ**: 
  - App เริ่มทำงานใหม่ แต่ listener ยังไม่ initialize
  - Listener ถูก dispose แล้ว
- **วิธีแก้**: รอให้ listener initialize เสร็จ หรือ login ใหม่

### 2. **Order ไม่ใช่ของร้านนี้ (Restaurant ID ไม่ตรง)**
- **อาการ**: `⚠️ [OrderPrintListener] Order ... is not for this restaurant`
- **สาเหตุ**: Order สร้างจากร้านอื่น
- **วิธีแก้**: ไม่ต้องแก้ (เป็นปกติ)

### 3. **Order ID ว่าง**
- **อาการ**: `⚠️ [OrderPrintListener] Order has no ID - skipping print`
- **สาเหตุ**: Order ไม่มี ID (เกิด error ในการสร้าง order)
- **วิธีแก้**: ตรวจสอบการสร้าง order

### 4. **Order กำลังพิมพ์อยู่แล้ว (Duplicate Print)**
- **อาการ**: `⚠️ [OrderPrintListener] Order ... is already printing - skipping duplicate`
- **สาเหตุ**: Order ถูกส่งมาพิมพ์ซ้ำในเวลาเดียวกัน
- **วิธีแก้**: ไม่ต้องแก้ (ระบบป้องกันการพิมพ์ซ้ำ)

### 5. **Order พิมพ์ไปแล้ว (printedAt != null)**
- **อาการ**: `⚠️ [OrderPrintListener] Order ... already printed (Firestore printedAt: ...) - skipping`
- **สาเหตุ**: Order พิมพ์ไปแล้วโดย device นี้หรือ device อื่น
- **วิธีแก้**: ไม่ต้องแก้ (เป็นปกติ - ป้องกันการพิมพ์ซ้ำ)

### 6. **Order Status ไม่ใช่ Pending**
- **อาการ**: `⚠️ [OrderPrintListener] Order ... is not pending (status: ...) - skipping print`
- **สาเหตุ**: Order status เปลี่ยนจาก `pending` เป็น `confirmed`, `preparing`, etc. ก่อนพิมพ์
- **วิธีแก้**: ตรวจสอบว่าทำไม order status เปลี่ยนเร็วก่อนพิมพ์

### 7. **ไม่มี Printer Available**
- **อาการ**: `⚠️ [OrderPrintListener] No printers available - skipping print`
- **สาเหตุ**: 
  - ไม่มี printer ในระบบ
  - Printer stream ยังไม่ load
- **วิธีแก้**: เพิ่ม printer ในระบบ

### 8. **Restaurant Data ไม่ได้ Load**
- **อาการ**: `⚠️ [OrderPrintListener] Restaurant data not loaded - skipping print`
- **สาเหตุ**: Restaurant data stream ยังไม่ load
- **วิธีแก้**: รอให้ restaurant data load เสร็จ

---

## ปัญหาระหว่างการพิมพ์ (During Print Process)

### 9. **Transaction ไม่สำเร็จ (Device อื่นพิมพ์ไปแล้ว)**
- **อาการ**: `⚠️ [OrderPrintListener] Order ... already printed by another device (Firestore printedAt exists) - skipping`
- **สาเหตุ**: Device อื่นชนะ transaction และพิมพ์ไปแล้ว
- **วิธีแก้**: ไม่ต้องแก้ (เป็นปกติ - ป้องกันการพิมพ์ซ้ำ)

### 10. **ไม่มี Auto-Print Printer**
- **อาการ**: `⚠️ [OrderPrintListener] No printers available for order ...` (หลังจาก transaction สำเร็จ)
- **สาเหตุ**: 
  - มี printer แต่ `autoPrint = false` ทั้งหมด
  - หรือไม่มี printer เลย
- **วิธีแก้**: 
  - ตั้งค่า `autoPrint = true` ให้ printer
  - หรือเพิ่ม printer ใหม่

### 11. **Network Offline (สำหรับ Non-Local Printer)**
- **อาการ**: `📡 [OrderPrintListener] Network offline - queueing print for order ...`
- **สาเหตุ**: 
  - Internet offline (สำหรับ PDF/AirPrint/Bluetooth/Cloud printer)
  - Network check timeout
- **วิธีแก้**: 
  - ตรวจสอบ internet connection
  - หรือใช้ local network printer (192.168.x.x)

### 12. **Printer Connection Error**
- **อาการ**: 
  - `❌ [Network Print] เกิดข้อผิดพลาด: ไม่สามารถเชื่อมต่อเครื่องพิมพ์ได้`
  - `❌ [OrderPrintListener] Failed to print to ... after 2 attempts`
- **สาเหตุ**: 
  - เครื่องพิมพ์ offline/ปิด
  - Network printer IP ผิด
  - Port ผิด (default 9100)
  - Firewall block
  - เครื่องพิมพ์ไม่ตอบสนอง
- **วิธีแก้**: 
  - ตรวจสอบว่าเครื่องพิมพ์เปิดอยู่
  - ตรวจสอบ IP address และ port
  - ตรวจสอบ network connection
  - ตรวจสอบ firewall

### 13. **Printer Service Error**
- **อาการ**: 
  - `❌ [OrderPrintListener] Error in auto-print: ...`
  - Error ในการสร้าง receipt
  - Error ในการส่งข้อมูลไป printer
- **สาเหตุ**: 
  - สร้าง receipt ไม่ได้ (font error, image error, memory error)
  - ส่งข้อมูลไป printer ไม่ได้ (socket error, timeout)
- **วิธีแก้**: 
  - ตรวจสอบ logs เพื่อดู error detail
  - ตรวจสอบ memory usage
  - ตรวจสอบ network stability

---

## สรุปตาม Log Messages

ตรวจสอบ logs ว่ามีข้อความใด:

| Log Message | ปัญหา | วิธีแก้ |
|------------|-------|---------|
| `Listener not initialized` | Listener ยังไม่พร้อม | รอให้ initialize หรือ login ใหม่ |
| `No printers available` | ไม่มี printer | เพิ่ม printer |
| `already printed` | พิมพ์ไปแล้ว | ไม่ต้องแก้ (ปกติ) |
| `is not pending` | Order status เปลี่ยน | ตรวจสอบ order status |
| `Network offline` | Internet หลุด | ตรวจสอบ internet หรือใช้ local printer |
| `ไม่สามารถเชื่อมต่อเครื่องพิมพ์ได้` | Printer offline/error | ตรวจสอบเครื่องพิมพ์ |

---

## ตรวจสอบ Logs เพื่อหาสาเหตุ

1. **เปิด Flutter DevTools หรือ Debug Console**
2. **ค้นหา log ที่ขึ้นต้นด้วย**:
   - `⚠️ [OrderPrintListener]` - มีปัญหา (skip printing)
   - `❌ [OrderPrintListener]` - Error
   - `📡 [OrderPrintListener]` - Network/Queue
   - `✅ [OrderPrintListener]` - สำเร็จ

3. **ดู log message เพื่อหาสาเหตุ** (ตามตารางด้านบน)

---

## ตัวอย่าง Log ที่บิลไม่ออก

### กรณีที่ 1: ไม่มี Printer
```
⚠️ [OrderPrintListener] No printers available - skipping print
```
**วิธีแก้**: เพิ่ม printer

### กรณีที่ 2: Printer Offline
```
❌ [Network Print] เกิดข้อผิดพลาด: ไม่สามารถเชื่อมต่อเครื่องพิมพ์ได้
❌ [OrderPrintListener] Failed to print to Printer 192.168.1.100 after 2 attempts
⚠️ [OrderPrintListener] Auto-print failed: all 1 printers failed
🔄 [OrderPrintListener] Rolled back printedAt for order ... - will retry
```
**วิธีแก้**: ตรวจสอบเครื่องพิมพ์ (เปิดอยู่, IP ถูกต้อง, network เชื่อมต่อ)

### กรณีที่ 3: Order Status เปลี่ยน
```
⚠️ [OrderPrintListener] Order ... is not pending (status: confirmed) - skipping print
```
**วิธีแก้**: ตรวจสอบว่าทำไม order status เปลี่ยนเร็วก่อนพิมพ์

### กรณีที่ 4: Network Offline
```
📡 [OrderPrintListener] Network offline - queueing print for order ...
```
**วิธีแก้**: ตรวจสอบ internet หรือใช้ local network printer

---

## สรุป

**มีทั้งหมด 13 ปัญหาหลัก** ที่อาจทำให้บิลไม่ออก:

- **ก่อนการพิมพ์**: 8 ปัญหา (checks ที่ skip printing)
- **ระหว่างการพิมพ์**: 5 ปัญหา (transaction, printer, network, service errors)

**วิธีตรวจสอบ**: ดู logs เพื่อหาสาเหตุ (ตาม log messages ในตารางด้านบน)

