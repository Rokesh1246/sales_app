import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../models/lead_model.dart';
import '../../../providers/dashboard_provider.dart';
import '../../../providers/lead_provider.dart';
import '../../../providers/profile_provider.dart';
import '../../dashboard/widgets/date_range_bar.dart';

/// Centered dialog form matching the "Add lead" dialog in the uploaded screenshot,
/// extended with Lead Level (High / Medium / Low), Next Follow-up Date, and Notes.
class LeadFormSheet extends StatefulWidget {
  const LeadFormSheet({super.key, this.lead});

  final LeadModel? lead;

  static Future<void> show(BuildContext context, {LeadModel? lead}) {
    return showDialog<void>(
      context: context,
      builder: (_) => LeadFormSheet(lead: lead),
    );
  }

  @override
  State<LeadFormSheet> createState() => _LeadFormSheetState();
}

class _LeadFormSheetState extends State<LeadFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _companyCtrl;
  late final TextEditingController _contactCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _remarksCtrl;
  late final TextEditingController _followUpNotesCtrl;
  late String _status;
  late String _leadLevel;
  DateTime? _nextFollowUpDate;

  bool get _isEdit => widget.lead != null;

  @override
  void initState() {
    super.initState();
    final lead = widget.lead;
    _companyCtrl = TextEditingController(text: lead?.companyName ?? '');
    _contactCtrl = TextEditingController(text: lead?.name ?? '');
    _emailCtrl = TextEditingController(text: lead?.email ?? '');
    _phoneCtrl = TextEditingController(text: lead?.phone ?? '');
    _addressCtrl = TextEditingController(text: lead?.address ?? '');
    _remarksCtrl = TextEditingController(text: lead?.notes ?? '');
    _followUpNotesCtrl = TextEditingController(
      text: lead?.followUpNotes ?? '',
    );
    _status = lead?.status ?? 'New';
    _leadLevel = lead?.leadLevel ?? 'Medium';
    _nextFollowUpDate = lead?.nextFollowUpAt;
  }

  @override
  void dispose() {
    _companyCtrl.dispose();
    _contactCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _remarksCtrl.dispose();
    _followUpNotesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickNextFollowUpDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _nextFollowUpDate ?? now,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null && mounted) {
      setState(() => _nextFollowUpDate = picked);
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final leadProvider = context.read<LeadProvider>();
    final dashboardProvider = context.read<DashboardProvider>();
    final userName = context.read<ProfileProvider>().profile.name;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    final bool ok;
    if (_isEdit) {
      ok = await leadProvider.updateLead(
        widget.lead!.copyWith(
          companyName: _companyCtrl.text.trim(),
          name: _contactCtrl.text.trim(),
          email: _emailCtrl.text.trim().isEmpty ? null : _emailCtrl.text.trim(),
          phone: _phoneCtrl.text.trim(),
          address: _addressCtrl.text.trim().isEmpty
              ? null
              : _addressCtrl.text.trim(),
          notes: _remarksCtrl.text.trim().isEmpty
              ? null
              : _remarksCtrl.text.trim(),
          leadLevel: _leadLevel,
          nextFollowUpAt: _nextFollowUpDate,
          clearNextFollowUpAt: _nextFollowUpDate == null,
          followUpNotes: _followUpNotesCtrl.text.trim().isEmpty
              ? null
              : _followUpNotesCtrl.text.trim(),
          status: _status,
        ),
      );
    } else {
      ok = await leadProvider.addLead(
        companyName: _companyCtrl.text,
        contactName: _contactCtrl.text,
        phone: _phoneCtrl.text,
        email: _emailCtrl.text,
        address: _addressCtrl.text,
        remarks: _remarksCtrl.text,
        leadLevel: _leadLevel,
        nextFollowUpAt: _nextFollowUpDate,
        followUpNotes: _followUpNotesCtrl.text,
        status: _status,
        assignedTo: userName,
      );
    }

    if (!mounted) return;
    if (ok) {
      await dashboardProvider.loadDashboard();
      if (!mounted) return;
      navigator.pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text(_isEdit ? 'Lead updated' : 'Lead added successfully'),
        ),
      );
    }
  }

  void _onScanVisitingCard() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Visiting card camera scanner ready to connect with OCR plugin.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<LeadProvider>();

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
                          _isEdit ? 'Edit lead' : 'Add lead',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  if (!_isEdit) ...[
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 10,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _onScanVisitingCard,
                          icon: const Icon(
                            Icons.document_scanner_outlined,
                            size: 16,
                          ),
                          label: const Text(
                            'Scan visiting card',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.textPrimary,
                            side: const BorderSide(color: AppColors.border),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                        const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.photo_camera_outlined,
                              size: 14,
                              color: AppColors.textMuted,
                            ),
                            SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                'Use a flat card, good light, and fill the frame.',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 14),
                  const _FieldLabel('Company name', isRequired: true),
                  TextFormField(
                    controller: _companyCtrl,
                    textInputAction: TextInputAction.next,
                    decoration: _inputDecoration('Enter company name'),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Company name is required'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  const _FieldLabel('Contact name', isRequired: true),
                  TextFormField(
                    controller: _contactCtrl,
                    textInputAction: TextInputAction.next,
                    decoration: _inputDecoration('Enter contact name'),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Contact name is required'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  const _FieldLabel('Email'),
                  TextFormField(
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    decoration: _inputDecoration('Enter email address'),
                  ),
                  const SizedBox(height: 12),
                  const _FieldLabel('Phone', isRequired: true),
                  TextFormField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.next,
                    decoration: _inputDecoration('Enter phone number'),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Phone number is required'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  const _FieldLabel('Lead Level', isRequired: true),
                  Row(
                    children: provider.leadLevels.map((level) {
                      final isSelected = _leadLevel == level;
                      final (bg, fg) = _levelColors(level);
                      return Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(
                            right: level != provider.leadLevels.last ? 8 : 0,
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => setState(() => _leadLevel = level),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: isSelected ? bg : AppColors.background,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: isSelected ? fg : AppColors.border,
                                  width: isSelected ? 1.5 : 1,
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  level,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: isSelected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: isSelected
                                        ? fg
                                        : AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  const _FieldLabel('Address'),
                  TextFormField(
                    controller: _addressCtrl,
                    maxLines: 2,
                    textInputAction: TextInputAction.next,
                    decoration: _inputDecoration('Enter address'),
                  ),
                  const SizedBox(height: 12),
                  const _FieldLabel('Remarks'),
                  TextFormField(
                    controller: _remarksCtrl,
                    maxLines: 2,
                    textInputAction: TextInputAction.next,
                    decoration: _inputDecoration('Enter remarks'),
                  ),
                  const SizedBox(height: 12),
                  const _FieldLabel('Next Follow-up Date'),
                  InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: _pickNextFollowUpDate,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.event_available_outlined,
                            size: 18,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _nextFollowUpDate != null
                                  ? DateRangeBar.formatShort(_nextFollowUpDate!)
                                  : 'Select next follow-up date',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: _nextFollowUpDate != null
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                                color: _nextFollowUpDate != null
                                    ? AppColors.textPrimary
                                    : AppColors.textMuted,
                              ),
                            ),
                          ),
                          if (_nextFollowUpDate != null)
                            InkWell(
                              onTap: () =>
                                  setState(() => _nextFollowUpDate = null),
                              child: const Icon(
                                Icons.close_rounded,
                                size: 17,
                                color: AppColors.textMuted,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const _FieldLabel('Follow-up Notes'),
                  TextFormField(
                    controller: _followUpNotesCtrl,
                    maxLines: 2,
                    textInputAction: TextInputAction.done,
                    decoration: _inputDecoration('Enter follow-up notes'),
                  ),
                  const SizedBox(height: 12),
                  const _FieldLabel('Status'),
                  DropdownButtonFormField<String>(
                    initialValue: provider.leadStatuses.contains(_status)
                        ? _status
                        : provider.leadStatuses.first,
                    decoration: _inputDecoration('Select status'),
                    items: provider.leadStatuses
                        .map(
                          (status) => DropdownMenuItem(
                            value: status,
                            child: Text(status),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _status = value);
                      }
                    },
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton(
                      onPressed: provider.isSaving ? null : _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: provider.isSaving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              _isEdit ? 'Save Changes' : 'Save Lead',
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

  (Color, Color) _levelColors(String level) {
    switch (level.toLowerCase()) {
      case 'high':
        return (
          AppColors.danger.withValues(alpha: 0.12),
          AppColors.danger,
        );
      case 'low':
        return (AppColors.successBg, AppColors.successText);
      default:
        return (AppColors.warningBg, AppColors.warningText);
    }
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 13, color: AppColors.textMuted),
      filled: true,
      fillColor: AppColors.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text, {this.isRequired = false});

  final String text;
  final bool isRequired;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text.rich(
        TextSpan(
          children: [
            if (isRequired)
              const TextSpan(
                text: '* ',
                style: TextStyle(
                  color: AppColors.danger,
                  fontWeight: FontWeight.w700,
                ),
              ),
            TextSpan(
              text: text,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
