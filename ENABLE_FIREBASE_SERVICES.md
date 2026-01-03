# Enable Firebase Services - Quick Guide

## 📦 Packages ที่เพิ่มแล้วใน pubspec.yaml

- ✅ `firebase_crashlytics: ^4.1.3`
- ✅ `firebase_performance: ^0.9.3+7`
- ✅ `firebase_analytics: ^11.3.3`

## 🚀 ขั้นตอนการ Enable (2 ขั้นตอน)

### Step 1: Install Packages
```bash
flutter pub get
```

### Step 2: Uncomment Code ใน logger_service.dart

**ไฟล์: `lib/services/logger_service.dart`**

1. **เพิ่ม imports ที่ด้านบน (บรรทัด 1-3):**
```dart
import 'package:flutter/foundation.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_performance/firebase_performance.dart';
```

2. **แก้ไข `initialize()` method (บรรทัด ~27):**
   - เปลี่ยน `_loadCrashlytics()` เป็น `FirebaseCrashlytics.instance`
   - เปลี่ยน `_loadPerformance()` เป็น `FirebasePerformance.instance`

3. **แก้ไข `error()` method (บรรทัด ~110):**
   - Uncomment code ที่มี TODO comment

4. **แก้ไข `_logPerformanceAsync()` method (บรรทัด ~195):**
   - Uncomment code ที่มี TODO comment

5. **แก้ไข `tracePerformance()` method (บรรทัด ~225):**
   - Uncomment code ที่มี TODO comment

### Step 3: Update main.dart (Optional - สำหรับ direct Crashlytics integration)

**ไฟล์: `lib/main.dart`**

เพิ่ม import:
```dart
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
```

และเพิ่ม code ใน error handlers:
```dart
FlutterError.onError = (FlutterErrorDetails details) {
  FirebaseCrashlytics.instance.recordFlutterFatalError(details);
  // ... existing code ...
};

PlatformDispatcher.instance.onError = (error, stack) {
  FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
  // ... existing code ...
};
```

## ✅ ตรวจสอบ

หลังจาก enable แล้ว:
1. Run app
2. ดู console logs - ควรเห็น:
   - `✅ Firebase Crashlytics enabled`
   - `✅ Firebase Performance Monitoring enabled`
3. ตรวจสอบ Firebase Console → Crashlytics และ Performance

## 📝 หมายเหตุ

- Logger service ทำงานได้แม้ Firebase packages ยังไม่ได้ install (graceful degradation)
- เมื่อ packages พร้อมแล้ว แค่ uncomment code ที่มี TODO comments
- Error tracking และ performance monitoring จะทำงานอัตโนมัติ
- **สำคัญ:** ต้องรัน `flutter pub get` ก่อน uncomment code
