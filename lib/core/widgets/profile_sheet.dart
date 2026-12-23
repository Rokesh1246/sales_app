import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/user_profile.dart';
import '../../providers/navigation_provider.dart';
import '../../providers/profile_provider.dart';
import '../../screens/auth/change_password_screen.dart';
import '../constants/app_colors.dart';
import '../constants/app_routes.dart';
import 'app_dot_loader.dart';
import 'profile_image_picker.dart';

/// Full-screen Profile page loading user details via `GET /auth/users/me/`,
/// updating `first_name`, `phone`, and `profile_picture` via
/// `PATCH /auth/users/me/` (`multipart/form-data`), Change Password, and Sign Out.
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
    return Consumer<ProfileProvider>(
      builder: (context, provider, _) {
        final user = provider.profile;
        final hasPhoto = (user.avatarBytes?.isNotEmpty ?? false) ||
            (user.avatarUrl?.trim().isNotEmpty ?? false);

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            backgroundColor: AppColors.surface,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            leading: IconButton(
              tooltip: 'Back',
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(
                Icons.arrow_back_rounded,
                color: AppColors.textPrimary,
              ),
            ),
            title: const Text(
              'My Profile',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            actions: [
              if (!_isEditing)
                TextButton.icon(
                  onPressed: () => _startEditing(user),
                  icon: const Icon(Icons.edit_outlined, size: 17),
                  label: const Text(
                    'Edit Profile',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                )
              else
                TextButton(
                  onPressed: provider.isProfileLoading
                      ? null
                      : () => setState(() {
                            _pendingAvatarBytes = null;
                            _isEditing = false;
                          }),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ),
            ],
          ),
          body: SafeArea(
            top: false,
            child: Column(
              children: [
                if (provider.isProfileLoading)
                  const LinearProgressIndicator(
                    minHeight: 2,
                    color: AppColors.primary,
                    backgroundColor: AppColors.primarySoft,
                  ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _refreshProfile,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                      children: [
                        if (provider.profileError != null &&
                            provider.profileError!.isNotEmpty) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.danger.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(12),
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
                                    provider.profileError!,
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
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                    minimumSize: const Size(0, 30),
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  child: const Text(
                                    'Retry',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(36),
                        onTap: () => _pickProfilePhoto(context, provider),
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            ProfileAvatarView(
                              bytes: user.avatarBytes,
                              imageUrl: user.avatarUrl,
                              radius: 32,
                              borderColor: AppColors.primary.withValues(
                                alpha: 0.25,
                              ),
                            ),
                            Positioned(
                              right: -2,
                              bottom: -2,
                              child: Container(
                                width: 24,
                                height: 24,
                                decoration: BoxDecoration(
                                  color: AppColors.primary,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AppColors.surface,
                                    width: 2,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.camera_alt_rounded,
                                  size: 12,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user.name,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${user.role} • ${user.email}',
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.successBg,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    user.planName,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.successText,
                                    ),
                                  ),
                                ),
                                InkWell(
                                  borderRadius: BorderRadius.circular(20),
                                  onTap: () =>
                                      _pickProfilePhoto(context, provider),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.primarySoft,
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.upload_rounded,
                                          size: 13,
                                          color: AppColors.primary,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          hasPhoto
                                              ? 'Change Photo'
                                              : 'Upload Photo',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (user.pendingUpdate != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.warningBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.warningText.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: const [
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
                          'Requested changes: ${user.pendingUpdate!.name} • ${user.pendingUpdate!.email} • ${user.pendingUpdate!.department} (${user.pendingUpdate!.companyName})',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                if (_isEditing)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Edit Profile Details',
                            style: TextStyle(
                              fontSize: 15.5,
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
                          Row(
                            children: [
                              ProfileAvatarView(
                                bytes: _pendingAvatarBytes ?? user.avatarBytes,
                                imageUrl: user.avatarUrl,
                                radius: 26,
                                borderColor: AppColors.primary.withValues(
                                  alpha: 0.25,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Flexible(
                                child: OutlinedButton.icon(
                                  onPressed: provider.isProfileLoading
                                      ? null
                                      : () => _pickProfilePhoto(
                                            context,
                                            provider,
                                          ),
                                  icon: const Icon(
                                    Icons.photo_camera_outlined,
                                    size: 16,
                                  ),
                                  label: Text(
                                    hasPhoto
                                        ? 'Change Picture'
                                        : 'Select Picture',
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.primary,
                                    side: const BorderSide(
                                      color: AppColors.border,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _firstNameCtrl,
                            textInputAction: TextInputAction.next,
                            decoration: _inputDecoration(
                              label: 'First Name *',
                              hint: 'Enter first name',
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
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Phone number is required'
                                : null,
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            height: 46,
                            child: ElevatedButton(
                              onPressed: provider.isProfileLoading
                                  ? null
                                  : () => _saveProfileChanges(provider),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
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
                  )
                else
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'My Details',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _ProfileInfoRow('Full Name', user.name),
                        if (user.firstName.isNotEmpty)
                          _ProfileInfoRow('First Name', user.firstName),
                        if (user.lastName.isNotEmpty)
                          _ProfileInfoRow('Last Name', user.lastName),
                        _ProfileInfoRow('Email', user.email),
                        _ProfileInfoRow('Mobile', user.phone),
                        _ProfileInfoRow('Role', user.role),
                        _ProfileInfoRow(
                          'Status',
                          user.isActive ? 'Active' : 'Inactive',
                        ),
                        if (user.groupNames.isNotEmpty)
                          _ProfileInfoRow(
                            'Groups',
                            user.groupNames.join(', '),
                          ),
                        if (user.client != null && user.client!.isNotEmpty)
                          _ProfileInfoRow('Client', user.client!),
                        _ProfileInfoRow('Department', user.department),
                        _ProfileInfoRow('Company', user.companyName),
                        _ProfileInfoRow('Plan', user.planName),
                      ],
                    ),
                  ),
                const SizedBox(height: 14),
                Material(
                  color: AppColors.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: const BorderSide(color: AppColors.border),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.assignment_outlined),
                        title: const Text('My Plan'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () {
                          Navigator.of(context).pop();
                          context
                              .read<NavigationProvider>()
                              .selectSection(AppSection.myPlan);
                        },
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.credit_card_outlined),
                        title: const Text('Payment'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () {
                          Navigator.of(context).pop();
                          context
                              .read<NavigationProvider>()
                              .selectSection(AppSection.payment);
                        },
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.settings_outlined),
                        title: const Text('Lead Settings'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () {
                          Navigator.of(context).pop();
                          context
                              .read<NavigationProvider>()
                              .selectSection(AppSection.leadSettings);
                        },
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.lock_outline_rounded),
                        title: const Text('Change Password'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => ChangePasswordScreen.show(context),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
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
                      color: AppColors.danger,
                    ),
                    label: const Text(
                      'Sign Out',
                      style: TextStyle(
                        fontSize: 15,
                        color: AppColors.danger,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: AppColors.surface,
                      side: BorderSide(
                        color: AppColors.danger.withValues(alpha: 0.45),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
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

  InputDecoration _inputDecoration({
    required String label,
    required String hint,
    bool isDisabled = false,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      filled: true,
      fillColor: isDisabled ? AppColors.background : AppColors.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    );
  }
}

class _ProfileInfoRow extends StatelessWidget {
  const _ProfileInfoRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textMuted,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
