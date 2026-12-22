import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../models/lead_form_field_model.dart';
import '../../providers/lead_provider.dart';

/// Lead Settings module featuring dynamic "Lead form fields" configuration
/// (matching the SAAS Form fields UI) and pipeline statuses/sources overview.
class LeadSettingsScreen extends StatefulWidget {
  const LeadSettingsScreen({super.key});

  @override
  State<LeadSettingsScreen> createState() => _LeadSettingsScreenState();
}

class _LeadSettingsScreenState extends State<LeadSettingsScreen> {
  late final TextEditingController _searchCtrl;
  int _selectedTab = 0; // 0 = Form fields, 1 = Pipeline & Sources

  @override
  void initState() {
    super.initState();
    _searchCtrl = TextEditingController(
      text: context.read<LeadProvider>().formFieldSearchQuery,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<LeadProvider>().loadCustomFields();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirmDeleteField(
    BuildContext context,
    LeadProvider provider,
    LeadFormFieldModel field,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Delete field'),
        content: Text(
          'Remove "${field.name}" from Lead form fields? Existing lead values will remain stored.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await provider.deleteFormField(field.id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('"${field.name}" deleted')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<LeadProvider>();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        _SettingsTabBar(
          selectedIndex: _selectedTab,
          fieldCount: provider.formFields.length,
          onChanged: (idx) => setState(() => _selectedTab = idx),
        ),
        const SizedBox(height: 14),
        if (_selectedTab == 0)
          _FormFieldsSection(
            provider: provider,
            searchCtrl: _searchCtrl,
            onAdd: () => _FormFieldDialog.show(context),
            onEdit: (field) => _FormFieldDialog.show(context, field: field),
            onDelete: (field) => _confirmDeleteField(context, provider, field),
          )
        else
          _PipelineOverviewSection(provider: provider),
      ],
    );
  }
}

class _SettingsTabBar extends StatelessWidget {
  const _SettingsTabBar({
    required this.selectedIndex,
    required this.fieldCount,
    required this.onChanged,
  });

  final int selectedIndex;
  final int fieldCount;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: _TabPill(
              label: 'Form fields ($fieldCount)',
              icon: Icons.dynamic_form_outlined,
              isSelected: selectedIndex == 0,
              onTap: () => onChanged(0),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _TabPill(
              label: 'Statuses & Sources',
              icon: Icons.tune_rounded,
              isSelected: selectedIndex == 1,
              onTap: () => onChanged(1),
            ),
          ),
        ],
      ),
    );
  }
}

