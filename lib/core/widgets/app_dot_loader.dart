import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';

/// Animated three-dot loader styled with the SalesPro brand palette
/// ([AppColors.growthGreen], [AppColors.teal], [AppColors.royalBlue]).
class AppDotLoader extends StatefulWidget {
  const AppDotLoader({
    super.key,
    this.dotSize = 10,
    this.spacing = 6,
    this.color,
  });

  /// Compact white/tinted variant for inside ElevatedButtons.
  const AppDotLoader.button({
    super.key,
    this.dotSize = 6,
    this.spacing = 5,
    this.color = Colors.white,
  });

  final double dotSize;
  final double spacing;
  final Color? color;

  @override
  State<AppDotLoader> createState() => _AppDotLoaderState();
}

class _AppDotLoaderState extends State<AppDotLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  static const List<Color> _brandColors = [
    AppColors.growthGreen,
    AppColors.teal,
    AppColors.royalBlue,
  ];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(3, (index) {
            final phase = (_controller.value * 2 * math.pi) - (index * 0.9);
            final wave = (math.sin(phase) + 1) / 2; // 0..1
            final scale = 0.65 + (wave * 0.45);
            final opacity = 0.4 + (wave * 0.6);
            final offsetY = -wave * (widget.dotSize * 0.45);
            final dotColor = widget.color ?? _brandColors[index];

            return Padding(
              padding: EdgeInsets.symmetric(horizontal: widget.spacing / 2),
              child: Transform.translate(
                offset: Offset(0, offsetY),
                child: Transform.scale(
                  scale: scale,
                  child: Opacity(
                    opacity: opacity,
                    child: Container(
                      width: widget.dotSize,
                      height: widget.dotSize,
                      decoration: BoxDecoration(
                        color: dotColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}
