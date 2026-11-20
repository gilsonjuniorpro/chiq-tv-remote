import 'package:flutter/material.dart';

/// Visual palette and ThemeData tailored to the matte-black CHiQ L32G5NW remote.
class ChiqTheme {
  const ChiqTheme._();

  static const Color scaffoldBg = Color(0xFF0C0E12);
  static const Color chassisBg = Color(0xFF16191F);
  static const Color chassisBorder = Color(0xFF2B303B);
  static const Color surfaceCard = Color(0xFF1C2029);
  static const Color keyBg = Color(0xFF232833);
  static const Color keyPressedBg = Color(0xFF343B4B);
  static const Color keyBorder = Color(0xFF333A48);
  static const Color dpadRingBg = Color(0xFF1D212A);

  static const Color textPrimary = Color(0xFFF2F4F8);
  static const Color textSecondary = Color(0xFF9BA4B5);
  static const Color textMuted = Color(0xFF6B7385);

  static const Color powerRed = Color(0xFFD92D20);
  static const Color connectedGreen = Color(0xFF22C55E);
  static const Color accentCyan = Color(0xFF38BDF8);
  static const Color warningAmber = Color(0xFFF59E0B);

  // Branded shortcut colors matching the physical CHiQ L32G5NW remote
  static const Color netflixRed = Color(0xFFE50914);
  static const Color youtubeRed = Color(0xFFFF0000);
  static const Color primeBlue = Color(0xFF00A8E1);
  static const Color googlePlayPink = Color(0xFFE91E63);

  // Bottom 4 teletext color buttons
  static const Color dotRed = Color(0xFFE53935);
  static const Color dotGreen = Color(0xFF2E9E47);
  static const Color dotYellow = Color(0xFFF5C518);
  static const Color dotBlue = Color(0xFF1E88E5);

  static ThemeData darkTheme() {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: scaffoldBg,
      colorScheme: const ColorScheme.dark(
        primary: accentCyan,
        secondary: powerRed,
        surface: surfaceCard,
        onSurface: textPrimary,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: scaffoldBg,
        foregroundColor: textPrimary,
        elevation: 0,
        centerTitle: false,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: surfaceCard,
        contentTextStyle: const TextStyle(color: textPrimary),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: chassisBorder),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: chassisBg,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: chassisBg,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: chassisBorder),
        ),
      ),
    );
  }
}