class _TabPill extends StatelessWidget {
  const _TabPill({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primarySoft : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 15,
              color: isSelected ? AppColors.primary : AppColors.textSecondary,
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                  color:
                      isSelected ? AppColors.primary : AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FormFieldsSection extends StatelessWidget {
  const _FormFieldsSection({
    required this.provider,
    required this.searchCtrl,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
  });

  final LeadProvider provider;
  final TextEditingController searchCtrl;
  final VoidCallback onAdd;
  final ValueChanged<LeadFormFieldModel> onEdit;
  final ValueChanged<LeadFormFieldModel> onDelete;

  @override
  Widget build(BuildContext context) {
    final fields = provider.filteredFormFields;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Lead form fields',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Add questions that appear on the lead creation form',
          style: TextStyle(
            fontSize: 13.5,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: searchCtrl,
                onChanged: provider.setFormFieldSearchQuery,
                decoration: InputDecoration(
                  hintText: 'Search fields...',
                  hintStyle: const TextStyle(
                    fontSize: 13.5,
                    color: AppColors.textMuted,
                  ),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    size: 19,
                    color: AppColors.textMuted,
                  ),
                  suffixIcon: provider.formFieldSearchQuery.isNotEmpty
                      ? IconButton(
                          tooltip: 'Clear',
                          onPressed: () {
                            searchCtrl.clear();
                            provider.setFormFieldSearchQuery('');
                          },
                          icon: const Icon(Icons.close_rounded, size: 18),
                        )
                      : null,
                  filled: true,
                  fillColor: AppColors.surface,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            ElevatedButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text(
                'Add field',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (provider.customFieldsError != null &&
            provider.customFieldsError!.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
                    provider.customFieldsError!,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.danger,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => provider.loadCustomFields(),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                decoration: const BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
                  border: Border(
                    bottom: BorderSide(color: AppColors.border),
                  ),
                ),
                child: const Row(
                  children: [
                    Expanded(
                      flex: 4,
                      child: Text(
                        'Field name',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        'Type',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 56,
                      child: Text(
                        'Active',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 72,
                      child: Text(
                        'Actions',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (fields.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 34,
                  ),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.post_add_rounded,
                        size: 34,
                        color: AppColors.textMuted,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        provider.formFields.isEmpty
                            ? 'No custom fields yet'
                            : 'No matching fields found',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        provider.formFields.isEmpty
                            ? 'Tap "+ Add field" to create custom Text or Number fields for your Lead form.'
                            : 'Try another search keyword.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                )
              else
                ...List.generate(fields.length, (index) {
                  final field = fields[index];
                  final isLast = index == fields.length - 1;
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      border: isLast
                          ? null
                          : const Border(
                              bottom: BorderSide(color: AppColors.divider),
                            ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 4,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  if (field.isRequired)
                                    const Text(
                                      '* ',
                                      style: TextStyle(
                                        color: AppColors.danger,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  Flexible(
                                    child: Text(
                                      field.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (field.normalizedGroupName.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  'Group: ${field.normalizedGroupName}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primarySoft,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                field.answerType.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 56,
                          child: Center(
                            child: Transform.scale(
                              scale: 0.78,
                              child: Switch(
                                value: field.showOnLeadForm,
                                activeTrackColor: AppColors.primary,
                                onChanged: (val) =>
                                    provider.toggleFormFieldActive(field, val),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 72,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              IconButton(
                                tooltip: 'Edit field',
                                style: IconButton.styleFrom(
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  padding: EdgeInsets.zero,
                                  minimumSize: const Size(28, 28),
                                ),
                                constraints: const BoxConstraints.tightFor(
                                  width: 30,
                                  height: 30,
                                ),
                                onPressed: () => onEdit(field),
                                icon: const Icon(
                                  Icons.edit_outlined,
                                  size: 18,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Delete field',
                                style: IconButton.styleFrom(
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  padding: EdgeInsets.zero,
                                  minimumSize: const Size(28, 28),
                                ),
                                constraints: const BoxConstraints.tightFor(
                                  width: 30,
                                  height: 30,
                                ),
                                onPressed: () => onDelete(field),
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 18,
                                  color: AppColors.danger,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),
      ],
    );
  }
}

class _PipelineOverviewSection extends StatelessWidget {
  const _PipelineOverviewSection({required this.provider});

  final LeadProvider provider;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Configured Statuses',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: provider.leadStatuses
                .map(
                  (status) => Chip(
                    label: Text(status),
                    backgroundColor: AppColors.primarySoft,
                    side: BorderSide.none,
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 16),
          const Text(
            'Configured Sources',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: provider.leadSources
                .map(
                  (source) => Chip(
                    label: Text(source),
                    backgroundColor: AppColors.background,
                    side: const BorderSide(color: AppColors.border),
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }
}

/// Modal dialog matching the "Add field" screenshot.
class _FormFieldDialog extends StatefulWidget {
  const _FormFieldDialog({this.field});

  final LeadFormFieldModel? field;

  static Future<void> show(
    BuildContext context, {
    LeadFormFieldModel? field,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => _FormFieldDialog(field: field),
    );
  }

  @override
  State<_FormFieldDialog> createState() => _FormFieldDialogState();
}

class _FormFieldDialogState extends State<_FormFieldDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _groupCtrl;
  late final TextEditingController _optionsCtrl;
  LeadFieldAnswerType? _answerType;
  late bool _isRequired;
  late bool _showOnLeadForm;
  String? _dialogError;

  bool get _isEdit => widget.field != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.field;
    _nameCtrl = TextEditingController(text: existing?.name ?? '');
    _groupCtrl = TextEditingController(text: existing?.groupName ?? '');
    _optionsCtrl = TextEditingController(
      text: existing?.options.map((o) => o.label).join(', ') ?? '',
    );
    _answerType = existing?.answerType;
    _isRequired = existing?.isRequired ?? false;
    _showOnLeadForm = existing?.showOnLeadForm ?? true;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _groupCtrl.dispose();
    _optionsCtrl.dispose();
    super.dispose();
  }

  List<CustomFieldOption> _parseOptions() {
    if (_answerType != LeadFieldAnswerType.select) return const [];
    return _optionsCtrl.text
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .map((label) {
      final value = label
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
          .replaceAll(RegExp(r'^_+|_+$'), '');
      return CustomFieldOption(
        label: label,
        value: value.isEmpty ? label.toLowerCase() : value,
      );
    }).toList();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _dialogError = null);
    final provider = context.read<LeadProvider>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    final cleanGroup = _groupCtrl.text.trim();
    final options = _parseOptions();
    final bool ok;
    if (_isEdit) {
      ok = await provider.updateFormField(
        widget.field!.copyWith(
          name: _nameCtrl.text.trim(),
          groupName: cleanGroup.isEmpty ? null : cleanGroup,
          clearGroupName: cleanGroup.isEmpty,
          answerType: _answerType!,
          isRequired: _isRequired,
          showOnLeadForm: _showOnLeadForm,
          options: options,
        ),
      );
    } else {
      ok = await provider.addFormField(
        name: _nameCtrl.text.trim(),
        groupName: cleanGroup.isEmpty ? null : cleanGroup,
        answerType: _answerType!,
        isRequired: _isRequired,
        showOnLeadForm: _showOnLeadForm,
        sortOrder: (provider.formFields.length + 1) * 10,
        options: options,
      );
    }

    if (!mounted) return;
    if (ok) {
      navigator.pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            _isEdit ? 'Field updated' : 'Field created and added to lead form',
          ),
        ),
      );
    } else {
      setState(
        () => _dialogError =
            provider.customFieldsError ?? 'Failed to save custom field',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSaving = context.watch<LeadProvider>().isSaving;

    return Dialog(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 460,
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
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
                          _isEdit ? 'Edit field' : 'Add field',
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
                  const SizedBox(height: 10),
                  const _DialogLabel('Field name', isRequired: true),
                  TextFormField(
                    controller: _nameCtrl,
                    textInputAction: TextInputAction.next,
                    decoration: _inputDecoration('e.g. First name'),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Field name is required'
                        : null,
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'Example: First name, Property type, Budget',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const _DialogLabel('Group name (optional)'),
                  TextFormField(
                    controller: _groupCtrl,
                    textInputAction: TextInputAction.next,
                    decoration: _inputDecoration('e.g. Others'),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'Fields with the same group name appear together on the lead form — e.g. Others, Property details',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const _DialogLabel('What kind of answer?', isRequired: true),
                  DropdownButtonFormField<LeadFieldAnswerType>(
                    initialValue: _answerType,
                    isExpanded: true,
                    decoration: _inputDecoration('Choose one'),
                    hint: const Text(
                      'Choose one',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textMuted,
                      ),
                    ),
                    items: LeadFieldAnswerType.values
                        .map(
                          (type) => DropdownMenuItem(
                            value: type,
                            child: Text(
                              '${type.label} (${type.hint})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (val) => setState(() => _answerType = val),
                    validator: (val) =>
                        val == null ? 'Please choose an answer type' : null,
                  ),
                  if (_answerType == LeadFieldAnswerType.select) ...[
                    const SizedBox(height: 14),
                    const _DialogLabel('Dropdown options', isRequired: true),
                    TextFormField(
                      controller: _optionsCtrl,
                      decoration: _inputDecoration('e.g. Apartment, House'),
                      validator: (v) {
                        if (_answerType != LeadFieldAnswerType.select) {
                          return null;
                        }
                        if (_parseOptions().isEmpty) {
                          return 'Enter at least one comma-separated option';
                        }
                        return null;
                      },
                    ),
                  ],
                  const SizedBox(height: 16),
                  const Text(
                    'Must be filled when creating a lead',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Switch(
                    value: _isRequired,
                    activeTrackColor: AppColors.primary,
                    onChanged: (v) => setState(() => _isRequired = v),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Show on the lead form',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Switch(
                    value: _showOnLeadForm,
                    activeTrackColor: AppColors.primary,
                    onChanged: (v) => setState(() => _showOnLeadForm = v),
                  ),
                  const SizedBox(height: 16),
                  if (_dialogError != null && _dialogError!.isNotEmpty) ...[
                    Text(
                      _dialogError!,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.danger,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton(
                        onPressed: isSaving
                            ? null
                            : () => Navigator.of(context).pop(),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.textPrimary,
                          side: const BorderSide(color: AppColors.border),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const Text(
                          'Cancel',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      const SizedBox(width: 10),
                      ElevatedButton(
                        onPressed: isSaving ? null : _submit,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: Text(
                          _isEdit ? 'Save field' : 'Create field',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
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

class _DialogLabel extends StatelessWidget {
  const _DialogLabel(this.text, {this.isRequired = false});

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
