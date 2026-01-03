import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Apple-inspired Design System
/// Minimal, clean, and elegant design language
class AppleTheme {
  // Colors - Apple-inspired palette
  static const Color primaryColor = Color(0xFF007AFF); // iOS Blue
  static const Color secondaryColor = Color(0xFF5856D6); // iOS Purple
  static const Color accentColor = Color(0xFFFF9500); // iOS Orange

  // Neutral Colors
  static const Color systemBackground = Color(0xFFF2F2F7); // iOS Gray 6
  static const Color secondarySystemBackground = Color(0xFFFFFFFF); // White
  static const Color tertiarySystemBackground = Color(0xFFF9F9F9);

  // Text Colors
  static const Color label = Color(0xFF000000); // Primary text
  static const Color secondaryLabel = Color(0x99000000); // 60% opacity
  static const Color tertiaryLabel = Color(0x4D000000); // 30% opacity
  static const Color quaternaryLabel = Color(0x1F000000); // 12% opacity

  // Separator Colors
  static const Color separator = Color(0x33000000); // 20% opacity
  static const Color opaqueSeparator = Color(0xFFC6C6C8);

  // System Colors
  static const Color systemRed = Color(0xFFFF3B30);
  static const Color systemGreen = Color(0xFF34C759);
  static const Color systemBlue = Color(0xFF007AFF);
  static const Color systemOrange = Color(0xFFFF9500);
  static const Color systemYellow = Color(0xFFFFCC00);
  static const Color systemPink = Color(0xFFFF2D55);
  static const Color systemPurple = Color(0xFF5856D6);
  static const Color systemTeal = Color(0xFF5AC8FA);
  static const Color systemIndigo = Color(0xFF5856D6);

  // POS-inspired Colors (warm orange theme) - EXTREMELY VISIBLE
  static const Color instagramWhite = Color(0xFFFFFFFF);
  static const Color instagramBackground = Color(
    0xFFFFE8D6,
  ); // EXTREMELY visible warm orange background
  static const Color instagramBorder = Color(
    0xFFFFA366,
  ); // EXTREMELY visible warm orange border

  // POS Accent Colors (beautiful orange theme) - EXTREMELY VISIBLE
  static const Color posAccent = Color(
    0xFFFF5722,
  ); // Deep Orange - EXTREMELY VISIBLE
  static const Color posAccentLight = Color(
    0xFFFFD4B3,
  ); // Light warm orange - EXTREMELY VISIBLE
  static const Color posAccentDark = Color(0xFFE64A19); // Darker orange
  static const Color posAccentMedium = Color(0xFFFF8C5A); // Medium warm orange

  // Blur/Translucency Colors
  static const Color blurBackground = Color(
    0xF0FFFFFF,
  ); // White with ~94% opacity
  static const Color blurBackgroundDark = Color(
    0xF0000000,
  ); // Black with ~94% opacity

  // Spacing System (8pt grid)
  static const double spacingXS = 4.0;
  static const double spacingS = 8.0;
  static const double spacingM = 16.0;
  static const double spacingL = 24.0;
  static const double spacingXL = 32.0;
  static const double spacingXXL = 40.0;
  static const double spacingXXXL = 48.0;

  // Border Radius
  static const double radiusS = 8.0;
  static const double radiusM = 12.0;
  static const double radiusL = 16.0;
  static const double radiusXL = 20.0;

  // Elevation (subtle shadows)
  static List<BoxShadow> get shadowSmall => [
    BoxShadow(
      color: Colors.black.withOpacity(0.05),
      blurRadius: 4,
      offset: const Offset(0, 2),
    ),
  ];

  static List<BoxShadow> get shadowMedium => [
    BoxShadow(
      color: Colors.black.withOpacity(0.08),
      blurRadius: 8,
      offset: const Offset(0, 4),
    ),
  ];

  static List<BoxShadow> get shadowLarge => [
    BoxShadow(
      color: Colors.black.withOpacity(0.1),
      blurRadius: 16,
      offset: const Offset(0, 8),
    ),
  ];

  // Typography
  static const TextStyle largeTitle = TextStyle(
    fontSize: 34,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.37,
    height: 1.2,
  );

  static const TextStyle title1 = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.36,
    height: 1.2,
  );

  static const TextStyle title2 = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.35,
    height: 1.3,
  );

  static const TextStyle title3 = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.38,
    height: 1.3,
  );

  static const TextStyle headline = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.41,
    height: 1.4,
  );

  static const TextStyle body = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.41,
    height: 1.4,
  );

  static const TextStyle callout = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.32,
    height: 1.4,
  );

  static const TextStyle subheadline = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.24,
    height: 1.4,
  );

  static const TextStyle footnote = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.08,
    height: 1.4,
  );

  static const TextStyle caption1 = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    letterSpacing: 0,
    height: 1.3,
  );

  static const TextStyle caption2 = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.07,
    height: 1.3,
  );
}

/// Apple-inspired Theme Data
class AppleThemeData {
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,

      // Color Scheme
      colorScheme: ColorScheme.light(
        primary: AppleTheme.primaryColor,
        secondary: AppleTheme.secondaryColor,
        surface: AppleTheme.secondarySystemBackground,
        background: AppleTheme.systemBackground,
        error: AppleTheme.systemRed,
        onPrimary: Colors.white,
        onSecondary: Colors.white,
        onSurface: AppleTheme.label,
        onBackground: AppleTheme.label,
        onError: Colors.white,
      ),

