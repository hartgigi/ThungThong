#!/bin/bash

# ============================================
# สคริปต์สร้างไฟล์ .aab สำหรับ Google Play Store
# ============================================

echo ""
echo "============================================"
echo "สร้างไฟล์ .aab สำหรับ Google Play Store"
echo "============================================"
echo ""

# ตรวจสอบว่า Flutter ติดตั้งอยู่หรือไม่
if ! command -v flutter &> /dev/null; then
    echo "[ERROR] Flutter ไม่พบใน PATH กรุณาติดตั้ง Flutter ก่อน"
    exit 1
fi

echo "[1/5] กำลังตรวจสอบ Flutter..."
flutter --version
echo ""

# Clean build
echo "[2/5] กำลังทำความสะอาด build cache..."
flutter clean
echo ""

# Get dependencies
echo "[3/5] กำลังดาวน์โหลด dependencies..."
flutter pub get
echo ""

# ตรวจสอบ version
echo "[4/5] กำลังตรวจสอบ version..."
echo "    - ตรวจสอบ android/app/build.gradle.kts"
echo "    - ตรวจสอบว่า versionCode และ versionName ถูกต้อง"
echo "    - ตรวจสอบว่า key.properties ถูกต้อง"
echo ""
echo "    ⚠️  อย่าลืมเพิ่ม versionCode ก่อนสร้างไฟล์!"
echo "    ⚠️  versionCode ต้องเพิ่มขึ้นทุกครั้งที่อัปโหลด"
echo ""

# Build AAB
echo "[5/5] กำลังสร้างไฟล์ .aab..."
echo "    นี่อาจใช้เวลาสักครู่ กรุณารอ..."
echo ""

flutter build appbundle --release

if [ $? -eq 0 ]; then
    echo ""
    echo "============================================"
    echo "✅ สร้างไฟล์ .aab สำเร็จ!"
    echo "============================================"
    echo ""
    echo "📦 ไฟล์อยู่ที่:"
    echo "   build/app/outputs/bundle/release/app-release.aab"
    echo ""
    
    # ตรวจสอบขนาดไฟล์
    if [ -f "build/app/outputs/bundle/release/app-release.aab" ]; then
        file_size=$(du -h "build/app/outputs/bundle/release/app-release.aab" | cut -f1)
        echo "📏 ขนาดไฟล์: $file_size"
        echo ""
        echo "🚀 พร้อมอัปโหลดไปยัง Google Play Store!"
        echo ""
    fi
else
    echo ""
    echo "============================================"
    echo "❌ สร้างไฟล์ .aab ล้มเหลว"
    echo "============================================"
    echo ""
    echo "กรุณาตรวจสอบ:"
    echo "  1. ไฟล์ key.properties ถูกต้องหรือไม่"
    echo "  2. ไฟล์ keystore มีอยู่จริงหรือไม่"
    echo "  3. Version code เพิ่มขึ้นแล้วหรือยัง"
    echo "  4. Dependencies ครบถ้วนหรือไม่"
    echo ""
    exit 1
fi

