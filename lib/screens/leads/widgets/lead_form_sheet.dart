import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/widgets/app_dot_loader.dart';
import '../../../models/lead_form_field_model.dart';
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
  final Map<String, TextEditingController> _customCtrls = {};
  late String _status;
  late String _leadLevel;
  DateTime? _nextFollowUpDate;
  TimeOfDay _nextFollowUpTime = const TimeOfDay(hour: 10, minute: 0);

  bool _isScanning = false;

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
    final customFields = context.read<LeadProvider>().activeFormFields;
    for (final field in customFields) {
      _customCtrls[field.id] = TextEditingController(
        text: lead?.customFieldValues[field.id] ?? '',
      );
    }
    _status = lead?.status ?? 'New';
    _leadLevel = lead?.leadLevel ?? 'Medium';
    _nextFollowUpDate = lead?.nextFollowUpAt;
    if (lead?.nextFollowUpAt != null) {
      _nextFollowUpTime = TimeOfDay.fromDateTime(lead!.nextFollowUpAt!);
    }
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
    for (final ctrl in _customCtrls.values) {
      ctrl.dispose();
    }
    super.dispose();
  }

  TextEditingController _controllerForCustomField(LeadFormFieldModel field) {
    return _customCtrls.putIfAbsent(
      field.id,
      () => TextEditingController(
        text: widget.lead?.customFieldValues[field.id] ?? '',
      ),
    );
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
      setState(() {
        _nextFollowUpDate = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _nextFollowUpTime.hour,
          _nextFollowUpTime.minute,
        );
      });
    }
  }

  Future<void> _pickNextFollowUpTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _nextFollowUpTime,
    );
    if (picked != null && mounted) {
      setState(() {
        _nextFollowUpTime = picked;
        if (_nextFollowUpDate != null) {
          _nextFollowUpDate = DateTime(
            _nextFollowUpDate!.year,
            _nextFollowUpDate!.month,
            _nextFollowUpDate!.day,
            picked.hour,
            picked.minute,
          );
        }
      });
    }
  }

  String _formatTimeOfDay(TimeOfDay time) {
    final hour12 = time.hour % 12 == 0 ? 12 : time.hour % 12;
    final min = time.minute.toString().padLeft(2, '0');
    final period = time.hour >= 12 ? 'PM' : 'AM';
    return '$hour12:$min $period';
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final leadProvider = context.read<LeadProvider>();
    final dashboardProvider = context.read<DashboardProvider>();
    final userName = context.read<ProfileProvider>().profile.name;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    final customValues = Map<String, String>.from(
      widget.lead?.customFieldValues ?? const {},
    );
    for (final field in leadProvider.activeFormFields) {
      final val = _customCtrls[field.id]?.text.trim() ?? '';
      if (val.isEmpty) {
        customValues.remove(field.id);
      } else {
        customValues[field.id] = val;
      }
    }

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
          customFieldValues: Map<String, String>.unmodifiable(customValues),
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
        customFieldValues: Map<String, String>.unmodifiable(customValues),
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

  Future<void> _onScanVisitingCard() async {
    final profileProvider = context.read<ProfileProvider>();
    final leadProvider = context.read<LeadProvider>();
    final messenger = ScaffoldMessenger.of(context);

    if (!profileProvider.hasTokens) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Please sign in with an account to scan visiting cards.'),
        ),
      );
      return;
    }

    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Capture with Camera'),
              onTap: () => Navigator.of(sheetCtx).pop(ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from Gallery'),
              onTap: () => Navigator.of(sheetCtx).pop(ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;

    final picked = await ImagePicker().pickImage(
      source: source,
      imageQuality: 85,
    );
    if (picked == null || !mounted) return;

    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    if (bytes.length > 5 * 1024 * 1024) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Image exceeds the 5 MB limit.'),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }

    setState(() => _isScanning = true);
    final result = await leadProvider.scanBusinessCard(
      imageBytes: bytes,
      filename: picked.name.isNotEmpty ? picked.name : 'business_card.jpg',
    );
    if (!mounted) return;
    setState(() => _isScanning = false);

    if (result == null) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(leadProvider.leadsError ?? 'Failed to scan card.'),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }

    setState(() {
      if (result.companyName != null) _companyCtrl.text = result.companyName!;
      if (result.name != null) _contactCtrl.text = result.name!;
      if (result.phone != null) _phoneCtrl.text = result.phone!;
      if (result.email != null) _emailCtrl.text = result.email!;
    });

    final warningText = result.warnings.isNotEmpty
        ? ' (${result.warnings.first})'
        : '';
    messenger.showSnackBar(
      SnackBar(
        content: Text('Card scanned and fields auto-filled$warningText'),
        backgroundColor: AppColors.accentGreenDark,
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
                          onPressed: _isScanning ? null : _onScanVisitingCard,
                          icon: _isScanning
                              ? const AppDotLoader.button(
                                  color: AppColors.primary,
                                  dotSize: 4,
                                  spacing: 3,
                                )
                              : const Icon(
                                  Icons.document_scanner_outlined,
                                  size: 16,
                                ),
                          label: Text(
                            _isScanning ? 'Scanning...' : 'Scan visiting card',
                            style: const TextStyle(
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
                  const _FieldLabel('Next Follow-up Date & Time'),
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: InkWell(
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
                                        ? DateRangeBar.formatShort(
                                            _nextFollowUpDate!,
                                          )
                                        : 'Select next follow-up date',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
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
                                    onTap: () => setState(
                                      () => _nextFollowUpDate = null,
                                    ),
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
                      ),
                      if (_nextFollowUpDate != null) ...[
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 2,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: _pickNextFollowUpTime,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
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
                                    Icons.access_time_rounded,
                                    size: 16,
                                    color: AppColors.primary,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      _formatTimeOfDay(_nextFollowUpTime),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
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
                  if (provider.activeFormFields.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    ..._buildDynamicFieldSections(provider.activeFormFields),
                  ],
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
                          ? const AppDotLoader.button()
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

  List<Widget> _buildDynamicFieldSections(List<LeadFormFieldModel> fields) {
    final grouped = <String, List<LeadFormFieldModel>>{};
    for (final field in fields) {
      final key = field.normalizedGroupName;
      grouped.putIfAbsent(key, () => []).add(field);
    }

    final widgets = <Widget>[];
    for (final entry in grouped.entries) {
      final groupTitle =
          entry.key.isEmpty ? 'Additional Fields' : entry.key;
      widgets.add(
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                groupTitle,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 10),
              for (var i = 0; i < entry.value.length; i++) ...[
                _buildDynamicFieldInput(entry.value[i]),
                if (i < entry.value.length - 1) const SizedBox(height: 12),
              ],
            ],
          ),
        ),
      );
    }
    return widgets;
  }

  Widget _buildDynamicFieldInput(LeadFormFieldModel field) {
    final ctrl = _controllerForCustomField(field);

    if (field.answerType == LeadFieldAnswerType.select &&
        field.options.isNotEmpty) {
      final validValues = field.options.map((o) => o.value).toSet();
      final currentVal =
          validValues.contains(ctrl.text) ? ctrl.text : null;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _FieldLabel(field.name, isRequired: field.isRequired),
          DropdownButtonFormField<String>(
            initialValue: currentVal,
            decoration: _inputDecoration('Select ${field.name}'),
            items: field.options
                .map(
                  (opt) => DropdownMenuItem<String>(
                    value: opt.value,
                    child: Text(opt.label),
                  ),
                )
                .toList(),
            onChanged: (value) {
              ctrl.text = value ?? '';
            },
            validator: (value) {
              if (field.isRequired && (value == null || value.trim().isEmpty)) {
                return '${field.name} is required';
              }
              return null;
            },
          ),
        ],
      );
    }

    if (field.answerType == LeadFieldAnswerType.date) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _FieldLabel(field.name, isRequired: field.isRequired),
          FormField<String>(
            initialValue: ctrl.text,
            validator: (value) {
              if (field.isRequired && (value == null || value.trim().isEmpty)) {
                return '${field.name} is required';
              }
              return null;
            },
            builder: (formState) {
              final hasValue = ctrl.text.trim().isNotEmpty;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: DateTime.now(),
                        firstDate: DateTime(2000),
                        lastDate: DateTime(2050),
                      );
                      if (picked != null && mounted) {
                        final formatted = DateRangeBar.formatShort(picked);
                        ctrl.text = formatted;
                        formState.didChange(formatted);
                        setState(() {});
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: formState.hasError
                              ? AppColors.danger
                              : AppColors.border,
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.calendar_today_outlined,
                            size: 16,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              hasValue ? ctrl.text : 'Select ${field.name}',
                              style: TextStyle(
                                fontSize: 13,
                                color: hasValue
                                    ? AppColors.textPrimary
                                    : AppColors.textMuted,
                                fontWeight: hasValue
                                    ? FontWeight.w500
                                    : FontWeight.w400,
                              ),
                            ),
                          ),
                          if (hasValue)
                            InkWell(
                              onTap: () {
                                ctrl.clear();
                                formState.didChange('');
                                setState(() {});
                              },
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
                  if (formState.hasError)
                    Padding(
                      padding: const EdgeInsets.only(left: 12, top: 6),
                      child: Text(
                        formState.errorText!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.danger,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      );
    }

    final keyboardType = switch (field.answerType) {
      LeadFieldAnswerType.number =>
        const TextInputType.numberWithOptions(decimal: true),
      LeadFieldAnswerType.email => TextInputType.emailAddress,
      LeadFieldAnswerType.phone => TextInputType.phone,
      LeadFieldAnswerType.longText => TextInputType.multiline,
      LeadFieldAnswerType.text ||
      LeadFieldAnswerType.date ||
      LeadFieldAnswerType.select =>
        TextInputType.text,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _FieldLabel(field.name, isRequired: field.isRequired),
        TextFormField(
          controller: ctrl,
          keyboardType: keyboardType,
          maxLines: field.answerType == LeadFieldAnswerType.longText ? 3 : 1,
          textInputAction: TextInputAction.next,
          decoration: _inputDecoration('Enter ${field.name}'),
          validator: (value) => _validateCustomField(field, value),
        ),
      ],
    );
  }

  String? _validateCustomField(LeadFormFieldModel field, String? value) {
    final trimmed = (value ?? '').trim();
    if (field.isRequired && trimmed.isEmpty) {
      return '${field.name} is required';
    }
    if (trimmed.isEmpty) return null;

    switch (field.answerType) {
      case LeadFieldAnswerType.number:
        if (num.tryParse(trimmed) == null) {
          return 'Enter a valid number for ${field.name}';
        }
        return null;
      case LeadFieldAnswerType.email:
        if (!trimmed.contains('@') || !trimmed.contains('.')) {
          return 'Enter a valid email address';
        }
        return null;
      case LeadFieldAnswerType.text:
      case LeadFieldAnswerType.longText:
      case LeadFieldAnswerType.phone:
      case LeadFieldAnswerType.date:
      case LeadFieldAnswerType.select:
        return null;
    }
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
