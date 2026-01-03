import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Utility class สำหรับ responsive design
class Responsive {
  /// ตรวจสอบว่าเป็น web หรือไม่
  static bool get isWeb => kIsWeb;
  
  /// ตรวจสอบว่าเป็น mobile หรือไม่
  static bool get isMobile => !kIsWeb;
  
  /// ตรวจสอบว่าเป็น tablet หรือไม่ (ใช้ screen width)
  static bool isTablet(BuildContext context) {
    return MediaQuery.of(context).size.width >= 600 && 
           MediaQuery.of(context).size.width < 1200;
  }
  
  /// ตรวจสอบว่าเป็น desktop หรือไม่
  static bool isDesktop(BuildContext context) {
    return MediaQuery.of(context).size.width >= 1200;
  }
  
  /// รับขนาด icon ที่เหมาะสมกับ platform
  static double iconSize(BuildContext context, {double? webSize, double? mobileSize}) {
    if (kIsWeb) {
      return webSize ?? 24.0;
    }
    return mobileSize ?? 24.0;
  }
  
  /// รับขนาด font ที่เหมาะสมกับ platform
  static double fontSize(BuildContext context, {double? webSize, double? mobileSize}) {
    if (kIsWeb) {
      return webSize ?? 16.0;
    }
    return mobileSize ?? 16.0;
  }
  
  /// รับ padding ที่เหมาะสมกับ platform
  static EdgeInsets padding(BuildContext context, {
    EdgeInsets? webPadding,
    EdgeInsets? mobilePadding,
  }) {
    if (kIsWeb) {
      return webPadding ?? const EdgeInsets.all(16.0);
    }
    return mobilePadding ?? const EdgeInsets.all(16.0);
  }
  
  /// รับ spacing ที่เหมาะสมกับ platform
  static double spacing(BuildContext context, {double? webSpacing, double? mobileSpacing}) {
    if (kIsWeb) {
      return webSpacing ?? 16.0;
    }
    return mobileSpacing ?? 16.0;
  }
  
  /// รับ screen width
  static double screenWidth(BuildContext context) {
    return MediaQuery.of(context).size.width;
  }
  
  /// รับ screen height
  static double screenHeight(BuildContext context) {
    return MediaQuery.of(context).size.height;
  }
  
  /// ตรวจสอบว่า screen แคบหรือไม่ (สำหรับ mobile)
  static bool isNarrowScreen(BuildContext context) {
    return MediaQuery.of(context).size.width < 600;
  }
}

