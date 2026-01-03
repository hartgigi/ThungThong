import 'package:flutter/material.dart';
import 'dart:ui';
import '../theme/apple_theme.dart';
import '../utils/device_performance.dart';

/// Translucent bottom bar with blur effect (iOS style)
/// Automatically optimizes for low-end devices
class BlurBottomBar extends StatelessWidget {
  final Widget child;
  final Color? backgroundColor;
  final EdgeInsetsGeometry? padding;
  final Border? border;
  final double? blurSigma; // Optional override for blur intensity

  const BlurBottomBar({
    super.key,
    required this.child,
    this.backgroundColor,
    this.padding,
    this.border,
    this.blurSigma,
  });

  @override
  Widget build(BuildContext context) {
    // Get optimized blur sigma based on device performance
    final sigma = blurSigma ?? DevicePerformance.getBlurSigma(context);
    final enableBlur = DevicePerformance.shouldEnableBlur(context);
    
    final containerContent = Container(
      decoration: BoxDecoration(
        color: (backgroundColor ?? AppleTheme.blurBackground).withOpacity(
          0.95,
        ),
        border:
            border ??
            Border(
              top: BorderSide(
                color: AppleTheme.posAccentLight.withOpacity(0.5),
                width: 1,
              ),
            ),
      ),
      padding: padding ?? const EdgeInsets.all(AppleTheme.spacingM),
      child: SafeArea(top: false, child: child),
    );
    
    // Apply blur only if enabled and sigma > 0
    if (enableBlur && sigma > 0) {
      return ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
          child: containerContent,
        ),
      );
    }
    
    // Fallback: no blur for very low-end devices
    return containerContent;
  }
}
