import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/widgets/app_dot_loader.dart';
import '../../../core/widgets/profile_image_picker.dart';
import '../../../models/employee_model.dart';
import '../../../providers/employee_provider.dart';
import '../../../providers/lead_provider.dart';
import 'reassign_tasks_dialog.dart';

/// Complete dialog form for Adding or Editing an Employee, including photo upload.
class EmployeeFormSheet extends StatefulWidget {
  const EmployeeFormSheet({super.key, this.employee});

  final EmployeeModel? employee;

  static Future<void> show(
    BuildContext context, {
    EmployeeModel? employee,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => EmployeeFormSheet(employee: employee),
    );
  }

  @override
  State<EmployeeFormSheet> createState() => _EmployeeFormSheetState();
}

class _EmployeeFormSheetState extends State<EmployeeFormSheet> {
  static const _roles = [
    'Sales Executive',
    'Senior Executive',
    'Team Lead',
    'Manager',
    'Operations',
    'Admin',
    'Employee',
  ];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _firstNameCtrl;
  late final TextEditingController _lastNameCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _passwordCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _departmentCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _avatarUrlCtrl;
  late String _role;
  late bool _isActive;
  bool _obscurePassword = true;
  Uint8List? _avatarBytes;
  bool _avatarCleared = false;
  String? _submitError;

  bool get _isEdit => widget.employee != null;

  @override
  void initState() {
    super.initState();
    final emp = widget.employee;
    _firstNameCtrl = TextEditingController(text: emp?.firstName ?? '');
    _lastNameCtrl = TextEditingController(text: emp?.lastName ?? '');
    _emailCtrl = TextEditingController(text: emp?.email ?? '');
    _passwordCtrl = TextEditingController();
    _phoneCtrl = TextEditingController(text: emp?.phone ?? '');
    _departmentCtrl = TextEditingController(text: emp?.department ?? '');
    _addressCtrl = TextEditingController(text: emp?.address ?? '');
    _avatarUrlCtrl = TextEditingController(text: emp?.avatarUrl ?? '');
    _role = (emp != null && _roles.contains(emp.role))
        ? emp.role
        : 'Sales Executive';
    _isActive = emp?.isActive ?? true;
    _avatarBytes = emp?.avatarBytes;
  }

  @override
  void dispose() {
    _firstNameCtrl.dispose();
    _lastNameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _phoneCtrl.dispose();
    _departmentCtrl.dispose();
    _addressCtrl.dispose();
    _avatarUrlCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final hasPhoto = (_avatarBytes?.isNotEmpty ?? false) ||
        _avatarUrlCtrl.text.trim().isNotEmpty;
    final result = await showProfilePhotoPickerSheet(
      context,
      hasExistingPhoto: hasPhoto,
    );
    if (result == null || !mounted) return;
    setState(() {
      if (result.cleared) {
        _avatarBytes = null;
        _avatarUrlCtrl.clear();
        _avatarCleared = true;
      } else if (result.bytes != null) {
        _avatarBytes = result.bytes;
        _avatarCleared = false;
      }
    });
  }

  String get _initials {
    final f = _firstNameCtrl.text.trim();
    final l = _lastNameCtrl.text.trim();
    final fi = f.isNotEmpty ? f[0].toUpperCase() : '';
    final li = l.isNotEmpty ? l[0].toUpperCase() : '';
    return '$fi$li'.trim();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _submitError = null);
    final provider = context.read<EmployeeProvider>();
    final leadProvider = context.read<LeadProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    final cleanUrl = _avatarUrlCtrl.text.trim();
    final cleanDept = _departmentCtrl.text.trim();
    final cleanAddress = _addressCtrl.text.trim();

    final bool success;
    if (_isEdit) {
      final wasDeactivated = widget.employee!.isActive && !_isActive;
      final counts = wasDeactivated
          ? countEmployeeTasks(leadProvider, widget.employee!.fullName)
          : (leadsCount: 0, followUpsCount: 0);
      final needsHandover =
          wasDeactivated && (counts.leadsCount > 0 || counts.followUpsCount > 0);

      final updatedModel = widget.employee!.copyWith(
        firstName: _firstNameCtrl.text.trim(),
        lastName: _lastNameCtrl.text.trim(),
        email: _emailCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        role: _role,
        department: cleanDept.isEmpty ? null : cleanDept,
        address: cleanAddress.isEmpty ? null : cleanAddress,
        avatarUrl: cleanUrl.isEmpty ? null : cleanUrl,
        avatarBytes: _avatarBytes,
        clearAvatar: _avatarCleared && cleanUrl.isEmpty && _avatarBytes == null,
        isActive: needsHandover ? true : _isActive,
      );
      success = await provider.updateEmployee(updatedModel);

      if (!mounted) return;
      if (success && needsHandover) {
        navigator.pop();
        await ReassignTasksDialog.show(
          context,
          employee: updatedModel,
          leadsCount: counts.leadsCount,
          followUpsCount: counts.followUpsCount,
          markInactiveAfterShare: true,
        );
        return;
      }
    } else {
      success = await provider.addEmployee(
        firstName: _firstNameCtrl.text,
        lastName: _lastNameCtrl.text,
        email: _emailCtrl.text,
        password: _passwordCtrl.text,
        phone: _phoneCtrl.text,
        role: _role,
        department: cleanDept.isEmpty ? null : cleanDept,
        address: cleanAddress.isEmpty ? null : cleanAddress,
        avatarUrl: cleanUrl.isEmpty ? null : cleanUrl,
        avatarBytes: _avatarBytes,
        isActive: _isActive,
      );
    }

