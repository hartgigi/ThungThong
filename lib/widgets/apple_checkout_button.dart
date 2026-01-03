import 'package:flutter/material.dart';
import '../theme/apple_theme.dart';

/// Apple-style checkout button: large, rounded, minimal
class AppleCheckoutButton extends StatelessWidget {
  final String text;
  final String? price;
  final VoidCallback? onPressed;
  final bool isLoading;
  final Color? backgroundColor;
  final Color? textColor;

  const AppleCheckoutButton({
    super.key,
    required this.text,
    this.price,
    this.onPressed,
    this.isLoading = false,
    this.backgroundColor,
    this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = backgroundColor ?? AppleTheme.label; // Black by default (iOS style)
    final txtColor = textColor ?? Colors.white;

    return Container(
      width: double.infinity,
      height: 56, // iOS standard button height
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(AppleTheme.radiusL),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: isLoading ? null : onPressed,
          borderRadius: BorderRadius.circular(AppleTheme.radiusL),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: AppleTheme.spacingL),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (isLoading)
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(txtColor),
                    ),
                  )
                else ...[
                  Text(
                    text,
                    style: AppleTheme.headline.copyWith(
                      color: txtColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (price != null) ...[
                    const SizedBox(width: AppleTheme.spacingS),
                    Text(
                      price!,
                      style: AppleTheme.headline.copyWith(
                        color: txtColor.withOpacity(0.8),
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

