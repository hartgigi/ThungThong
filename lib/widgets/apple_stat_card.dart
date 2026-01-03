import 'package:flutter/material.dart';
import '../theme/apple_theme.dart';
import 'apple_card.dart';

/// Apple-style Stat Card Widget
/// Minimal stat card with icon, value, and label
class AppleStatCard extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final Color? iconColor;
  final Color? backgroundColor;
  final VoidCallback? onTap;

  const AppleStatCard({
    super.key,
    required this.icon,
    required this.value,
    required this.label,
    this.iconColor,
    this.backgroundColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cardColor = backgroundColor ?? AppleTheme.secondarySystemBackground;
    final iconColorValue = iconColor ?? AppleTheme.primaryColor;

    return AppleCard(
      onTap: onTap,
      backgroundColor: cardColor,
      padding: const EdgeInsets.all(AppleTheme.spacingM),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: iconColorValue.withOpacity(0.1),
              borderRadius: BorderRadius.circular(AppleTheme.radiusS),
            ),
            child: Icon(
              icon,
              color: iconColorValue,
              size: 20,
            ),
          ),
          const SizedBox(height: AppleTheme.spacingM),
          Flexible(
            child: Text(
              value,
              style: AppleTheme.title2.copyWith(
                color: AppleTheme.label,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(height: AppleTheme.spacingXS),
          Flexible(
            child: Text(
              label,
              style: AppleTheme.footnote.copyWith(
                color: AppleTheme.secondaryLabel,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