    if (!mounted) return;
    if (success) {
      navigator.pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            _isEdit ? 'Employee updated' : 'Employee added successfully',
          ),
        ),
      );
    } else {
      setState(
        () => _submitError =
            provider.errorMessage ?? 'Failed to save employee. Please try again.',
      );
    }
  }

  Future<void> _deleteSingle() async {
    final emp = widget.employee;
    if (emp == null) return;
    final provider = context.read<EmployeeProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Employee'),
        content: Text('Are you sure you want to delete ${emp.fullName}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    final deleted = await provider.deleteSingle(emp.id);
    if (!mounted) return;
    if (deleted) {
      navigator.pop();
      messenger.showSnackBar(
        SnackBar(content: Text('${emp.fullName} deleted')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSaving = context.watch<EmployeeProvider>().isSaving;
    final hasPhoto = (_avatarBytes?.isNotEmpty ?? false) ||
        _avatarUrlCtrl.text.trim().isNotEmpty;

    return Dialog(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 460,
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _isEdit ? 'Edit Employee' : 'Add Employee',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      if (_isEdit)
                        IconButton(
                          tooltip: 'Delete Employee',
                          onPressed: isSaving ? null : _deleteSingle,
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            color: AppColors.danger,
                          ),
                        ),
                      IconButton(
                        tooltip: 'Close',
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: Column(
                      children: [
                        InkWell(
                          borderRadius: BorderRadius.circular(40),
                          onTap: _pickPhoto,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              ProfileAvatarView(
                                bytes: _avatarBytes,
                                imageUrl: _avatarUrlCtrl.text,
                                initials: _initials,
                                radius: 34,
                                borderColor: AppColors.primary.withValues(
                                  alpha: 0.28,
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
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: _pickPhoto,
                          icon: const Icon(Icons.upload_rounded, size: 16),
                          label: Text(
                            hasPhoto ? 'Change Photo' : 'Upload Photo',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primary,
                            side: const BorderSide(color: AppColors.border),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _firstNameCtrl,
                          textInputAction: TextInputAction.next,
                          onChanged: (_) => setState(() {}),
                          decoration: _inputDecoration('First name *'),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Required'
                              : null,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _lastNameCtrl,
                          textInputAction: TextInputAction.next,
                          onChanged: (_) => setState(() {}),
                          decoration: _inputDecoration('Last name *'),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Required'
                              : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    decoration: _inputDecoration('Email *'),
                    validator: (v) {
                      final value = v?.trim() ?? '';
                      if (value.isEmpty) return 'Email is required';
                      if (!value.contains('@')) return 'Enter a valid email';
                      return null;
                    },
                  ),
                  if (!_isEdit) ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _passwordCtrl,
                      obscureText: _obscurePassword,
                      textInputAction: TextInputAction.next,
                      decoration: _inputDecoration(
                        context.read<EmployeeProvider>().hasTokens
                            ? 'Password *'
                            : 'Password',
                      ).copyWith(
                        suffixIcon: IconButton(
                          tooltip: _obscurePassword
                              ? 'Show password'
                              : 'Hide password',
                          onPressed: () => setState(
                            () => _obscurePassword = !_obscurePassword,
                          ),
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 20,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                      validator: (v) {
                        final hasTokens =
                            context.read<EmployeeProvider>().hasTokens;
                        final value = v ?? '';
                        if (hasTokens && value.isEmpty) {
                          return 'Password is required';
                        }
                        if (value.isNotEmpty && value.length < 6) {
                          return 'Password must be at least 6 characters';
                        }
                        return null;
                      },
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.next,
                    decoration: _inputDecoration('Phone no.'),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _role,
                          isExpanded: true,
                          decoration: _inputDecoration('Role'),
                          items: _roles
                              .map(
                                (r) => DropdownMenuItem(
                                  value: r,
                                  child: Text(
                                    r,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (val) {
                            if (val != null) setState(() => _role = val);
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _departmentCtrl,
                          textInputAction: TextInputAction.next,
                          decoration: _inputDecoration('Department'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _addressCtrl,
                    maxLines: 2,
                    textInputAction: TextInputAction.next,
                    decoration: _inputDecoration('Address (optional)'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _avatarUrlCtrl,
                    keyboardType: TextInputType.url,
                    textInputAction: TextInputAction.done,
                    onChanged: (_) => setState(() {}),
                    decoration: _inputDecoration('Profile Image URL (optional)'),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Is active',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        Switch(
                          value: _isActive,
                          activeThumbColor: AppColors.accentGreen,
                          onChanged: (val) => setState(() => _isActive = val),
                        ),
                      ],
                    ),
                  ),
                  if (_submitError != null && _submitError!.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.danger.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: AppColors.danger.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        _submitError!,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.danger,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton(
                      onPressed: isSaving ? null : _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: isSaving
                          ? const AppDotLoader.button()
                          : Text(
                              _isEdit ? 'Save Changes' : 'Save Employee',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String label) {
    return InputDecoration(
      labelText: label,
      filled: true,
      fillColor: AppColors.background,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    );
  }
}
