# Firebase Integration Guide

## 📦 Packages ที่เพิ่มแล้ว

ไฟล์ `pubspec.yaml` ได้เพิ่ม packages ต่อไปนี้แล้ว:
- `firebase_crashlytics: ^4.1.3` - สำหรับ error tracking
- `firebase_performance: ^0.9.3+7` - สำหรับ performance monitoring
- `firebase_analytics: ^11.3.3` - สำหรับ analytics

## 🚀 ขั้นตอนการ Enable Firebase Services

### 1. Install Packages
```bash
flutter pub get
```

### 2. Enable Firebase Crashlytics

แก้ไขไฟล์ `lib/services/logger_service.dart`:

1. เพิ่ม import ที่ด้านบน:
```dart
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
```

2. แก้ไข method `initialize()`:
```dart
Future<void> initialize() async {
  try {
    await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(true);
    _crashlyticsEnabled = true;
    debugPrint('✅ Firebase Crashlytics enabled');
  } catch (e) {
    debugPrint('⚠️ Crashlytics not available: $e');
  }
  
  // Performance Monitoring
  try {
    _performanceEnabled = true;
    debugPrint('✅ Firebase Performance Monitoring enabled');
  } catch (e) {
    debugPrint('⚠️ Performance Monitoring not available: $e');
  }
}
```

3. Uncomment code ใน `error()` method:
```dart
if (_crashlyticsEnabled && error != null) {
  try {
    FirebaseCrashlytics.instance.recordError(
      error,
      stackTrace ?? StackTrace.current,
      reason: message,
      information: data?.entries
          .map((e) => '${e.key}: ${e.value}')
          .toList(),
      fatal: false,
    );
  } catch (e) {
    debugPrint('Failed to log to Crashlytics: $e');
  }
}
```

### 3. Enable Firebase Performance Monitoring

แก้ไขไฟล์ `lib/services/logger_service.dart`:

1. เพิ่ม import:
```dart
import 'package:firebase_performance/firebase_performance.dart';
```

2. Uncomment code ใน `_logPerformanceAsync()`:
```dart
Future<void> _logPerformanceAsync(...) async {
  if (!_performanceEnabled) return;
  
  try {
    final performance = FirebasePerformance.instance;
    final trace = performance.newTrace(operation);
    await trace.start();
    await trace.setMetric('duration_ms', duration.inMilliseconds);
    
    if (metadata != null) {
      for (final entry in metadata.entries) {
        trace.putAttribute(entry.key, entry.value.toString());
      }
    }
    
    await trace.stop();
  } catch (e) {
    debugPrint('Failed to log performance: $e');
  }
}
```

3. Uncomment code ใน `tracePerformance()` method

### 4. Update main.dart for Crashlytics

แก้ไขไฟล์ `lib/main.dart`:

1. เพิ่ม import:
```dart
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
```

2. แก้ไข error handlers:
```dart
FlutterError.onError = (FlutterErrorDetails details) {
  FirebaseCrashlytics.instance.recordFlutterFatalError(details);
  // ... rest of code
};

PlatformDispatcher.instance.onError = (error, stack) {
  FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
  // ... rest of code
};
```

## ✅ ตรวจสอบว่า Integration ทำงาน

หลังจาก enable แล้ว:
1. Run app และดู console logs
2. ควรเห็น: `✅ Firebase Crashlytics enabled`
3. ควรเห็น: `✅ Firebase Performance Monitoring enabled`
4. ตรวจสอบ Firebase Console → Crashlytics และ Performance

## 📝 หมายเหตุ

- Logger service ถูกออกแบบให้ทำงานได้แม้ Firebase packages ยังไม่ได้ install (graceful degradation)
- เมื่อ packages พร้อมแล้ว แค่ uncomment code ที่มี TODO comments
- Error tracking และ performance monitoring จะทำงานอัตโนมัติ
