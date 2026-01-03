# 📱 สร้างไฟล์ .aab สำหรับ Google Play Store

## ⚡ สร้างไฟล์ .aab อย่างรวดเร็ว

### วิธีที่ง่ายที่สุด (Windows):
```bash
build_aab.bat
```

### หรือใช้คำสั่ง Flutter โดยตรง:
```bash
flutter build appbundle --release
```

ไฟล์จะอยู่ที่: `build/app/outputs/bundle/release/app-release.aab`

---

## ⚠️ สิ่งที่ต้องทำก่อนสร้างไฟล์

### 1. เพิ่ม Version Code (สำคัญมาก!)

แก้ไขใน `android/app/build.gradle.kts`:

```kotlin
defaultConfig {
    // ...
    versionCode = 11  // ← เพิ่มขึ้นจาก 10
    versionName = "1.1.9"  // ← อัปเดตตามต้องการ
}
```

**กฎ**: `versionCode` ต้องเพิ่มขึ้นทุกครั้งที่อัปโหลดไปยัง Google Play Store

### 2. ตรวจสอบ Keystore

- ✅ ไฟล์ keystore: `android/app/my-release-key.jks`
- ✅ ไฟล์ config: `android/key.properties`
- ✅ Path ถูกต้อง: `storeFile=my-release-key.jks`

---

## 📋 Checklist

- [ ] เพิ่ม `versionCode` ใน `android/app/build.gradle.kts`
- [ ] ทดสอบแอปด้วย APK ก่อน (`flutter build apk --release`)
- [ ] รัน `flutter clean` (สคริปต์จะทำให้อัตโนมัติ)
- [ ] สร้างไฟล์ .aab
- [ ] ตรวจสอบขนาดไฟล์

---

## 🔐 ข้อมูล Keystore

**Application ID**: `com.hartstudio.thungthong`  
**Version Code**: 10 (ต้องเพิ่มก่อนสร้างใหม่)  
**Version Name**: 1.1.8

⚠️ **สำคัญ**: เก็บไฟล์ keystore ให้ปลอดภัย - ถ้าสูญหายจะไม่สามารถอัปโหลดอัปเดตได้!

---

## 📚 เอกสารเพิ่มเติม

- `QUICK_START_AAB.md` - คู่มือฉบับย่อ
- `BUILD_AAB_GUIDE.md` - คู่มือฉบับเต็ม

---

## 🚀 อัปโหลดไปยัง Google Play

1. เข้า [Google Play Console](https://play.google.com/console)
2. เลือกแอป → **Release** → **Production**
3. คลิก **Create new release**
4. อัปโหลดไฟล์ `app-release.aab`
5. กรอก Release notes
6. เผยแพร่

