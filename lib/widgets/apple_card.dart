import 'package:flutter/material.dart';
import '../theme/apple_theme.dart';

/// Apple-style Card Widget
/// Minimal card with subtle shadow and rounded corners
class AppleCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Color? backgroundColor;
  final VoidCallback? onTap;
  final double? borderRadius;

  const AppleCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.backgroundColor,
    this.onTap,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    final card = Container(
      margin: margin ?? EdgeInsets.zero,
      decoration: BoxDecoration(
        color: backgroundColor ?? AppleTheme.instagramWhite,
        borderRadius: BorderRadius.circular(borderRadius ?? AppleTheme.radiusM),
        border: Border.all(
          color: AppleTheme.posAccentLight.withOpacity(0.5),
          width: 0.5,
        ),
        boxShadow: [
          BoxShadow(
            color: AppleTheme.posAccentLight.withOpacity(0.2),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(
            borderRadius ?? AppleTheme.radiusM,
          ),
          child: Padding(
            padding: padding ?? const EdgeInsets.all(AppleTheme.spacingM),
            child: child,
          ),
        ),
      ),
    );

    return card;
  }
}
