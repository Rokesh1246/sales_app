import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/widgets/app_dot_loader.dart';
import '../../../models/lead_draft_model.dart';
import '../../../models/lead_form_field_model.dart';
import '../../../models/lead_model.dart';
import '../../../providers/dashboard_provider.dart';
import '../../../providers/lead_provider.dart';
import '../../../providers/profile_provider.dart';
import '../../../services/location_service.dart';
import '../../dashboard/widgets/date_range_bar.dart';

/// Centered dialog form matching the "Add lead" dialog in the uploaded screenshot,
/// extended with Lead Level (High / Medium / Low), Next Follow-up Date, and Notes.
class LeadFormSheet extends StatefulWidget {
  const LeadFormSheet({super.key, this.lead, this.draft});

  final LeadModel? lead;
  final LeadDraftModel? draft;

  static Future<void> show(
    BuildContext context, {
    LeadModel? lead,
    LeadDraftModel? draft,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => LeadFormSheet(lead: lead, draft: draft),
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
  late final TextEditingController _locationAddressCtrl;
  late final TextEditingController _latitudeCtrl;
  late final TextEditingController _longitudeCtrl;
  late final TextEditingController _remarksCtrl;
  late final TextEditingController _followUpNotesCtrl;
  late final TextEditingController _quickActionNoteCtrl;
  final Map<String, TextEditingController> _customCtrls = {};
  late String _status;
  late String _leadLevel;
  DateTime? _nextFollowUpDate;
  TimeOfDay _nextFollowUpTime = const TimeOfDay(hour: 10, minute: 0);

  bool _isScanning = false;
  bool _isSavingDraft = false;
  bool _isFetchingLocation = false;
  bool _hasQuotationMeeting = false;
  bool _markInstantQuotation = true;
  bool _markMeeting = false;
  String? _locationError;
  String? _submitError;

  bool get _isEdit => widget.lead != null;
  bool get _isDraft => widget.draft != null;

  String _initialCustomValue(LeadModel? lead, LeadFormFieldModel field) {
    final draft = widget.draft;
    if (draft != null) {
      final fromDraft = draft.customFieldValues[field.id];
      if (fromDraft != null) return fromDraft;
      final key = field.fieldKey;
      if (key != null && key.isNotEmpty) {
        return draft.customFieldValues[key] ?? '';
      }
      return '';
    }
    if (lead == null) return '';
    final byId = lead.customFieldValues[field.id];
    if (byId != null) return byId;
    final key = field.fieldKey;
    if (key != null && key.isNotEmpty) {
      return lead.customFieldValues[key] ?? '';
    }
    return '';
  }

  @override
  void initState() {
    super.initState();
    final lead = widget.lead;
    final draft = widget.draft;
    _companyCtrl = TextEditingController(
      text: draft?.companyName ?? lead?.companyName ?? '',
    );
    _contactCtrl = TextEditingController(
      text: draft?.contactName ?? lead?.name ?? '',
    );
    _emailCtrl = TextEditingController(
      text: draft?.email ?? lead?.email ?? '',
    );
    _phoneCtrl = TextEditingController(
      text: draft?.phone ?? lead?.phone ?? '',
    );
    _addressCtrl = TextEditingController(
      text: draft?.address ?? lead?.address ?? '',
    );
    _locationAddressCtrl = TextEditingController(
      text: draft?.locationAddress ?? lead?.locationAddress ?? '',
    );
    _latitudeCtrl = TextEditingController(
      text: draft?.latitude ?? lead?.latitude?.toString() ?? '',
    );
    _longitudeCtrl = TextEditingController(
      text: draft?.longitude ?? lead?.longitude?.toString() ?? '',
    );
    _remarksCtrl = TextEditingController(
      text: draft?.remarks ?? lead?.notes ?? '',
    );
    _followUpNotesCtrl = TextEditingController(
      text: draft?.followUpNotes ?? lead?.followUpNotes ?? '',
    );
    _quickActionNoteCtrl = TextEditingController();
    final customFields = context.read<LeadProvider>().activeFormFields;
    for (final field in customFields) {
      _customCtrls[field.id] = TextEditingController(
        text: _initialCustomValue(lead, field),
      );
    }
    _status = draft?.status ?? lead?.status ?? 'New';
    _leadLevel = draft?.leadLevel ?? lead?.leadLevel ?? 'Medium';
    _nextFollowUpDate = draft?.nextFollowUpAt ?? lead?.nextFollowUpAt;
    if (_nextFollowUpDate != null) {
      _nextFollowUpTime = TimeOfDay.fromDateTime(_nextFollowUpDate!);
    }
    if (!_isEdit &&
        _latitudeCtrl.text.trim().isEmpty &&
        _longitudeCtrl.text.trim().isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _fetchCurrentLocation(overwriteAddress: false);
      });
    }
  }

