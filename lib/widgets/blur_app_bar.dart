import 'package:flutter/material.dart';
import 'dart:ui';
import '../theme/apple_theme.dart';
import '../utils/device_performance.dart';

/// Translucent AppBar with blur effect (iOS style)
/// Automatically optimizes for low-end devices
class BlurAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String? title;
  final Widget? titleWidget;
  final List<Widget>? actions;
  final Widget? leading;
  final bool centerTitle;
  final double? elevation;
  final Color? backgroundColor;
  final double? blurSigma; // Optional override for blur intensity

  const BlurAppBar({
    super.key,
    this.title,
    this.titleWidget,
    this.actions,
    this.leading,
    this.centerTitle = false,
    this.elevation,
    this.backgroundColor,
    this.blurSigma,
  }) : assert(
         title != null || titleWidget != null,
         'Either title or titleWidget must be provided',
       );

  @override
  Widget build(BuildContext context) {
    // Get optimized blur sigma based on device performance
    final sigma = blurSigma ?? DevicePerformance.getBlurSigma(context);
    final enableBlur = DevicePerformance.shouldEnableBlur(context);

    final appBarContent = Container(
      decoration: BoxDecoration(
        color: (backgroundColor ?? AppleTheme.blurBackground).withOpacity(0.95),
        // ลบ border เพื่อให้ดูเป็นเนื้อเดียวกันกับหน้าหลัก
      ),
      child: AppBar(
        title: titleWidget ?? (title != null ? Text(title!) : null),
        actions: actions,
        leading: leading,
        centerTitle: centerTitle,
        elevation: elevation ?? 0,
        backgroundColor: Colors.transparent,
        foregroundColor: AppleTheme.label,
        titleTextStyle: AppleTheme.headline.copyWith(
          color: AppleTheme.label,
          fontWeight: FontWeight.w600,
        ),
        iconTheme: const IconThemeData(color: AppleTheme.label, size: 24),
      ),
    );

    // Apply blur only if enabled and sigma > 0
    if (enableBlur && sigma > 0) {
      return ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
          child: appBarContent,
        ),
      );
    }

    // Fallback: no blur for very low-end devices
    return appBarContent;
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}
