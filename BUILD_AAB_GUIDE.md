# คู่มือสร้างไฟล์ .aab สำหรับ Google Play Store

## 📋 ข้อมูลโปรเจกต์ปัจจุบัน
- **Application ID**: `com.hartstudio.thungthong`
- **Version Code**: 10
- **Version Name**: 1.1.8
- **Package Name**: `com.hartstudio.thungthong`

## ✅ ขั้นตอนการสร้างไฟล์ .aab

### 1. ตรวจสอบการตั้งค่า (ต้องทำก่อนสร้างไฟล์)

#### 1.1 ตรวจสอบไฟล์ key.properties
ไฟล์อยู่ที่: `android/key.properties`

ต้องมีข้อมูลดังนี้:
```
storePassword=<รหัสผ่านของ keystore>
keyPassword=<รหัสผ่านของ key>
keyAlias=<ชื่อ key alias>
storeFile=<path ไปยังไฟล์ .jks หรือ .keystore>
```

#### 1.2 ตรวจสอบไฟล์ keystore
- ไฟล์ keystore (`.jks` หรือ `.keystore`) ต้องมีอยู่จริง
- Path ใน `key.properties` ต้องถูกต้อง
- เก็บไฟล์ keystore ไว้ให้ปลอดภัย (ไม่ควร commit ลง Git)

#### 1.3 ตรวจสอบ Version
ใน `android/app/build.gradle.kts`:
- `versionCode`: ต้องเพิ่มขึ้นทุกครั้งที่อัปโหลด (ตอนนี้: 10)
- `versionName`: เวอร์ชันที่แสดงต่อผู้ใช้ (ตอนนี้: 1.1.8)

### 2. การเพิ่ม Version Code และ Version Name

ก่อนสร้างไฟล์ใหม่ ต้องเพิ่ม version:

**แก้ไขใน `android/app/build.gradle.kts`:**
```kotlin
defaultConfig {
    applicationId = "com.hartstudio.thungthong"
    minSdk = flutter.minSdkVersion
    targetSdk = flutter.targetSdkVersion
    versionCode = 11  // เพิ่มขึ้นจาก 10
    versionName = "1.1.9"  // อัปเดตตามต้องการ
}
```

### 3. สร้างไฟล์ .aab

#### วิธีที่ 1: ใช้คำสั่ง Flutter (แนะนำ)
```bash
flutter build appbundle --release
```

หรือถ้าต้องการระบุ build number และ version name:
```bash
flutter build appbundle --release --build-number=11 --build-name=1.1.9
```

#### วิธีที่ 2: ใช้ Gradle โดยตรง
```bash
cd android
./gradlew bundleRelease
```

บน Windows:
```bash
cd android
gradlew.bat bundleRelease
```

### 4. ตำแหน่งไฟล์ .aab ที่สร้าง

ไฟล์จะอยู่ที่:
```
build/app/outputs/bundle/release/app-release.aab
```

### 5. ตรวจสอบไฟล์ .aab

#### ตรวจสอบขนาดไฟล์
- ไฟล์ .aab ควรมีขนาดเล็กกว่า APK หลายเท่า
- ตรวจสอบว่าไฟล์มีอยู่จริง

#### ตรวจสอบ Signature
```bash
# ตรวจสอบว่าไฟล์ถูก sign ถูกต้อง
jarsigner -verify -verbose -certs build/app/outputs/bundle/release/app-release.aab
```

### 6. อัปโหลดไปยัง Google Play Store

1. เข้าสู่ [Google Play Console](https://play.google.com/console)
2. เลือกแอปของคุณ
3. ไปที่ **Release** → **Production** (หรือ Testing/Track อื่น)
4. คลิก **Create new release**
5. อัปโหลดไฟล์ `app-release.aab`
6. กรอกข้อมูล Release notes
7. รีวิวและเผยแพร่

## 🚨 สิ่งที่ต้องระวัง

### ⚠️ Version Code
- **สำคัญมาก**: `versionCode` ต้องเพิ่มขึ้นทุกครั้งที่อัปโหลด
- Google Play จะปฏิเสธถ้า `versionCode` ซ้ำหรือต่ำกว่าเวอร์ชันก่อนหน้า
- `versionCode` ต้องเป็นจำนวนเต็มและเพิ่มขึ้นเรื่อยๆ (1, 2, 3, ...)

### 🔐 Keystore Security
- **เก็บไฟล์ keystore ให้ปลอดภัยมาก**
- ถ้าสูญหาย keystore จะไม่สามารถอัปเดตแอปใน Google Play ได้
- สำรองไฟล์ keystore ไว้หลายที่
- **อย่า commit ไฟล์ keystore และ key.properties ลง Git**

### 📱 Testing
- ทดสอบด้วยไฟล์ APK ก่อนสร้าง .aab (ใช้ `flutter build apk --release`)
- ตรวจสอบว่าทุกฟีเจอร์ทำงานถูกต้อง
- ทดสอบบนอุปกรณ์จริงหลายรุ่น

## 🔧 คำสั่งเพิ่มเติม

### สร้าง APK สำหรับทดสอบ
```bash
flutter build apk --release
```
ไฟล์จะอยู่ที่: `build/app/outputs/flutter-apk/app-release.apk`

### ตรวจสอบ Flutter Version
```bash
flutter --version
```

### Clean Build
ถ้ามีปัญหากับ build:
```bash
flutter clean
flutter pub get
flutter build appbundle --release
```

### ดู Log ระหว่าง Build
```bash
flutter build appbundle --release --verbose
```

## 📝 Checklist ก่อนอัปโหลด

- [ ] ตรวจสอบว่า `key.properties` ถูกต้อง
- [ ] ตรวจสอบว่าไฟล์ keystore มีอยู่จริง
- [ ] เพิ่ม `versionCode` ใน `build.gradle.kts`
- [ ] อัปเดต `versionName` ถ้าต้องการ
- [ ] ทดสอบแอปด้วย APK ก่อน
- [ ] รัน `flutter clean` ก่อนสร้าง .aab
- [ ] สร้างไฟล์ .aab สำเร็จ
- [ ] ตรวจสอบขนาดไฟล์ .aab
- [ ] พร้อมอัปโหลดไปยัง Google Play

## 💡 Tips

1. **ใช้ CI/CD**: ตั้งค่า automated build เพื่อสร้าง .aab อัตโนมัติ
2. **Version Management**: ใช้ script เพื่อเพิ่ม versionCode อัตโนมัติ
3. **Multiple Flavors**: ถ้ามีหลายรุ่นของแอป ให้ใช้ flavors
4. **ProGuard**: เปิดใช้งาน ProGuard/R8 เพื่อลดขนาดไฟล์ (ปัจจุบันปิดอยู่)

## 📞 การแก้ปัญหา

### ปัญหา: "Keystore file not found"
- ตรวจสอบ path ใน `key.properties`
- ตรวจสอบว่าไฟล์ keystore มีอยู่จริง

### ปัญหา: "Wrong password"
- ตรวจสอบ `storePassword` และ `keyPassword` ใน `key.properties`

### ปัญหา: "Version code already used"
- เพิ่ม `versionCode` ใน `build.gradle.kts`

### ปัญหา: Build ล้มเหลว
```bash
flutter clean
cd android
./gradlew clean
cd ..
flutter pub get
flutter build appbundle --release
```

