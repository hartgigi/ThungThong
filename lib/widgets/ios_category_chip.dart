import 'package:flutter/material.dart';
import '../theme/apple_theme.dart';
import '../utils/device_performance.dart';

/// iOS-style category chip (like Instagram story filters)
/// Automatically optimizes animation for device performance
class IOSCategoryChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const IOSCategoryChip({
    super.key,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // Get optimized animation duration and curve based on device tier
    final duration = DevicePerformance.getAnimationDuration(
      context,
      baseDuration: const Duration(milliseconds: 200),
    );
    
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: duration,
        curve: DevicePerformance.getAnimationCurve(context),
        padding: const EdgeInsets.symmetric(
          horizontal: AppleTheme.spacingM,
          vertical: AppleTheme.spacingS,
        ),
        decoration: BoxDecoration(
          color: isSelected
              ? AppleTheme.posAccent
              : AppleTheme.posAccentLight.withOpacity(0.5),
          borderRadius: BorderRadius.circular(AppleTheme.radiusXL),
          border: Border.all(
            color: isSelected
                ? AppleTheme.posAccent
                : AppleTheme.posAccentMedium.withOpacity(0.4),
            width: isSelected ? 2 : 1,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppleTheme.posAccent.withOpacity(0.3),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: AppleTheme.subheadline.copyWith(
            color: isSelected ? Colors.white : AppleTheme.label,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ),
    );
  }
}
