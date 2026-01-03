# แอพสั่งอาหาร (Restaurant Ordering App)

แอพพลิเคชันสำหรับร้านอาหารที่ให้ลูกค้าสามารถสแกน QR Code เพื่อดูเมนูและสั่งอาหารได้

## ฟีเจอร์หลัก

### ฝั่งร้านค้า (Restaurant Owner)
- ✅ สร้าง QR Code สำหรับแต่ละโต๊ะ
- ✅ จัดการเมนูอาหาร
- ✅ ดู Feed และโพสต์

### ฝั่งลูกค้า (Customer)
- ✅ สแกน QR Code เพื่อดูเมนู
- ✅ ดูเมนูอาหารของร้าน
- ✅ ดู Feed และโพสต์

### ระบบ Feed
- ✅ โพสต์ข้อความและรูปภาพ
- ✅ ไลค์, คอมเมนท์, แชร์

## การติดตั้งและตั้งค่า

### 1. ติดตั้ง Dependencies

```bash
flutter pub get
```

### 2. ตั้งค่า Firebase

**สำคัญ**: ต้องตั้งค่า Firebase ก่อนรันแอพ

ดูคำแนะนำการตั้งค่า Firebase ที่ [FIREBASE_SETUP.md](FIREBASE_SETUP.md)

**สรุปขั้นตอน:**
1. สร้างโปรเจกต์ Firebase ที่ [Firebase Console](https://console.firebase.google.com/)
2. เพิ่มแอพ Android และ iOS
3. ดาวน์โหลดไฟล์ `google-services.json` (Android) และ `GoogleService-Info.plist` (iOS)
4. วางไฟล์ใน:
   - `android/app/google-services.json`
   - `ios/Runner/GoogleService-Info.plist`
5. ตั้งค่า Authentication (Email/Password และ Google)
6. ตั้งค่า Firestore Database
7. ตั้งค่า Firebase Storage
8. อัปเดตไฟล์ `lib/firebase_options.dart` ด้วยข้อมูลจาก Firebase Console

**วิธีง่ายๆ: ใช้ FlutterFire CLI**
```bash
dart pub global activate flutterfire_cli
flutterfire configure
```

### 3. รันแอพ

```bash
flutter run
```

## โครงสร้างโปรเจกต์

```
lib/
├── models/              # Data models
│   ├── user_model.dart
│   ├── restaurant_model.dart
│   ├── table_model.dart
│   ├── menu_model.dart
│   └── post_model.dart
├── services/            # Business logic
│   ├── auth_service.dart
│   └── database_service.dart
├── providers/           # State management
│   └── auth_provider.dart
├── screens/             # UI Screens
│   ├── auth/           # Authentication screens
│   ├── restaurant/     # Restaurant owner screens
│   ├── customer/       # Customer screens
│   └── feed/           # Feed screens
└── main.dart           # App entry point
```

## Dependencies หลัก

- `firebase_core` - Firebase core
- `firebase_auth` - Authentication
- `cloud_firestore` - Database
- `firebase_storage` - File storage
- `google_sign_in` - Google Sign In
- `mobile_scanner` - QR Code scanner
- `qr_flutter` - QR Code generator
- `provider` - State management
- `image_picker` - Image picker

## การใช้งาน

### สำหรับร้านค้า
1. สมัครสมาชิกและเลือกบทบาท "ร้านค้า"
2. ตั้งค่าร้าน (ยังไม่พร้อมใช้งาน - ต้องสร้างเอง)
3. สร้างโต๊ะและ QR Code
4. เพิ่มเมนูอาหาร
5. แชร์ QR Code ให้ลูกค้า

### สำหรับลูกค้า
1. สมัครสมาชิกและเลือกบทบาท "ลูกค้า"
2. สแกน QR Code ที่โต๊ะ
3. ดูเมนูอาหาร
4. ใช้งาน Feed

## หมายเหตุ

- แอพนี้ยังอยู่ในขั้นตอนการพัฒนา
- ต้องตั้งค่า Firebase ก่อนใช้งาน
- Security Rules สำหรับ Firestore และ Storage ยังอยู่ในโหมด test

## License

MIT License
