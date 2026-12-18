import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';

/// Displays the SalesPro brand logo in the header, drawer, and login screen.
class AppLogo extends StatelessWidget {
  const AppLogo({
    super.key,
    this.logoText = 'SalesPro',
    this.logoAssetPath,
    this.tagline = 'CONNECT  |  TRACK  |  GROW',
    this.fontSize = 19,
    this.showTagline = false,
  });

  final String logoText;
  final String? logoAssetPath;
  final String tagline;
  final double fontSize;
  final bool showTagline;

  @override
  Widget build(BuildContext context) {
    if (logoAssetPath != null && logoAssetPath!.isNotEmpty) {
      return Image.asset(
        logoAssetPath!,
        height: fontSize + 18,
        fit: BoxFit.contain,
      );
    }

    final isSalesPro =
        logoText.trim().isEmpty || logoText.trim().toLowerCase() == 'salespro';

    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SvgPicture.asset(
            'assets/icons/salespro_mark.svg',
            width: fontSize + 14,
            height: fontSize + 14,
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isSalesPro)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Sales',
                      style: TextStyle(
                        fontSize: fontSize,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                        color: AppColors.navyBlue,
                      ),
                    ),
                    ShaderMask(
                      blendMode: BlendMode.srcIn,
                      shaderCallback: (bounds) =>
                          AppColors.proGradient.createShader(
                        Rect.fromLTWH(0, 0, bounds.width, bounds.height),
                      ),
                      child: Text(
                        'Pro',
                        style: TextStyle(
                          fontSize: fontSize,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                )
              else
                Text(
                  logoText,
                  style: TextStyle(
                    fontSize: fontSize,
                    fontWeight: FontWeight.w800,
                    color: AppColors.navyBlue,
                  ),
                ),
              if (showTagline)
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
