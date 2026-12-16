import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';

/// Displays the brand logo in the mobile header and navigation drawer.
class AppLogo extends StatelessWidget {
  const AppLogo({
    super.key,
    required this.logoText,
    this.logoAssetPath,
    this.tagline = 'CONNECT  |  TRACK  |  GROW',
    this.fontSize = 18,
  });

  final String logoText;
  final String? logoAssetPath;
  final String tagline;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    if (logoAssetPath != null && logoAssetPath!.isNotEmpty) {
      return Image.asset(
        logoAssetPath!,
        height: fontSize + 14,
        fit: BoxFit.contain,
      );
    }

    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.accentNavy, AppColors.accentGreen],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.trending_up_rounded,
              size: 20,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '$logoText ',
                      style: TextStyle(
                        fontSize: fontSize,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        color: AppColors.accentNavy,
                      ),
                    ),
                    TextSpan(
                      text: 'SALES',
                      style: TextStyle(
                        fontSize: fontSize,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        color: AppColors.accentGreen,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                tagline,
                style: const TextStyle(
                  fontSize: 8.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.8,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
