import 'package:material_ui/material_ui.dart';

/// Color tokens matching the SalesPro brand logo and CRM design system.
abstract final class AppColors {
  /// Royal Blue (#0878E0) — primary interactive actions and Pro accent.
  static const Color royalBlue = Color(0xFF0878E0);
  static const Color primary = royalBlue;

  /// Teal (#008F96) — gradient transition between Growth Green and Royal Blue.
  static const Color teal = Color(0xFF008F96);
  static const Color primaryBright = teal;
  static const Color primarySoft = Color(0xFFEAF4FE);

  /// Growth Green (#39B54A) — growth arrow, icon accent, and active indicators.
  static const Color growthGreen = Color(0xFF39B54A);
  static const Color accentGreen = growthGreen;
  static const Color accentGreenDark = Color(0xFF2B8F39);

  /// Navy Blue (#142B56) — Sales text and deep brand navy.
  static const Color navyBlue = Color(0xFF142B56);
  static const Color accentNavy = navyBlue;
  static const Color newBadgeOrange = Color(0xFFEA7B2D);

  static const LinearGradient proGradient = LinearGradient(
    colors: [growthGreen, teal, royalBlue],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  static const Color background = Color(0xFFF7F8FA);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color border = Color(0xFFE2E8F0);
  static const Color divider = Color(0xFFF1F5F9);

  static const Color textPrimary = navyBlue;
  static const Color textSecondary = Color(0xFF475569);
  static const Color textMuted = Color(0xFF94A3B8);

  static const Color infoBg = Color(0xFFEAF4FE);
  static const Color infoText = royalBlue;

  static const Color successBg = Color(0xFFECF9EE);
  static const Color successText = accentGreenDark;

  static const Color warningBg = Color(0xFFFFFBEB);
  static const Color warningText = Color(0xFFD97706);

  static const Color danger = Color(0xFFEF4444);
  static const Color calendarTodayBg = Color(0xFFFEF9C3);
}
