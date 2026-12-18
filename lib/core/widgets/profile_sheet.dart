import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/user_profile.dart';
import '../../providers/navigation_provider.dart';
import '../../providers/notification_provider.dart';
import '../../providers/profile_provider.dart';
import '../constants/app_colors.dart';
import '../constants/app_routes.dart';
import 'profile_image_picker.dart';

/// Full-screen Profile page displaying user details, read-only disabled mobile field
/// in edit mode, TL approval submission for balance profile updates, and Sign Out.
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
  late final TextEditingController _nameCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _departmentCtrl;
  late final TextEditingController _companyCtrl;

  @override
  void initState() {
    super.initState();
    final user = context.read<ProfileProvider>().profile;
    _nameCtrl = TextEditingController(text: user.name);
    _emailCtrl = TextEditingController(text: user.email);
    _phoneCtrl = TextEditingController(text: user.phone);
    _departmentCtrl = TextEditingController(text: user.department);
    _companyCtrl = TextEditingController(text: user.companyName);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _departmentCtrl.dispose();
    _companyCtrl.dispose();
    super.dispose();
  }

  void _startEditing(UserProfile user) {
    _nameCtrl.text = user.pendingUpdate?.name ?? user.name;
    _emailCtrl.text = user.pendingUpdate?.email ?? user.email;
    _phoneCtrl.text = user.phone;
    _departmentCtrl.text = user.pendingUpdate?.department ?? user.department;
    _companyCtrl.text = user.pendingUpdate?.companyName ?? user.companyName;
    setState(() => _isEditing = true);
  }

  Future<void> _submitForTlApproval(ProfileProvider provider) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final notificationProvider = context.read<NotificationProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await provider.submitProfileUpdateForTlApproval(
      name: _nameCtrl.text,
      email: _emailCtrl.text,
      department: _departmentCtrl.text,
      companyName: _companyCtrl.text,
    );
    if (!mounted || !ok) return;
    await notificationProvider.loadNotifications();
    if (!mounted) return;
    setState(() => _isEditing = false);
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Profile update submitted for TL approval'),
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
    final result = await showProfilePhotoPickerSheet(
      context,
      hasExistingPhoto: hasExisting,
    );
    if (result == null || !context.mounted) return;
    if (result.cleared) {
      provider.updateProfileImage(clear: true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile image removed')),
      );
    } else if (result.bytes != null) {
      provider.updateProfileImage(avatarBytes: result.bytes);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile image updated')),
      );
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
                  onPressed: () => setState(() => _isEditing = false),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ),
            ],
          ),
          body: SafeArea(
            top: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
              children: [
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
                            'Mobile number is locked. Other updates will be sent for TL approval.',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _phoneCtrl,
                            enabled: false,
                            readOnly: true,
                            decoration: _inputDecoration(
                              label: 'Mobile Number (Locked)',
                              hint: 'Mobile number',
                              isDisabled: true,
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _nameCtrl,
                            decoration: _inputDecoration(
                              label: 'Full Name *',
                              hint: 'Enter full name',
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Name is required'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _emailCtrl,
                            keyboardType: TextInputType.emailAddress,
                            decoration: _inputDecoration(
                              label: 'Email *',
                              hint: 'Enter email address',
                            ),
                            validator: (v) {
                              final t = (v ?? '').trim();
                              if (t.isEmpty) return 'Email is required';
                              if (!t.contains('@')) return 'Enter valid email';
                              return null;
                            },
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _departmentCtrl,
                            decoration: _inputDecoration(
                              label: 'Department',
                              hint: 'Enter department',
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _companyCtrl,
                            decoration: _inputDecoration(
                              label: 'Company Name',
                              hint: 'Enter company name',
                            ),
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            height: 46,
                            child: ElevatedButton.icon(
                              onPressed: provider.isLoading
                                  ? null
                                  : () => _submitForTlApproval(provider),
                              icon: const Icon(Icons.send_rounded, size: 17),
                              label: const Text(
                                'Submit for TL Approval',
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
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
                        _ProfileInfoRow('Email', user.email),
                        _ProfileInfoRow('Mobile', user.phone),
                        _ProfileInfoRow('Role', user.role),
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