      // Scaffold
      scaffoldBackgroundColor: AppleTheme.instagramBackground,

      // AppBar Theme
      appBarTheme: AppBarTheme(
        elevation: 0,
        centerTitle: false,
        backgroundColor: AppleTheme.secondarySystemBackground,
        foregroundColor: AppleTheme.label,
        systemOverlayStyle: SystemUiOverlayStyle.dark,
        titleTextStyle: AppleTheme.headline.copyWith(color: AppleTheme.label),
        iconTheme: const IconThemeData(color: AppleTheme.label, size: 24),
      ),

      // Card Theme
      cardTheme: CardThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppleTheme.radiusM),
        ),
        color: AppleTheme.secondarySystemBackground,
        margin: EdgeInsets.zero,
      ),

      // Input Decoration Theme
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppleTheme.secondarySystemBackground,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppleTheme.spacingM,
          vertical: AppleTheme.spacingM,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppleTheme.radiusM),
          borderSide: BorderSide(color: AppleTheme.separator, width: 0.5),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppleTheme.radiusM),
          borderSide: BorderSide(color: AppleTheme.separator, width: 0.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppleTheme.radiusM),
          borderSide: const BorderSide(
            color: AppleTheme.primaryColor,
            width: 2,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppleTheme.radiusM),
          borderSide: const BorderSide(color: AppleTheme.systemRed, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppleTheme.radiusM),
          borderSide: const BorderSide(color: AppleTheme.systemRed, width: 2),
        ),
        labelStyle: AppleTheme.body.copyWith(color: AppleTheme.secondaryLabel),
        hintStyle: AppleTheme.body.copyWith(color: AppleTheme.tertiaryLabel),
      ),

      // Elevated Button Theme
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          backgroundColor: AppleTheme.primaryColor,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(
            horizontal: AppleTheme.spacingL,
            vertical: AppleTheme.spacingM,
          ),
          minimumSize: const Size(0, 50), // Minimum touch target
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppleTheme.radiusM),
          ),
          textStyle: AppleTheme.headline.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      // Outlined Button Theme
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          elevation: 0,
          backgroundColor: Colors.transparent,
          foregroundColor: AppleTheme.primaryColor,
          padding: const EdgeInsets.symmetric(
            horizontal: AppleTheme.spacingL,
            vertical: AppleTheme.spacingM,
          ),
          minimumSize: const Size(0, 50),
          side: const BorderSide(color: AppleTheme.primaryColor, width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppleTheme.radiusM),
          ),
          textStyle: AppleTheme.headline.copyWith(
            color: AppleTheme.primaryColor,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      // Text Button Theme
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppleTheme.primaryColor,
          padding: const EdgeInsets.symmetric(
            horizontal: AppleTheme.spacingM,
            vertical: AppleTheme.spacingS,
          ),
          minimumSize: const Size(0, 44),
          textStyle: AppleTheme.headline.copyWith(
            color: AppleTheme.primaryColor,
            fontWeight: FontWeight.w400,
          ),
        ),
      ),

      // Divider Theme
      dividerTheme: const DividerThemeData(
        color: AppleTheme.separator,
        thickness: 0.5,
        space: 1,
      ),

      // Icon Theme
      iconTheme: const IconThemeData(color: AppleTheme.label, size: 24),

      // Text Theme
      textTheme: const TextTheme(
        displayLarge: AppleTheme.largeTitle,
        displayMedium: AppleTheme.title1,
        displaySmall: AppleTheme.title2,
        headlineMedium: AppleTheme.title3,
        headlineSmall: AppleTheme.headline,
        titleLarge: AppleTheme.headline,
        bodyLarge: AppleTheme.body,
        bodyMedium: AppleTheme.callout,
        bodySmall: AppleTheme.subheadline,
        labelLarge: AppleTheme.subheadline,
        labelMedium: AppleTheme.footnote,
        labelSmall: AppleTheme.caption1,
      ),

      // Bottom Navigation Bar Theme
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: AppleTheme.secondarySystemBackground,
        selectedItemColor: AppleTheme.primaryColor,
        unselectedItemColor: AppleTheme.tertiaryLabel,
        elevation: 0,
        type: BottomNavigationBarType.fixed,
        selectedLabelStyle: AppleTheme.caption1,
        unselectedLabelStyle: AppleTheme.caption1,
      ),

      // Floating Action Button Theme
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppleTheme.primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppleTheme.radiusL),
        ),
      ),

      // Chip Theme
      chipTheme: ChipThemeData(
        backgroundColor: AppleTheme.tertiarySystemBackground,
        deleteIconColor: AppleTheme.secondaryLabel,
        disabledColor: AppleTheme.quaternaryLabel,
        selectedColor: AppleTheme.primaryColor,
        secondarySelectedColor: AppleTheme.secondaryColor,
        padding: const EdgeInsets.symmetric(
          horizontal: AppleTheme.spacingM,
          vertical: AppleTheme.spacingS,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppleTheme.radiusL),
        ),
        labelStyle: AppleTheme.subheadline,
        secondaryLabelStyle: AppleTheme.subheadline.copyWith(
          color: Colors.white,
        ),
      ),
    );
  }
}