  Future<void> _fetchCurrentLocation({bool overwriteAddress = true}) async {
    if (_isFetchingLocation) return;
    setState(() {
      _isFetchingLocation = true;
      _locationError = null;
    });
    final result = await LocationService.fetchCurrentLocation();
    if (!mounted) return;
    setState(() {
      _isFetchingLocation = false;
      if (result.isSuccess) {
        _latitudeCtrl.text = result.latitude!.toStringAsFixed(6);
        _longitudeCtrl.text = result.longitude!.toStringAsFixed(6);
        if (result.address != null &&
            result.address!.isNotEmpty &&
            (overwriteAddress || _locationAddressCtrl.text.trim().isEmpty)) {
          _locationAddressCtrl.text = result.address!;
        }
      } else {
        _locationError = result.errorMessage;
      }
    });
  }

  @override
  void dispose() {
    _companyCtrl.dispose();
    _contactCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _locationAddressCtrl.dispose();
    _latitudeCtrl.dispose();
    _longitudeCtrl.dispose();
    _remarksCtrl.dispose();
    _followUpNotesCtrl.dispose();
    _quickActionNoteCtrl.dispose();
    for (final ctrl in _customCtrls.values) {
      ctrl.dispose();
    }
    super.dispose();
  }

  TextEditingController _controllerForCustomField(LeadFormFieldModel field) {
    return _customCtrls.putIfAbsent(
      field.id,
      () => TextEditingController(
        text: _initialCustomValue(widget.lead, field),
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
    setState(() => _submitError = null);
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
        if (field.fieldKey != null) customValues.remove(field.fieldKey);
      } else {
        customValues[field.id] = val;
        if (field.fieldKey != null) customValues.remove(field.fieldKey);
      }
    }

    final parsedLat = double.tryParse(_latitudeCtrl.text.trim());
    final parsedLng = double.tryParse(_longitudeCtrl.text.trim());
    final locAddress = _locationAddressCtrl.text.trim();

    var finalRemarks = _remarksCtrl.text.trim();
    if (!_isEdit && _hasQuotationMeeting) {
      final tags = <String>[
        if (_markInstantQuotation) 'Instant Quotation',
        if (_markMeeting) 'Meeting',
      ];
      final quickNote = _quickActionNoteCtrl.text.trim();
      final prefix = tags.isNotEmpty ? '[${tags.join(', ')}]' : '[Action]';
      final combined = quickNote.isNotEmpty ? '$prefix $quickNote' : prefix;
      finalRemarks = finalRemarks.isEmpty ? combined : '$finalRemarks\n$combined';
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
          latitude: parsedLat,
          longitude: parsedLng,
          locationAddress: locAddress.isEmpty ? null : locAddress,
          notes: finalRemarks.isEmpty ? null : finalRemarks,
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
        latitude: parsedLat,
        longitude: parsedLng,
        locationAddress: locAddress.isEmpty ? null : locAddress,
        remarks: finalRemarks,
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
      if (!_isEdit && widget.draft != null) {
        await leadProvider.deleteDraft(widget.draft!.id);
        if (!mounted) return;
      }
      await dashboardProvider.loadDashboard();
      if (!mounted) return;
      navigator.pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text(_isEdit ? 'Lead updated' : 'Lead added successfully'),
        ),
      );
    } else {
      setState(
        () => _submitError =
            leadProvider.leadsError ?? 'Failed to save lead. Please try again.',
      );
    }
  }

  Future<void> _saveAsDraft() async {
    setState(() {
      _isSavingDraft = true;
      _submitError = null;
    });
    final leadProvider = context.read<LeadProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    final customValues = <String, String>{};
    for (final field in leadProvider.activeFormFields) {
      final val = _customCtrls[field.id]?.text.trim() ?? '';
      if (val.isNotEmpty) {
        customValues[field.id] = val;
      }
    }

    final draft = LeadDraftModel(
      id: widget.draft?.id ?? 'draft_${DateTime.now().microsecondsSinceEpoch}',
      updatedAt: DateTime.now(),
      companyName: _companyCtrl.text.trim(),
      contactName: _contactCtrl.text.trim(),
      email: _emailCtrl.text.trim(),
      phone: _phoneCtrl.text.trim(),
      address: _addressCtrl.text.trim(),
      locationAddress: _locationAddressCtrl.text.trim(),
      latitude: _latitudeCtrl.text.trim(),
      longitude: _longitudeCtrl.text.trim(),
      remarks: _remarksCtrl.text.trim(),
      followUpNotes: _followUpNotesCtrl.text.trim(),
      leadLevel: _leadLevel,
      status: _status,
      nextFollowUpAt: _nextFollowUpDate,
      customFieldValues: Map<String, String>.unmodifiable(customValues),
    );

    await leadProvider.saveDraft(draft);
    if (!mounted) return;
    setState(() => _isSavingDraft = false);
    navigator.pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(_isDraft ? 'Draft updated' : 'Saved to drafts'),
        backgroundColor: AppColors.warningText,
      ),
    );
  }

  Future<void> _deleteCurrentDraft() async {
    final draft = widget.draft;
    if (draft == null) return;
    final leadProvider = context.read<LeadProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    await leadProvider.deleteDraft(draft.id);
    if (!mounted) return;
    navigator.pop();
    messenger.showSnackBar(
      const SnackBar(content: Text('Draft deleted')),
    );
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
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Flexible(
                              child: Text(
                                _isEdit
                                    ? 'Edit lead'
                                    : (_isDraft ? 'Resume draft' : 'Add lead'),
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                            if (_isDraft) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.warningBg,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: const Text(
                                  'Draft',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.warningText,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (_isDraft)
                        IconButton(
                          tooltip: 'Delete draft',
                          onPressed: _deleteCurrentDraft,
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
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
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
                  Row(
                    children: [
                      const Expanded(child: _FieldLabel('Location Address')),
                      TextButton.icon(
                        onPressed: _isFetchingLocation
                            ? null
                            : () =>
                                _fetchCurrentLocation(overwriteAddress: true),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: _isFetchingLocation
                            ? const SizedBox(
                                width: 13,
                                height: 13,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(
                                Icons.my_location_rounded,
                                size: 15,
                                color: AppColors.primary,
                              ),
                        label: Text(
                          _isFetchingLocation
                              ? 'Fetching...'
                              : 'Use Current Location',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_locationError != null) ...[
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                        _locationError!,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: AppColors.warningText,
                        ),
                      ),
                    ),
                  ],
                  TextFormField(
                    controller: _locationAddressCtrl,
                    textInputAction: TextInputAction.next,
                    decoration: _inputDecoration('Enter location address'),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const _FieldLabel('Latitude'),
                            TextFormField(
                              controller: _latitudeCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                                signed: true,
                              ),
                              textInputAction: TextInputAction.next,
                              decoration: _inputDecoration('e.g. 13.0827'),
                              validator: (v) {
                                final t = (v ?? '').trim();
                                if (t.isEmpty) return null;
                                if (double.tryParse(t) == null) {
                                  return 'Invalid latitude';
                                }
                                return null;
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const _FieldLabel('Longitude'),
                            TextFormField(
                              controller: _longitudeCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                                signed: true,
                              ),
                              textInputAction: TextInputAction.next,
                              decoration: _inputDecoration('e.g. 80.2707'),
                              validator: (v) {
                                final t = (v ?? '').trim();
                                if (t.isEmpty) return null;
                                if (double.tryParse(t) == null) {
                                  return 'Invalid longitude';
                                }
                                return null;
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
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
                      ],
                    ),
                  ),
                ),
                  if (_submitError != null && _submitError!.isNotEmpty) ...[
                    const SizedBox(height: 14),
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
                              _submitError!,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.danger,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  if (!_isEdit) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: _hasQuotationMeeting
                            ? AppColors.infoBg
                            : AppColors.background,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _hasQuotationMeeting
                              ? AppColors.primary.withValues(alpha: 0.4)
                              : AppColors.border,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () => setState(
                              () => _hasQuotationMeeting =
                                  !_hasQuotationMeeting,
                            ),
                            child: Row(
                              children: [
                                Checkbox(
                                  value: _hasQuotationMeeting,
                                  onChanged: (val) => setState(
                                    () => _hasQuotationMeeting = val ?? false,
                                  ),
                                  activeColor: AppColors.primary,
                                  materialTapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  visualDensity: VisualDensity.compact,
                                ),
                                const SizedBox(width: 4),
                                const Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Instant Quotation / Meeting',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      Text(
                                        'Check to add quotation send or meeting note',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_hasQuotationMeeting) ...[
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                FilterChip(
                                  label: const Text(
                                    'Instant Quotation',
                                    style: TextStyle(fontSize: 11.5),
                                  ),
                                  selected: _markInstantQuotation,
                                  onSelected: (val) => setState(
                                    () => _markInstantQuotation = val,
                                  ),
                                  selectedColor: AppColors.successBg,
                                  checkmarkColor: AppColors.accentGreenDark,
                                  visualDensity: VisualDensity.compact,
                                ),
                                FilterChip(
                                  label: const Text(
                                    'Meeting',
                                    style: TextStyle(fontSize: 11.5),
                                  ),
                                  selected: _markMeeting,
                                  onSelected: (val) =>
                                      setState(() => _markMeeting = val),
                                  selectedColor: AppColors.warningBg,
                                  checkmarkColor: AppColors.warningText,
                                  visualDensity: VisualDensity.compact,
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: _quickActionNoteCtrl,
                              maxLines: 2,
                              textInputAction: TextInputAction.done,
                              decoration: _inputDecoration(
                                'Enter quotation / meeting note...',
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (_isEdit)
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
                            : const Text(
                                'Save Changes',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                      ),
                    )
                  else
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 46,
                            child: OutlinedButton.icon(
                              onPressed: (provider.isSaving || _isSavingDraft)
                                  ? null
                                  : _saveAsDraft,
                              icon: const Icon(
                                Icons.save_outlined,
                                size: 17,
                              ),
                              label: Text(
                                _isDraft ? 'Update Draft' : 'Save as Draft',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.warningText,
                                backgroundColor: AppColors.warningBg,
                                side: BorderSide(
                                  color: AppColors.warningText.withValues(
                                    alpha: 0.45,
                                  ),
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SizedBox(
                            height: 46,
                            child: ElevatedButton(
                              onPressed: (provider.isSaving || _isSavingDraft)
                                  ? null
                                  : _submit,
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
                                  : const Text(
                                      'Save Lead',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                            ),
                          ),
                        ),
                      ],
                    ),
              ],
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
            isExpanded: true,
            decoration: _inputDecoration('Select ${field.name}'),
            hint: Text(
              'Select ${field.name}',
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textMuted,
              ),
            ),
            items: field.options
                .map(
                  (opt) => DropdownMenuItem<String>(
                    value: opt.value,
                    child: Text(
                      opt.label,
                      overflow: TextOverflow.ellipsis,
                    ),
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
