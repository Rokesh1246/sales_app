import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/user_profile.dart';
import '../../providers/lead_provider.dart';
import '../../providers/navigation_provider.dart';
import '../../providers/profile_provider.dart';
import '../../screens/auth/change_password_screen.dart';
import '../constants/app_colors.dart';
import '../constants/app_routes.dart';
import 'app_dot_loader.dart';
import 'profile_image_picker.dart';

/// Minimalist full-screen Profile page inspired by clean mobile profile UI:
/// - Circular top action buttons (`Back`, `Photo`, `More`)
/// - Centered avatar with verified/camera badge, full name, and role/contact bio
/// - 3-column stats strip (`Leads`, `Follow-ups`, `Status`)
/// - Dark navy pill `Edit Profile` button + circular `Settings` icon button
/// - 2-column quick cards (`My Plan` & `Payment`)
/// - Minimalist `My Details` and `Recent Activity / Account` cards + `Sign Out`
class ProfileSheet extends StatefulWidget {
  const ProfileSheet({super.key});

  static Future<void> show(BuildContext context) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const ProfileSheet(),
      ),
    );
  }

  @override
  State<ProfileSheet> createState() => _ProfileSheetState();
}

class _ProfileSheetState extends State<ProfileSheet> {
  final _formKey = GlobalKey<FormState>();
  bool _isEditing = false;
  late final TextEditingController _firstNameCtrl;
  late final TextEditingController _lastNameCtrl;
  late final TextEditingController _phoneCtrl;
  Uint8List? _pendingAvatarBytes;

