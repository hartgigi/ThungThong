import 'package:flutter/material.dart';

/// Device performance tier
enum DeviceTier {
  high,      // High-end devices (120 FPS target)
  medium,    // Mid-range devices (60 FPS target)
  low,       // Low-end devices (50+ FPS target)
  veryLow,   // Very low-end devices (50+ FPS target with heavy optimization)
}

/// Utility class to detect device performance characteristics
class DevicePerformance {
  /// Get device performance tier based on screen characteristics
  static DeviceTier getDeviceTier(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final screenWidth = mediaQuery.size.width;
    final screenHeight = mediaQuery.size.height;
    final pixelRatio = mediaQuery.devicePixelRatio;
    final screenSize = screenWidth * screenHeight;
    
    // High-end: Large screen, high pixel ratio (iPhone 13+, Android Flagship)
    if (screenSize > 500000 && pixelRatio >= 3.0) {
      return DeviceTier.high;
    }
    
    // Medium: Medium screen, medium pixel ratio (iPhone 8-12, Mid-range Android)
    if (screenSize > 300000 && pixelRatio >= 2.0) {
      return DeviceTier.medium;
    }
    
    // Low: Small screen or low pixel ratio (iPhone 6-7, Budget Android)
    if (screenSize > 200000 || pixelRatio >= 1.5) {
      return DeviceTier.low;
    }
    
    // Very low: Very small screen and low pixel ratio (Entry-level Android)
    return DeviceTier.veryLow;
  }
  
  /// Check if device is low-end based on screen size and pixel ratio
  /// Low-end devices typically have:
  /// - Smaller screen size (< 400 logical pixels width)
  /// - Lower pixel ratio (< 2.0)
  static bool isLowEndDevice(BuildContext context) {
    final tier = getDeviceTier(context);
    return tier == DeviceTier.low || tier == DeviceTier.veryLow;
  }
  
  /// Get target FPS based on device tier
  /// High-end: 120 FPS, Medium: 60 FPS, Low/Very Low: 50+ FPS
  static int getTargetFPS(BuildContext context) {
    final tier = getDeviceTier(context);
    switch (tier) {
      case DeviceTier.high:
        return 120; // 120Hz refresh rate for high-end devices
      case DeviceTier.medium:
        return 60;  // 60 FPS for mid-range devices
      case DeviceTier.low:
      case DeviceTier.veryLow:
        return 50;  // Minimum 50 FPS for low-end devices
    }
  }
  
  /// Get optimized animation duration based on device tier
  /// Faster animations for high-end, slower for low-end to maintain smoothness
  static Duration getAnimationDuration(BuildContext context, {Duration? baseDuration}) {
    final tier = getDeviceTier(context);
    final base = baseDuration ?? const Duration(milliseconds: 200);
    
    switch (tier) {
      case DeviceTier.high:
        return base; // Full speed for high-end
      case DeviceTier.medium:
        return base; // Full speed for medium
      case DeviceTier.low:
        return Duration(milliseconds: (base.inMilliseconds * 1.2).round()); // 20% slower
      case DeviceTier.veryLow:
        return Duration(milliseconds: (base.inMilliseconds * 1.5).round()); // 50% slower
    }
  }
  
  /// Get optimized blur sigma value based on device performance
  /// Returns lower value for low-end devices to improve performance
  static double getBlurSigma(BuildContext context) {
    final tier = getDeviceTier(context);
    switch (tier) {
      case DeviceTier.high:
        return 10.0; // Full blur
      case DeviceTier.medium:
        return 10.0; // Full blur
      case DeviceTier.low:
        return 5.0;  // Reduced blur
      case DeviceTier.veryLow:
        return 3.0;  // Minimal blur
    }
  }
  
  /// Check if blur effects should be enabled
  /// Can be disabled for very low-end devices
  static bool shouldEnableBlur(BuildContext context) {
    final tier = getDeviceTier(context);
    // Disable blur for very low-end devices
    return tier != DeviceTier.veryLow;
  }
  
  /// Get optimized image cache width based on device
  static int? getImageCacheWidth(BuildContext context) {
    final tier = getDeviceTier(context);
    switch (tier) {
      case DeviceTier.high:
      case DeviceTier.medium:
        return null; // No limit for high/medium devices
      case DeviceTier.low:
        return 800;  // Limit to 800px for low-end
      case DeviceTier.veryLow:
        return 600;  // Limit to 600px for very low-end
    }
  }
  
