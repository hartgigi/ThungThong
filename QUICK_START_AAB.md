# 🚀 คู่มือสร้างไฟล์ .aab ฉบับย่อ

## 📝 ขั้นตอนที่จำเป็น (ทำแค่ครั้งเดียว)

### 1. ตรวจสอบไฟล์ Keystore
- ✅ ไฟล์ `android/app/my-release-key.jks` มีอยู่แล้ว
- ✅ ไฟล์ `android/key.properties` มีอยู่แล้ว

### 2. อัปเดต Version ก่อนสร้างไฟล์

**สำคัญมาก**: ก่อนสร้างไฟล์ .aab ใหม่ ต้องเพิ่ม `versionCode` ในไฟล์ `android/app/build.gradle.kts`

แก้ไขบรรทัด 36-37:
```kotlin
versionCode = 11  // เพิ่มขึ้นจาก 10
versionName = "1.1.9"  // อัปเดตตามต้องการ
```

⚠️ **กฎเหล็ก**: `versionCode` ต้องเพิ่มขึ้นทุกครั้งที่อัปโหลดไปยัง Google Play Store

## 🎯 สร้างไฟล์ .aab (3 วิธี)

### วิธีที่ 1: ใช้สคริปต์ (แนะนำสำหรับ Windows)
```bash
build_aab.bat
```

### วิธีที่ 2: ใช้คำสั่ง Flutter โดยตรง
```bash
flutter clean
flutter pub get
flutter build appbundle --release
```

### วิธีที่ 3: ใช้ Gradle (ถ้าต้องการควบคุมมากขึ้น)
```bash
cd android
gradlew.bat bundleRelease
cd ..
```

## 📦 ตำแหน่งไฟล์ .aab

หลังจากสร้างสำเร็จ ไฟล์จะอยู่ที่:
```
build/app/outputs/bundle/release/app-release.aab
```

## ✅ Checklist ก่อนสร้าง

- [ ] เพิ่ม `versionCode` ใน `android/app/build.gradle.kts`
- [ ] อัปเดต `versionName` (ถ้าต้องการ)
- [ ] ทดสอบแอปด้วย APK ก่อน (`flutter build apk --release`)
- [ ] ตรวจสอบว่าทุกฟีเจอร์ทำงานถูกต้อง

## 🔐 ความปลอดภัย

⚠️ **สำคัญมาก**:
- ไฟล์ keystore (`my-release-key.jks`) และ `key.properties` ถูก ignore จาก Git แล้ว
- **อย่า commit** ไฟล์เหล่านี้ลง Git
- เก็บไฟล์ keystore ให้ปลอดภัย - ถ้าสูญหายจะไม่สามารถอัปเดตแอปได้
- สำรองไฟล์ keystore ไว้หลายที่

## 📱 อัปโหลดไปยัง Google Play Store

1. เข้าสู่ [Google Play Console](https://play.google.com/console)
2. เลือกแอปของคุณ
3. ไปที่ **Release** → **Production** (หรือ Testing Track)
4. คลิก **Create new release**
5. อัปโหลดไฟล์ `app-release.aab`
6. กรอก Release notes
7. รีวิวและเผยแพร่

## ❓ ปัญหาที่พบบ่อย

### Error: Keystore file not found
- ตรวจสอบว่าไฟล์ `android/app/my-release-key.jks` มีอยู่จริง
- ตรวจสอบ path ใน `android/key.properties`

### Error: Wrong password
- ตรวจสอบ `storePassword` และ `keyPassword` ใน `android/key.properties`

### Error: Version code already used
- เพิ่ม `versionCode` ใน `android/app/build.gradle.kts`

### Build ล้มเหลว
ลองทำตามขั้นตอนนี้:
```bash
flutter clean
cd android
gradlew.bat clean
cd ..
flutter pub get
flutter build appbundle --release
```

## 💡 Tips

- **สร้าง APK ทดสอบก่อน**: `flutter build apk --release`
- **ตรวจสอบขนาดไฟล์**: .aab จะเล็กกว่า APK มาก
- **ใช้ CI/CD**: ตั้งค่า automated build สำหรับอนาคต

---

📚 สำหรับรายละเอียดเพิ่มเติม ดูที่ `BUILD_AAB_GUIDE.md`

