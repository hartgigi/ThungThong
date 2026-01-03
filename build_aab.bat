@echo off
REM ============================================
REM สคริปต์สร้างไฟล์ .aab สำหรับ Google Play Store
REM ============================================

echo.
echo ============================================
echo สร้างไฟล์ .aab สำหรับ Google Play Store
echo ============================================
echo.

REM ตรวจสอบว่า Flutter ติดตั้งอยู่หรือไม่
where flutter >nul 2>nul
if %ERRORLEVEL% NEQ 0 (
    echo [ERROR] Flutter ไม่พบใน PATH กรุณาติดตั้ง Flutter ก่อน
    pause
    exit /b 1
)

echo [1/5] กำลังตรวจสอบ Flutter...
flutter --version
echo.

REM Clean build
echo [2/5] กำลังทำความสะอาด build cache...
call flutter clean
echo.

REM Get dependencies
echo [3/5] กำลังดาวน์โหลด dependencies...
call flutter pub get
echo.

REM ตรวจสอบ version ใน build.gradle.kts
echo [4/5] กำลังตรวจสอบ version...
echo     - ตรวจสอบ android/app/build.gradle.kts
echo     - ตรวจสอบว่า versionCode และ versionName ถูกต้อง
echo     - ตรวจสอบว่า key.properties ถูกต้อง
echo.
echo     ⚠️  อย่าลืมเพิ่ม versionCode ก่อนสร้างไฟล์!
echo     ⚠️  versionCode ต้องเพิ่มขึ้นทุกครั้งที่อัปโหลด
echo.

REM Build AAB
echo [5/5] กำลังสร้างไฟล์ .aab...
echo     นี่อาจใช้เวลาสักครู่ กรุณารอ...
echo.

call flutter build appbundle --release

if %ERRORLEVEL% EQU 0 (
    echo.
    echo ============================================
    echo ✅ สร้างไฟล์ .aab สำเร็จ!
    echo ============================================
    echo.
    echo 📦 ไฟล์อยู่ที่:
    echo    build\app\outputs\bundle\release\app-release.aab
    echo.
    
    REM ตรวจสอบขนาดไฟล์
    if exist "build\app\outputs\bundle\release\app-release.aab" (
        for %%A in ("build\app\outputs\bundle\release\app-release.aab") do (
            set size=%%~zA
            set /a sizeMB=!size!/1024/1024
            echo 📏 ขนาดไฟล์: !sizeMB! MB (หรือ %%~zA bytes)
        )
        echo.
        echo 🚀 พร้อมอัปโหลดไปยัง Google Play Store!
        echo.
    )
) else (
    echo.
    echo ============================================
    echo ❌ สร้างไฟล์ .aab ล้มเหลว
    echo ============================================
    echo.
    echo กรุณาตรวจสอบ:
    echo   1. ไฟล์ key.properties ถูกต้องหรือไม่
    echo   2. ไฟล์ keystore มีอยู่จริงหรือไม่
    echo   3. Version code เพิ่มขึ้นแล้วหรือยัง
    echo   4. Dependencies ครบถ้วนหรือไม่
    echo.
)

pause