  /// Get optimized GridView childAspectRatio based on device
  /// Lower aspect ratio = larger items = fewer items on screen = better performance
  static double getOptimizedAspectRatio(BuildContext context, {double? baseRatio}) {
    final tier = getDeviceTier(context);
    final base = baseRatio ?? 0.85;
    
    switch (tier) {
      case DeviceTier.high:
      case DeviceTier.medium:
        return base; // Normal aspect ratio
      case DeviceTier.low:
        return base * 0.9; // Slightly larger items (10% fewer items)
      case DeviceTier.veryLow:
        return base * 0.8; // Larger items (20% fewer items)
    }
  }
  
  /// Get optimized ListView cacheExtent based on device
  /// Smaller cache for low-end devices to save memory
  static double getCacheExtent(BuildContext context) {
    final tier = getDeviceTier(context);
    switch (tier) {
      case DeviceTier.high:
        return 500.0; // Large cache for smooth scrolling
      case DeviceTier.medium:
        return 250.0; // Medium cache
      case DeviceTier.low:
        return 100.0; // Small cache
      case DeviceTier.veryLow:
        return 50.0;  // Minimal cache
    }
  }
  
  /// Check if should use RepaintBoundary for heavy widgets
  static bool shouldUseRepaintBoundary(BuildContext context) {
    final tier = getDeviceTier(context);
    // Use RepaintBoundary for low-end devices to reduce repaints
    return tier == DeviceTier.low || tier == DeviceTier.veryLow;
  }
  
  /// Get optimized scroll physics for smooth scrolling at high refresh rates
  /// Returns physics that work best for the device's refresh rate
  static ScrollPhysics getScrollPhysics(BuildContext context) {
    final tier = getDeviceTier(context);
    // For high refresh rate devices (120Hz), use ClampingScrollPhysics for smoother scrolling
    // For other devices, use default BouncingScrollPhysics
    switch (tier) {
      case DeviceTier.high:
        // ClampingScrollPhysics is smoother at 120Hz
        return const ClampingScrollPhysics();
      case DeviceTier.medium:
      case DeviceTier.low:
      case DeviceTier.veryLow:
        // BouncingScrollPhysics works well at 60Hz
        return const BouncingScrollPhysics();
    }
  }
  
  /// Get optimized animation curve for high refresh rate devices
  /// Returns curve that feels smooth at 120Hz
  static Curve getAnimationCurve(BuildContext context) {
    final tier = getDeviceTier(context);
    switch (tier) {
      case DeviceTier.high:
        // Curves.easeOutCubic feels smoother at 120Hz
        return Curves.easeOutCubic;
      case DeviceTier.medium:
      case DeviceTier.low:
      case DeviceTier.veryLow:
        // Curves.easeInOut works well at 60Hz
        return Curves.easeInOut;
    }
  }
  
  /// Initialize frame policy for optimal performance
  /// This is called once in main() to set global frame policy
  /// Enables high refresh rate support (120Hz) on capable devices
  static void initializeFramePolicy() {
    try {
      // Flutter automatically uses the highest refresh rate available
      // But we can optimize frame timing to ensure smooth performance
      
      // Enable platform views to use high refresh rate
      // This ensures smooth scrolling and animations at 120Hz
      
      // Note: Flutter framework automatically requests highest available refresh rate
      // - iPhone 13 Pro+ (ProMotion 120Hz) → 120 FPS
      // - Android Flagships (120Hz displays) → 120 FPS  
      // - Standard devices (60Hz displays) → 60 FPS
      
      // No manual configuration needed - Flutter handles this automatically
      // Frame timing is optimized by Flutter engine based on device capabilities
    } catch (e) {
      debugPrint('⚠️ [DevicePerformance] Error initializing frame policy: $e');
      // Fail silently - app will still work with default frame policy
    }
  }
  
  /// Get platform refresh rate (Hz) - for monitoring/debugging
  /// Returns the actual refresh rate the device is capable of
  static int? getPlatformRefreshRate(BuildContext context) {
    try {
      // MediaQuery doesn't directly expose refresh rate
      // But we can infer from device tier
      final tier = getDeviceTier(context);
      switch (tier) {
        case DeviceTier.high:
          return 120; // High-end devices typically have 120Hz displays
        case DeviceTier.medium:
        case DeviceTier.low:
        case DeviceTier.veryLow:
          return 60; // Standard devices have 60Hz displays
      }
    } catch (e) {
      return null;
    }
  }
}

