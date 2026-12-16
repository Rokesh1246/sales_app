import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/navigation_provider.dart';
import '../../providers/profile_provider.dart';
import '../constants/app_colors.dart';
import '../constants/app_routes.dart';
import 'app_logo.dart';

/// Mobile navigation drawer mirroring the SAAS sidebar sections and active pill styling.
class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    final nav = context.watch<NavigationProvider>();
    final profile = context.watch<ProfileProvider>().profile;

    return Drawer(
      width: 280,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 16, 16),
              child: Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: AppLogo(
                        logoText: profile.logoText,
                        logoAssetPath: profile.logoAssetPath,
                        fontSize: 20,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close menu',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 12),
                children: [
                  const _SectionHeader(label: 'Navigation'),
                  _DrawerItem(
                    icon: Icons.speed_outlined,
                    label: AppSection.dashboard.title,
                    isSelected: nav.currentSection == AppSection.dashboard,
                    onTap: () => _navigate(context, AppSection.dashboard),
                  ),
                  const SizedBox(height: 12),
                  const _SectionHeader(label: 'Employee Management'),
                  if (profile.canManageEmployees)
                    _DrawerItem(
                      icon: Icons.person_outline_rounded,
                      label: AppSection.employee.title,
                      isSelected: nav.currentSection == AppSection.employee,
                      onTap: () => _navigate(context, AppSection.employee),
                    ),
                  _DrawerItem(
                    icon: Icons.edit_note_rounded,
                    label: AppSection.mapping.title,
                    isSelected: nav.currentSection == AppSection.mapping,
                    onTap: () => _navigate(context, AppSection.mapping),
                  ),
                  _DrawerItem(
                    icon: Icons.list_alt_rounded,
                    label: AppSection.myPlan.title,
                    isSelected: nav.currentSection == AppSection.myPlan,
                    onTap: () => _navigate(context, AppSection.myPlan),
                  ),
                  _DrawerItem(
                    icon: Icons.drive_file_rename_outline_rounded,
                    label: AppSection.leads.title,
                    isSelected: nav.currentSection == AppSection.leads,
                    onTap: () => _navigate(context, AppSection.leads),
                  ),
                  _DrawerItem(
                    icon: Icons.history_rounded,
                    label: AppSection.myFollowupHistory.title,
                    isSelected:
                        nav.currentSection == AppSection.myFollowupHistory,
                    onTap: () =>
                        _navigate(context, AppSection.myFollowupHistory),
                  ),
                  _DrawerItem(
                    icon: Icons.help_outline_rounded,
                    label: AppSection.myTeamFollowup.title,
                    isSelected: nav.currentSection == AppSection.myTeamFollowup,
                    onTap: () => _navigate(context, AppSection.myTeamFollowup),
                  ),
                  _DrawerItem(
                    icon: Icons.credit_card_outlined,
                    label: AppSection.payment.title,
                    isSelected: nav.currentSection == AppSection.payment,
                    onTap: () => _navigate(context, AppSection.payment),
                  ),
                  _DrawerItem(
                    icon: Icons.settings_outlined,
                    label: AppSection.leadSettings.title,
                    isSelected: nav.currentSection == AppSection.leadSettings,
                    trailing: Icon(
                      nav.isLeadSettingsExpanded
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      size: 20,
                      color: AppColors.textSecondary,
                    ),
                    onTap: () {
                      nav.toggleLeadSettings();
                    },
                  ),
                  if (nav.isLeadSettingsExpanded)
                    Padding(
                      padding: const EdgeInsets.only(left: 34, right: 12),
                      child: Column(
                        children: [
                          _SubDrawerItem(
                            label: 'Lead Statuses',
                            onTap: () =>
                                _navigate(context, AppSection.leadSettings),
                          ),
                          _SubDrawerItem(
                            label: 'Lead Sources',
                            onTap: () =>
                                _navigate(context, AppSection.leadSettings),
                          ),
                          _SubDrawerItem(
                            label: 'Follow-up Rules',
                            onTap: () =>
                                _navigate(context, AppSection.leadSettings),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const Divider(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: SizedBox(
                width: double.infinity,
                child: Text.rich(
                  TextSpan(
                    text: '© All rights reserved ',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textMuted,
                    ),
                    children: [
                      TextSpan(
                        text: profile.logoText,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppColors.primaryBright,
                        ),
                      ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _navigate(BuildContext context, AppSection section) {
    context.read<NavigationProvider>().selectSection(section);
    Navigator.of(context).pop();
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 16, 8),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppColors.textMuted,
        ),
      ),
    );
  }
}

class _DrawerItem extends StatelessWidget {
  const _DrawerItem({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
    this.trailing,
  });

  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Material(
        color: isSelected ? AppColors.primarySoft : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 20,
                  color: isSelected
                      ? AppColors.primary
                      : AppColors.textSecondary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight:
                          isSelected ? FontWeight.w600 : FontWeight.w500,
                      color: isSelected
                          ? AppColors.primary
                          : AppColors.textPrimary,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SubDrawerItem extends StatelessWidget {
  const _SubDrawerItem({
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        child: Row(
          children: [
            const Icon(
              Icons.circle,
              size: 6,
              color: AppColors.textMuted,
            ),
            const SizedBox(width: 10),
            Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
