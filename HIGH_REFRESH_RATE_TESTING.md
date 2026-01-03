# วิธีทดสอบ High Refresh Rate (120Hz) Support

## 📱 วิธีตรวจสอบว่าแอปใช้ High Refresh Rate

### 1. เปิดใช้งาน High Refresh Rate บนเครื่อง
**Android:**
- ไปที่ Settings → Display → Screen refresh rate
- เลือก "High" หรือ "120Hz" (ถ้ามี)
- หรือไปที่ Developer Options → Force peak refresh rate

**iOS (iPhone 13 Pro หรือใหม่กว่า):**
- ไปที่ Settings → Accessibility → Motion → Limit Frame Rate (ปิด)
- หรือใช้ Control Center เพื่อเปิด ProMotion (120Hz)

### 2. ตรวจสอบด้วย Developer Tools

#### A. ใช้ Flutter Performance Overlay
เพิ่มโค้ดนี้ใน `main.dart` เพื่อดู frame rate:

```dart
MaterialApp(
  showPerformanceOverlay: true, // เพิ่มบรรทัดนี้
  // ... rest of your app
)
```

หรือเปิดใน runtime:
- กด `M` key เมื่อแอปรันอยู่ (Flutter DevTools)
- หรือใช้คำสั่ง `flutter run --profile --trace-startup`

#### B. ใช้ Flutter DevTools
```bash
flutter pub global activate devtools
flutter pub global run devtools
```

จากนั้น:
1. Run แอปด้วย `flutter run`
2. กด `p` key เพื่อเปิด Performance overlay
3. ดู frame rate ที่มุมขวาบน (ควรเห็น 120 FPS บนเครื่อง 120Hz)

### 3. ทดสอบการทำงานลื่น (Smooth Scrolling)

#### A. ทดสอบ Feed Screen
1. เปิดแอป → ไปที่ Feed
2. Scroll ขึ้นลงเร็วๆ
3. ควร scroll ลื่น ไม่มี jerky หรือ lag

#### B. ทดสอบ Menu Screen (Customer)
1. เปิดแอป → สแกน QR → ดูเมนู
2. Scroll เมนูขึ้นลงเร็วๆ
3. Scroll category แนวนอน (แนวนอน)
4. ควร scroll ลื่นทุกทิศทาง

#### C. ทดสอบ Menu Screen (Restaurant)
1. เปิดแอป → ไปที่เมนู (ร้านค้า)
2. Scroll เมนูขึ้นลงเร็วๆ
3. ควร scroll ลื่น

### 4. ตรวจสอบด้วย Android Developer Options

**Android:**
1. เปิด Developer Options:
   - Settings → About Phone → กด Build Number 7 ครั้ง
2. เปิด "Show refresh rate" หรือ "Show screen refresh rate"
3. ดู refresh rate ที่มุมบนของหน้าจอ (ควรเห็น 120Hz)
4. เปิดแอปและ scroll → refresh rate ควรอยู่ที่ 120Hz ตลอด

**วิธีดู:**
- Settings → Developer Options → Show refresh rate
- หรือใช้ app เช่น "Refresh Rate Checker" จาก Play Store

### 5. ทดสอบ Performance Metrics

#### A. ใช้ Flutter Performance Profiling
```bash
# Run แอปใน profile mode
flutter run --profile

# หรือใช้ trace
flutter run --profile --trace-startup
```

#### B. ตรวจสอบ Frame Times
ใน Performance Overlay:
- **Target:** 120 FPS = ~8.33ms per frame
- **Actual:** ควรใกล้ 8.33ms (ไม่เกิน 16ms)
- **Jank:** ควรเป็น 0 หรือต่ำมาก

#### C. ใช้ Android Studio Profiler
1. เปิด Android Studio
2. Run แอป → ไปที่ View → Tool Windows → Profiler
3. เลือก device และ app
4. ดู CPU, Memory, Network, และ GPU
5. ดู Frame Rendering → ควรเห็น frame time ~8ms (120 FPS)

### 6. ทดสอบบนเครื่องจริง

#### เครื่องที่รองรับ 120Hz:
**Android:**
- Samsung Galaxy S21/S22/S23 series
- Google Pixel 6 Pro / 7 Pro / 8 Pro
- OnePlus 9 Pro / 10 Pro / 11
- Xiaomi Mi 11 / 12 / 13 series
- และอื่นๆ ที่มี 120Hz display

**iOS:**
- iPhone 13 Pro / Pro Max
- iPhone 14 Pro / Pro Max
- iPhone 15 Pro / Pro Max
- iPad Pro (2017 หรือใหม่กว่า)

### 7. Checklist การทดสอบ

- [ ] แอป scroll ลื่น ไม่มี lag
- [ ] Frame rate ใกล้ 120 FPS บนเครื่อง 120Hz
- [ ] ไม่มี frame drops (jank) ขณะ scroll
- [ ] Animations smooth (เช่น page transitions)
- [ ] Performance overlay แสดง frame time ~8ms
- [ ] Android Developer Options แสดง 120Hz ขณะ scroll
- [ ] ไม่มี memory leaks หรือ excessive CPU usage

### 8. สัญญาณว่าทำงานดี

✅ **ดี:**
- Frame rate ใกล้ 120 FPS
- Frame time ~8ms
- Scrolling smooth ไม่มี jerky
- Animations fluid
- ไม่มี lag หรือ stutter

❌ **มีปัญหา:**
- Frame rate ต่ำกว่า 60 FPS
- Frame time สูงกว่า 16ms
- Scrolling jerky หรือ lag
- Animations stutter
- มี frame drops บ่อย

### 9. Debug Tips

#### ถ้า Frame Rate ต่ำ:
1. ตรวจสอบว่าเปิด High Refresh Rate บนเครื่องแล้ว
2. ตรวจสอบ `EnableHighRefreshRate` ใน AndroidManifest.xml
3. ตรวจสอบว่าไม่มี background processes ที่ใช้ CPU สูง
4. ตรวจสอบว่าไม่มี memory leaks

#### ถ้า Scrolling ไม่ Smooth:
1. ตรวจสอบว่า ListView ใช้ `cacheExtent` และ `physics` ที่ถูกต้อง
2. ตรวจสอบว่าไม่มี heavy operations ใน `itemBuilder`
3. ตรวจสอบว่า images ถูก cache แล้ว
4. ใช้ Performance Overlay เพื่อดู bottleneck

### 10. คำสั่งสำหรับ Quick Test

```bash
# Run แอปพร้อม Performance Overlay
flutter run --profile

# หรือ run พร้อม trace
flutter run --profile --trace-startup --verbose

# ตรวจสอบ frame rate ด้วย DevTools
flutter pub global run devtools
# จากนั้นเปิดแอป → กด 'p' key → ดู Performance overlay
```

---

## 📊 Expected Results

### บนเครื่อง 120Hz:
- **Frame Rate:** ~120 FPS
- **Frame Time:** ~8.33ms
- **Scrolling:** Smooth, no jank
- **Animations:** Fluid

### บนเครื่อง 60Hz:
- **Frame Rate:** ~60 FPS
- **Frame Time:** ~16.67ms
- **Scrolling:** Smooth, no jank
- **Animations:** Smooth

---

## 🔍 Additional Tools

1. **Flutter DevTools** - Performance profiling
2. **Android Studio Profiler** - Detailed metrics
3. **Chrome DevTools** (สำหรับ Web) - Performance tab
4. **Systrace** (Android) - System-level tracing
5. **Instruments** (iOS) - Performance analysis

