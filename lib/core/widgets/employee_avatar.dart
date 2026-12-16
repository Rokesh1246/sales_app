import 'package:material_ui/material_ui.dart';

import '../../models/employee_model.dart';
import '../constants/app_colors.dart';

/// Displays an employee's circular profile image (or initials avatar fallback)
/// with an Active/Inactive status indicator dot.
class EmployeeAvatar extends StatelessWidget {
  const EmployeeAvatar({
    super.key,
    required this.employee,
    this.radius = 24,
    this.showStatusDot = true,
  });

  final EmployeeModel employee;
  final double radius;
  final bool showStatusDot;

  @override
  Widget build(BuildContext context) {
    final hasImage =
        employee.avatarUrl != null && employee.avatarUrl!.trim().isNotEmpty;
    final diameter = radius * 2;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: diameter,
          height: diameter,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.primarySoft,
            border: Border.all(
              color: employee.isActive
                  ? AppColors.accentGreen.withValues(alpha: 0.45)
                  : AppColors.border,
              width: 1.5,
            ),
          ),
          child: ClipOval(
            child: hasImage
                ? Image.network(
                    employee.avatarUrl!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => _InitialsAvatar(
                      initials: employee.initials,
                      radius: radius,
                    ),
                  )
                : _InitialsAvatar(
                    initials: employee.initials,
                    radius: radius,
                  ),
          ),
        ),
        if (showStatusDot)
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: radius * 0.48,
              height: radius * 0.48,
              decoration: BoxDecoration(
                color: employee.isActive
                    ? AppColors.accentGreenDark
                    : AppColors.textMuted,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.surface, width: 2),
              ),
            ),
          ),
      ],
    );
  }
}

class _InitialsAvatar extends StatelessWidget {
  const _InitialsAvatar({required this.initials, required this.radius});

  final String initials;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.primarySoft, Color(0xFFDCEAFE)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        initials,
        style: TextStyle(
          fontSize: radius * 0.72,
          fontWeight: FontWeight.w800,
          color: AppColors.primary,
        ),
      ),
    );
  }
}
