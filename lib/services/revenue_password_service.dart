import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class RevenuePasswordService {
  static const String _passwordKey = 'revenue_password';
  static const String _isPasswordEnabledKey = 'revenue_password_enabled';
  static const String _isUnlockedKey = 'revenue_unlocked';

  /// ตรวจสอบว่ามีการตั้งค่า password หรือยัง
  Future<bool> hasPassword() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final password = prefs.getString(_passwordKey);
      final hasPwd = password != null && password.isNotEmpty;

      assert(() {
        debugPrint('🔐 hasPassword: $hasPwd');
        if (hasPwd) {
          // hasPwd เป็น true แสดงว่า password != null && password.isNotEmpty
          // ดังนั้น password จะไม่เป็น null แน่นอน
          debugPrint('  Password length: ${password.length}');
        }
        return true;
      }());

      return hasPwd;
    } catch (e) {
      debugPrint('❌ Error checking hasPassword: $e');
      return false;
    }
  }

  /// ตรวจสอบว่าเปิดใช้งาน password protection หรือไม่
  Future<bool> isPasswordEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_isPasswordEnabledKey) ?? false;
  }

  /// ตั้งค่า password/PIN
  Future<void> setPassword(String password) async {
    try {
      // Trim whitespace ก่อนบันทึก
      final trimmedPassword = password.trim();

      // รอสักครู่เพื่อให้แน่ใจว่า SharedPreferences พร้อม (สำคัญสำหรับ web mobile)
      await Future.delayed(const Duration(milliseconds: 50));

      final prefs = await SharedPreferences.getInstance();

      // บันทึก password
      final saved = await prefs.setString(_passwordKey, trimmedPassword);
      if (!saved) {
        debugPrint('❌ Failed to save password to SharedPreferences');
        throw Exception('ไม่สามารถบันทึกรหัสผ่านได้');
      }

      // บันทึก flag
      await prefs.setBool(_isPasswordEnabledKey, true);

      // รอให้แน่ใจว่า save เสร็จ (สำคัญสำหรับ web mobile - ต้องรอนานขึ้น)
      await Future.delayed(const Duration(milliseconds: 200));

      // สร้าง instance ใหม่เพื่อตรวจสอบ
      final prefs2 = await SharedPreferences.getInstance();
      final verifySaved = prefs2.getString(_passwordKey);

      if (verifySaved != trimmedPassword) {
        debugPrint('❌ Password verification after save failed');
        debugPrint('  Expected: "$trimmedPassword"');
        debugPrint('  Got: "$verifySaved"');

        // ลองอีกครั้งหลังจากรออีกสักครู่
        await Future.delayed(const Duration(milliseconds: 200));
        final prefs3 = await SharedPreferences.getInstance();
        final verifySaved2 = prefs3.getString(_passwordKey);

        if (verifySaved2 != trimmedPassword) {
          debugPrint('❌ Password verification failed after retry');
          debugPrint('  Expected: "$trimmedPassword"');
          debugPrint('  Got: "$verifySaved2"');
          throw Exception('การบันทึกรหัสผ่านไม่สำเร็จ');
        } else {
          debugPrint('✅ Password saved successfully after retry');
        }
      }

      // Debug logging (เฉพาะใน debug mode)
      assert(() {
        debugPrint(
          '🔐 Password set: "$trimmedPassword" (length: ${trimmedPassword.length})',
        );
        return true;
      }());
    } catch (e) {
      debugPrint('❌ Error setting password: $e');
      rethrow;
    }
  }

  /// ตรวจสอบ password/PIN
  Future<bool> verifyPassword(String password) async {
    try {
      // รอสักครู่เพื่อให้แน่ใจว่า SharedPreferences พร้อม (สำคัญสำหรับ web mobile)
      await Future.delayed(const Duration(milliseconds: 50));

      // สร้าง instance ใหม่เพื่อให้แน่ใจว่าได้ข้อมูลล่าสุด
      final prefs = await SharedPreferences.getInstance();

      // รออีกสักครู่เพื่อให้แน่ใจว่า instance พร้อม
      await Future.delayed(const Duration(milliseconds: 50));

      final savedPassword = prefs.getString(_passwordKey);

      if (savedPassword == null || savedPassword.isEmpty) {
        debugPrint('❌ No saved password found');
        // ลอง reload อีกครั้ง
        await Future.delayed(const Duration(milliseconds: 100));
        final prefs2 = await SharedPreferences.getInstance();
        final savedPassword2 = prefs2.getString(_passwordKey);
        if (savedPassword2 == null || savedPassword2.isEmpty) {
          debugPrint('❌ Still no saved password after retry');
          return false;
        }
        // ใช้ password ที่ได้จากการ retry
        final trimmedPassword = password.trim();
        final trimmedSavedPassword = savedPassword2.trim();
        final isMatch = trimmedSavedPassword == trimmedPassword;
        debugPrint('🔐 Password verification (retry): $isMatch');
        return isMatch;
      }

      // Trim whitespace และเปรียบเทียบ
      final trimmedPassword = password.trim();
      final trimmedSavedPassword = savedPassword.trim();

      // Debug logging (เฉพาะใน debug mode)
      assert(() {
        debugPrint('🔐 Password verification:');
        debugPrint(
          '  Input: "$trimmedPassword" (length: ${trimmedPassword.length})',
        );
        debugPrint(
          '  Saved: "$trimmedSavedPassword" (length: ${trimmedSavedPassword.length})',
        );
        debugPrint('  Match: ${trimmedSavedPassword == trimmedPassword}');

        // แสดง character codes เพื่อ debug
        if (trimmedSavedPassword != trimmedPassword) {
          debugPrint('  Input codes: ${trimmedPassword.codeUnits}');
          debugPrint('  Saved codes: ${trimmedSavedPassword.codeUnits}');
        }
        return true;
      }());

      final isMatch = trimmedSavedPassword == trimmedPassword;

      if (!isMatch) {
        debugPrint('❌ Password mismatch');
        debugPrint('  Input: "$trimmedPassword"');
        debugPrint('  Saved: "$trimmedSavedPassword"');

        // ลองเปรียบเทียบแบบไม่ trim (กรณีมี whitespace)
        if (savedPassword == password) {
          debugPrint('✅ Match without trim - whitespace issue detected');
          return true;
        }
      }

      return isMatch;
    } catch (e) {
      debugPrint('❌ Error verifying password: $e');
      return false;
    }
  }

  /// ลบ password/PIN
  Future<void> removePassword() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_passwordKey);
    await prefs.setBool(_isPasswordEnabledKey, false);
    await prefs.setBool(_isUnlockedKey, false);
  }

  /// ตั้งค่า unlocked state (สำหรับ session)
  Future<void> setUnlocked(bool unlocked) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_isUnlockedKey, unlocked);
  }

  /// ตรวจสอบว่า unlocked หรือยัง (สำหรับ session)
  Future<bool> isUnlocked() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_isUnlockedKey) ?? false;
  }

  /// ล็อกออก (clear unlocked state)
  Future<void> lock() async {
    await setUnlocked(false);
  }
}
