import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/navigation_provider.dart';
import '../../providers/notification_provider.dart';
import '../../providers/profile_provider.dart';
import '../constants/app_colors.dart';
import 'app_logo.dart';
import 'notification_sheet.dart';
import 'profile_image_picker.dart';
import 'profile_sheet.dart';

/// Clean mobile AppBar displaying Back navigation (for Drawer screens),
/// Brand Logo, Notification button, and Profile avatar.
class AppHeader extends StatelessWidget implements PreferredSizeWidget {
  const AppHeader({super.key});

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<ProfileProvider>().profile;
    final unreadCount = context.watch<NotificationProvider>().unreadCount;
    final nav = context.watch<NavigationProvider>();

    return AppBar(
      automaticallyImplyLeading: false,
      backgroundColor: AppColors.background,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleSpacing: nav.isDrawerSection ? 8 : 16,
      title: Row(
        children: [
          if (nav.isDrawerSection) ...[
            IconButton(
              tooltip: 'Back',
              onPressed: nav.goBack,
              icon: const Icon(
                Icons.arrow_back_rounded,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(width: 2),
          ],
          Flexible(
            child: AppLogo(
              logoText: profile.logoText,
              logoAssetPath: profile.logoAssetPath,
            ),
          ),
        ],
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: IconButton(
              tooltip: 'Notifications',
              onPressed: () => NotificationSheet.show(context),
              icon: Badge(
                isLabelVisible: unreadCount > 0,
                label: Text(
                  unreadCount > 9 ? '9+' : '$unreadCount',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                backgroundColor: AppColors.danger,
                child: const Icon(
                  Icons.notifications_rounded,
                  size: 21,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(right: 16, left: 10, top: 8, bottom: 8),
          child: Tooltip(
            message: 'Profile',
            child: InkWell(
              borderRadius: BorderRadius.circular(24),
              onTap: () => ProfileSheet.show(context),
              child: Container(
                padding: const EdgeInsets.all(2.5),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: ProfileAvatarView(
                  bytes: profile.avatarBytes,
                  imageUrl: profile.avatarUrl,
                  radius: 18,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
