import 'package:flutter/material.dart';
import '../theme/apple_theme.dart';

/// Apple-style Section Widget
/// Section header with optional action button
class AppleSection extends StatelessWidget {
  final String title;
  final Widget? action;
  final Widget child;
  final EdgeInsetsGeometry? padding;

  const AppleSection({
    super.key,
    required this.title,
    this.action,
    required this.child,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding ??
          const EdgeInsets.symmetric(
            horizontal: AppleTheme.spacingM,
            vertical: AppleTheme.spacingL,
          ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(
              left: AppleTheme.spacingS,
              bottom: AppleTheme.spacingM,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  title,
                  style: AppleTheme.title3.copyWith(
                    color: AppleTheme.label,
                  ),
                ),
                if (action != null) action!,
              ],
            ),
          ),
          child,
        ],
      ),
    );
  }
}

