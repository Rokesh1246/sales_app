import 'package:material_ui/material_ui.dart';

import '../../models/employee_model.dart';
import '../constants/app_colors.dart';
import 'profile_image_picker.dart';

/// Displays an employee's circular profile image (uploaded bytes, URL, or initials fallback)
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
    return Stack(
      clipBehavior: Clip.none,
      children: [
        ProfileAvatarView(
          bytes: employee.avatarBytes,
          imageUrl: employee.avatarUrl,
          initials: employee.initials,
          radius: radius,
          borderColor: employee.isActive
              ? AppColors.accentGreen.withValues(alpha: 0.45)
              : AppColors.border,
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