  @override
  void initState() {
    super.initState();
    final user = context.read<ProfileProvider>().profile;
    _firstNameCtrl = TextEditingController(
      text: user.firstName.isNotEmpty
          ? user.firstName
          : user.name.split(' ').first,
    );
    _lastNameCtrl = TextEditingController(
      text: user.lastName.isNotEmpty
          ? user.lastName
          : user.name.split(' ').skip(1).join(' '),
    );
    _phoneCtrl = TextEditingController(text: user.phone);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _refreshProfile();
    });
  }

  void _syncControllers(UserProfile user) {
    _firstNameCtrl.text = user.firstName.isNotEmpty
        ? user.firstName
        : user.name.split(' ').first;
    _lastNameCtrl.text = user.lastName.isNotEmpty
        ? user.lastName
        : user.name.split(' ').skip(1).join(' ');
    _phoneCtrl.text = user.phone;
  }

  Future<void> _refreshProfile() async {
    final provider = context.read<ProfileProvider>();
    final updated = await provider.loadCurrentUser();
    if (!mounted || !updated || _isEditing) return;
    _syncControllers(provider.profile);
  }

  @override
  void dispose() {
    _firstNameCtrl.dispose();
    _lastNameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  void _startEditing(UserProfile user) {
    _syncControllers(user);
    setState(() {
      _pendingAvatarBytes = null;
      _isEditing = true;
    });
  }

  Future<void> _saveProfileChanges(ProfileProvider provider) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await provider.updateCurrentUserProfile(
      firstName: _firstNameCtrl.text,
      lastName: _lastNameCtrl.text.trim().isNotEmpty
          ? _lastNameCtrl.text
          : null,
      phone: _phoneCtrl.text,
      profilePictureBytes: _pendingAvatarBytes,
    );
    if (!mounted || !ok) return;
    _syncControllers(provider.profile);
    setState(() {
      _pendingAvatarBytes = null;
      _isEditing = false;
    });
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Profile updated successfully'),
        backgroundColor: AppColors.accentGreenDark,
      ),
    );
  }

  Future<void> _pickProfilePhoto(
    BuildContext context,
    ProfileProvider provider,
  ) async {
    final user = provider.profile;
    final hasExisting = (user.avatarBytes?.isNotEmpty ?? false) ||
        (user.avatarUrl?.trim().isNotEmpty ?? false);
    final messenger = ScaffoldMessenger.of(context);
    final result = await showProfilePhotoPickerSheet(
      context,
      hasExistingPhoto: hasExisting,
    );
    if (result == null || !mounted) return;
    if (result.cleared) {
      provider.updateProfileImage(clear: true);
      setState(() => _pendingAvatarBytes = null);
      messenger.showSnackBar(
        const SnackBar(content: Text('Profile image removed')),
      );
    } else if (result.bytes != null) {
      if (_isEditing) {
        setState(() => _pendingAvatarBytes = result.bytes);
        provider.updateProfileImage(avatarBytes: result.bytes);
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Photo selected. Tap Save Changes to upload.'),
          ),
        );
      } else if (provider.hasTokens) {
        final ok = await provider.updateCurrentUserProfile(
          profilePictureBytes: result.bytes,
        );
        if (!mounted) return;
        if (ok) {
          messenger.showSnackBar(
            const SnackBar(
              content: Text('Profile image updated'),
              backgroundColor: AppColors.accentGreenDark,
            ),
          );
        }
      } else {
        provider.updateProfileImage(avatarBytes: result.bytes);
        messenger.showSnackBar(
          const SnackBar(content: Text('Profile image updated')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final leadProvider = context.watch<LeadProvider>();
    return Consumer<ProfileProvider>(
      builder: (context, provider, _) {
        final user = provider.profile;
        final hasPhoto = (user.avatarBytes?.isNotEmpty ?? false) ||
            (user.avatarUrl?.trim().isNotEmpty ?? false);

        return Scaffold(
          backgroundColor: const Color(0xFFF9FAFB),
          body: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                  child: Row(
                    children: [
                      _CircleIconButton(
                        tooltip: 'Back',
                        icon: Icons.arrow_back_rounded,
                        onTap: () => Navigator.of(context).pop(),
                      ),
                      const Expanded(
                        child: Text(
                          'My Profile',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 40),
                    ],
                  ),
                ),
                if (provider.isProfileLoading)
                  const LinearProgressIndicator(
                    minHeight: 2,
                    color: AppColors.navyBlue,
                    backgroundColor: AppColors.divider,
                  ),
                Expanded(
                  child: RefreshIndicator(
                    color: AppColors.navyBlue,
                    onRefresh: _refreshProfile,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
                      children: [
                        if (provider.profileError != null &&
                            provider.profileError!.isNotEmpty) ...[
                          _buildErrorBanner(provider.profileError!),
                          const SizedBox(height: 14),
                        ],
                        _buildCenteredHeader(user),
                        const SizedBox(height: 18),
                        _buildStatsStrip(
                          leadsCount: leadProvider.leads.length,
                          followUpsCount: leadProvider.followUps.length,
                          isActive: user.isActive,
                        ),
                        const SizedBox(height: 20),
                        _buildPrimaryActionRow(
                          context: context,
                          provider: provider,
                          user: user,
                        ),
                        if (user.pendingUpdate != null) ...[
                          const SizedBox(height: 16),
                          _buildPendingApprovalCard(user.pendingUpdate!),
                        ],
                        const SizedBox(height: 22),
                        if (_isEditing)
                          _buildEditProfileCard(
                            context: context,
                            provider: provider,
                            user: user,
                            hasPhoto: hasPhoto,
                          )
                        else ...[
                          const Text(
                            'My Details',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 10),
                          _buildMyDetailsCard(user),
                          const SizedBox(height: 18),
                          _buildTwoColumnFeatureCards(context, user),
                          const SizedBox(height: 22),
                          const Text(
                            'Workspace & Security',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 10),
                          _buildWorkspaceCard(context),
                        ],
                        const SizedBox(height: 18),
                        _buildSignOutButton(context),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCenteredHeader(UserProfile user) {
    return Column(
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.surface,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: ProfileAvatarView(
                bytes: user.avatarBytes,
                imageUrl: user.avatarUrl,
                radius: 44,
                borderColor: AppColors.divider,
              ),
            ),
            Positioned(
              right: 2,
              bottom: 2,
              child: Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: AppColors.navyBlue,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.surface, width: 2),
                ),
                child: const Icon(
                  Icons.verified_rounded,
                  size: 13,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          user.name,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: Color(0xFF111827),
            letterSpacing: -0.2,
          ),
        ),
      ],
    );
  }

  Widget _buildStatsStrip({
    required int leadsCount,
    required int followUpsCount,
    required bool isActive,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          Expanded(
            child: _StatColumn(
              value: '$leadsCount',
              label: 'Leads',
            ),
          ),
          Container(width: 1, height: 30, color: AppColors.border),
          Expanded(
            child: _StatColumn(
              value: '$followUpsCount',
              label: 'Follow-ups',
            ),
          ),
          Container(width: 1, height: 30, color: AppColors.border),
          Expanded(
            child: _StatColumn(
              value: isActive ? 'Active' : 'Inactive',
              label: 'Status',
              valueColor:
                  isActive ? AppColors.successText : AppColors.warningText,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrimaryActionRow({
    required BuildContext context,
    required ProfileProvider provider,
    required UserProfile user,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton(
        onPressed: provider.isProfileLoading
            ? null
            : () {
                if (_isEditing) {
                  setState(() {
                    _pendingAvatarBytes = null;
                    _isEditing = false;
                  });
                } else {
                  _startEditing(user);
                }
              },
        style: ElevatedButton.styleFrom(
          backgroundColor: _isEditing
              ? const Color(0xFFE2E8F0)
              : const Color(0xFF0F172A),
          foregroundColor: _isEditing ? AppColors.textPrimary : Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
        ),
        child: Text(
          _isEditing ? 'Cancel Edit' : 'Edit Profile',
          style: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _buildTwoColumnFeatureCards(BuildContext context, UserProfile user) {
    return Row(
      children: [
        Expanded(
          child: _QuickFeatureCard(
            icon: Icons.account_balance_wallet_rounded,
            title: 'My Plan',
            subtitle: user.planName,
            onTap: () {
              Navigator.of(context).pop();
              context
                  .read<NavigationProvider>()
                  .selectSection(AppSection.myPlan);
            },
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _QuickFeatureCard(
            icon: Icons.bar_chart_rounded,
            title: 'Payment',
            subtitle: 'Billing & Methods',
            onTap: () {
              Navigator.of(context).pop();
              context
                  .read<NavigationProvider>()
                  .selectSection(AppSection.payment);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildMyDetailsCard(UserProfile user) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          _DetailContactTile(
            icon: Icons.person_rounded,
            iconBg: const Color(0xFF0F172A).withValues(alpha: 0.08),
            iconColor: const Color(0xFF0F172A),
            label: 'Name',
            value: user.name,
            compact: true,
          ),
          const Divider(height: 1, color: AppColors.border),
          _DetailContactTile(
            icon: Icons.phone_rounded,
            iconBg: AppColors.successBg,
            iconColor: AppColors.accentGreenDark,
            label: 'Mobile Number',
            value: user.phone,
            compact: true,
          ),
          const Divider(height: 1, color: AppColors.border),
          _DetailContactTile(
            icon: Icons.email_rounded,
            iconBg: AppColors.primarySoft,
            iconColor: AppColors.royalBlue,
            label: 'Email',
            value: user.email,
            compact: true,
          ),
          const Divider(height: 1, color: AppColors.border),
          _DetailContactTile(
            icon: Icons.admin_panel_settings_rounded,
            iconBg: AppColors.navyBlue.withValues(alpha: 0.1),
            iconColor: AppColors.navyBlue,
            label: 'Role',
            value: user.role,
            compact: true,
          ),
        ],
      ),
    );
  }

  Widget _buildWorkspaceCard(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            _MinimalActionTile(
              icon: Icons.tune_rounded,
              title: 'Lead Settings',
              subtitle: 'Customize lead form fields',
              trailingLabel: 'Configure',
              onTap: () {
                Navigator.of(context).pop();
                context
                    .read<NavigationProvider>()
                    .selectSection(AppSection.leadSettings);
              },
            ),
            const Divider(height: 1, color: AppColors.divider),
            _MinimalActionTile(
              icon: Icons.lock_rounded,
              title: 'Change Password',
              subtitle: 'Update your sign-in password',
              trailingLabel: 'Security',
              onTap: () => ChangePasswordScreen.show(context),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEditProfileCard({
    required BuildContext context,
    required ProfileProvider provider,
    required UserProfile user,
    required bool hasPhoto,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Edit Profile Details',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Update your name, phone number, or profile picture.',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.divider),
              ),
              child: Row(
                children: [
                  ProfileAvatarView(
                    bytes: _pendingAvatarBytes ?? user.avatarBytes,
                    imageUrl: user.avatarUrl,
                    radius: 26,
                    borderColor: AppColors.border,
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: OutlinedButton.icon(
                      onPressed: provider.isProfileLoading
                          ? null
                          : () => _pickProfilePhoto(context, provider),
                      icon: const Icon(
                        Icons.photo_camera_outlined,
                        size: 16,
                      ),
                      label: Text(
                        hasPhoto ? 'Change Picture' : 'Select Picture',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF0F172A),
                        backgroundColor: AppColors.surface,
                        side: const BorderSide(color: AppColors.border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _firstNameCtrl,
              textInputAction: TextInputAction.next,
              decoration: _inputDecoration(
                label: 'First Name *',
                hint: 'Enter first name',
                icon: Icons.person_outline_rounded,
              ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'First name is required'
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _lastNameCtrl,
              textInputAction: TextInputAction.next,
              decoration: _inputDecoration(
                label: 'Last Name',
                hint: 'Enter last name',
                icon: Icons.badge_outlined,
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.done,
              decoration: _inputDecoration(
                label: 'Phone *',
                hint: 'Enter phone number',
                icon: Icons.phone_outlined,
              ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Phone number is required'
                  : null,
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: provider.isProfileLoading
                    ? null
                    : () => _saveProfileChanges(provider),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F172A),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(28),
                  ),
                ),
                child: provider.isProfileLoading
                    ? const AppDotLoader.button()
                    : const Text(
                        'Save Changes',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorBanner(String message) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.danger.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.danger.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 18,
            color: AppColors.danger,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.danger,
              ),
            ),
          ),
          TextButton(
            onPressed: _refreshProfile,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(0, 30),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text(
              'Retry',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPendingApprovalCard(PendingProfileUpdate pending) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.warningBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.warningText.withValues(alpha: 0.4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.hourglass_top_rounded,
                size: 18,
                color: AppColors.warningText,
              ),
              SizedBox(width: 6),
              Text(
                'Pending TL Approval',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.warningText,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Requested changes: ${pending.name} • ${pending.email} • ${pending.department} (${pending.companyName})',
            style: const TextStyle(
              fontSize: 12.5,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSignOutButton(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: OutlinedButton.icon(
        onPressed: () {
          Navigator.of(context).pop();
          context
              .read<NavigationProvider>()
              .selectSection(AppSection.dashboard);
          context.read<ProfileProvider>().logout();
        },
        icon: const Icon(
          Icons.logout_rounded,
          size: 18,
          color: AppColors.danger,
        ),
        label: const Text(
          'Sign Out',
          style: TextStyle(
            fontSize: 14.5,
            color: AppColors.danger,
            fontWeight: FontWeight.w700,
          ),
        ),
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColors.surface,
          side: BorderSide(
            color: AppColors.danger.withValues(alpha: 0.35),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String label,
    required String hint,
    required IconData icon,
    bool isDisabled = false,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon, size: 19, color: AppColors.textMuted),
      filled: true,
      fillColor: isDisabled ? AppColors.divider : const Color(0xFFF8FAFC),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFF0F172A), width: 1.4),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  const _CircleIconButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          width: 38,
          height: 38,
          decoration: const BoxDecoration(
            color: Color(0xFFF1F5F9),
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            size: 19,
            color: const Color(0xFF1E293B),
          ),
        ),
      ),
    );
  }
}

class _StatColumn extends StatelessWidget {
  const _StatColumn({
    required this.value,
    required this.label,
    this.valueColor,
  });

  final String value;
  final String label;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: valueColor ?? const Color(0xFF111827),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
            color: AppColors.textMuted,
          ),
        ),
      ],
    );
  }
}

class _QuickFeatureCard extends StatelessWidget {
  const _QuickFeatureCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: const BoxDecoration(
                  color: Color(0xFFF1F5F9),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: 17,
                  color: const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF111827),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailContactTile extends StatelessWidget {
  const _DetailContactTile({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.label,
    required this.value,
    this.compact = false,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String label;
  final String value;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: compact ? 8 : 2),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 17, color: iconColor),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF111827),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MinimalActionTile extends StatelessWidget {
  const _MinimalActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.trailingLabel,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String trailingLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Icon(
          icon,
          size: 18,
          color: const Color(0xFF1E293B),
        ),
      ),
      title: Text(
        title,
        style: const TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          color: Color(0xFF111827),
        ),
      ),
      subtitle: Text(
        subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 12,
          color: AppColors.textMuted,
        ),
      ),
      trailing: Text(
        trailingLabel,
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: AppColors.textMuted,
        ),
      ),
      onTap: onTap,
    );
  }
}
