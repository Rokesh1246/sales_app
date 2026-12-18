import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/widgets/employee_avatar.dart';
import '../../models/employee_model.dart';
import '../../models/user_mapping_model.dart';
import '../../providers/employee_provider.dart';

/// Mobile-first User Mapping screen:
/// - Filter by branch (e.g., All Branches, Branch 1, Branch 2) & search
/// - View parent-to-child user cards
/// - Full-screen Add/Edit Mapping editor adapting the web dual transfer list
///   into a clean full-width mobile Available Users / Mapped Users selector.
class MappingScreen extends StatefulWidget {
  const MappingScreen({super.key});

  @override
  State<MappingScreen> createState() => _MappingScreenState();
}

class _MappingScreenState extends State<MappingScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _selectedBranchFilter = 'All';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openEditor({UserMappingModel? existing}) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => _MappingEditorScreen(existing: existing),
      ),
    );
  }

  Future<void> _confirmDelete(
    EmployeeProvider provider,
    UserMappingModel mapping,
    String parentName,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Delete Mapping'),
        content: Text('Remove mapping for $parentName?'),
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
    if (confirmed != true || !mounted) return;
    await provider.deleteUserMapping(mapping.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Mapping removed for $parentName')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EmployeeProvider>();
    final branches = ['All', ...provider.branches];
    final query = _searchCtrl.text.trim().toLowerCase();

    final filteredMappings = provider.mappings.where((mapping) {
      final parent = provider.findEmployeeById(mapping.parentUserId);
      final parentBranch = mapping.branch ?? parent?.branch ?? '';
      if (_selectedBranchFilter != 'All' &&
          parentBranch.toLowerCase() != _selectedBranchFilter.toLowerCase()) {
        return false;
      }
      if (query.isEmpty) return true;
      final parentMatches =
          (parent?.fullName ?? '').toLowerCase().contains(query);
      final childMatches = mapping.mappedUserIds.any((id) {
        final emp = provider.findEmployeeById(id);
        return (emp?.fullName ?? '').toLowerCase().contains(query);
      });
      return parentMatches || childMatches;
    }).toList();

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: provider.loadEmployees,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'User Mapping',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Assign users under a parent across branches',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: () => _openEditor(),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text(
                  'Add Mapping',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: branches.map((branch) {
                final selected = _selectedBranchFilter == branch;
                final label = branch == 'All' ? 'All Branches' : branch;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(label),
                    selected: selected,
                    onSelected: (_) =>
                        setState(() => _selectedBranchFilter = branch),
                    selectedColor: AppColors.primarySoft,
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                      color:
                          selected ? AppColors.primary : AppColors.textSecondary,
                    ),
                    side: BorderSide(
                      color: selected ? AppColors.primary : AppColors.border,
                    ),
                    backgroundColor: AppColors.surface,
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _searchCtrl,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Search parent or mapped user...',
              hintStyle: const TextStyle(
                fontSize: 13.5,
                color: AppColors.textMuted,
              ),
              prefixIcon: const Icon(
                Icons.search_rounded,
                size: 20,
                color: AppColors.textMuted,
              ),
              suffixIcon: _searchCtrl.text.isNotEmpty
                  ? IconButton(
                      tooltip: 'Clear',
                      onPressed: () => setState(() => _searchCtrl.clear()),
                      icon: const Icon(Icons.close_rounded, size: 18),
                    )
                  : null,
              filled: true,
              fillColor: AppColors.surface,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 10,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.border),
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (filteredMappings.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: const Column(
                children: [
                  Icon(
                    Icons.account_tree_outlined,
                    size: 40,
                    color: AppColors.textMuted,
                  ),
                  SizedBox(height: 10),
                  Text(
                    'No user mappings yet',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Tap "+ Add Mapping" to select a parent user and assign team members under them.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            )
          else
            ...filteredMappings.map((mapping) {
              final parent = provider.findEmployeeById(mapping.parentUserId);
              final parentName = parent?.fullName ?? mapping.parentUserId;
              final mappedEmployees = mapping.mappedUserIds
                  .map(provider.findEmployeeById)
                  .whereType<EmployeeModel>()
                  .toList();

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (parent != null)
                          EmployeeAvatar(employee: parent, radius: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      parentName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.primarySoft,
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      mapping.branch ??
                                          parent?.branch ??
                                          'All Branches',
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Parent • ${mappedEmployees.length} Mapped User${mappedEmployees.length == 1 ? '' : 's'}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Edit mapping',
                          onPressed: () => _openEditor(existing: mapping),
                          icon: const Icon(
                            Icons.edit_outlined,
                            size: 19,
                            color: AppColors.primary,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Delete mapping',
                          onPressed: () =>
                              _confirmDelete(provider, mapping, parentName),
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 19,
                            color: AppColors.danger,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const Divider(height: 1),
                    const SizedBox(height: 10),
                    if (mappedEmployees.isEmpty)
                      const Text(
                        'No users mapped yet',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textMuted,
                        ),
                      )
                    else
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: mappedEmployees.map((emp) {
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.background,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Text(
                              '${emp.fullName} (${emp.branch})',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}

/// Mobile-friendly full-screen Add / Edit Mapping editor.
/// Adapts the web dual-pane Available/Mapped transfer list into full-width
/// mobile tabs so user names, branch pills, and multi-parent indicators stay readable.
class _MappingEditorScreen extends StatefulWidget {
  const _MappingEditorScreen({this.existing});

  final UserMappingModel? existing;

  @override
  State<_MappingEditorScreen> createState() => _MappingEditorScreenState();
}

class _MappingEditorScreenState extends State<_MappingEditorScreen> {
  String _selectedBranch = 'All';
  String? _selectedParentId;
  final Set<String> _mappedUserIds = <String>{};
  final Set<String> _checkedAvailableIds = <String>{};
  final Set<String> _checkedMappedIds = <String>{};
  final TextEditingController _availableSearchCtrl = TextEditingController();
  final TextEditingController _mappedSearchCtrl = TextEditingController();
  int _activeTab = 0; // 0 = Available Users, 1 = Mapped Users

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    if (existing != null) {
      _selectedBranch = existing.branch ?? 'All';
      _selectedParentId = existing.parentUserId;
      _mappedUserIds.addAll(existing.mappedUserIds);
    }
  }

  @override
  void dispose() {
    _availableSearchCtrl.dispose();
    _mappedSearchCtrl.dispose();
    super.dispose();
  }

  void _onSelectParent(EmployeeProvider provider, String? parentId) {
    setState(() {
      _selectedParentId = parentId;
      _checkedAvailableIds.clear();
      _checkedMappedIds.clear();
      _mappedUserIds.clear();
      if (parentId != null) {
        final existing = provider.mappings.where(
          (m) => m.parentUserId == parentId,
        );
        if (existing.isNotEmpty) {
          _mappedUserIds.addAll(existing.first.mappedUserIds);
        }
      }
    });
  }

  void _moveSelectedToMapped() {
    if (_checkedAvailableIds.isEmpty) return;
    setState(() {
      _mappedUserIds.addAll(_checkedAvailableIds);
      _checkedAvailableIds.clear();
    });
  }

  void _moveSelectedToAvailable() {
    if (_checkedMappedIds.isEmpty) return;
    setState(() {
      _mappedUserIds.removeAll(_checkedMappedIds);
      _checkedMappedIds.clear();
    });
  }

  Future<void> _save(EmployeeProvider provider) async {
    if (_selectedParentId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a Parent User first')),
      );
      return;
    }
    final ok = await provider.saveUserMapping(
      parentUserId: _selectedParentId!,
      mappedUserIds: _mappedUserIds.toList(),
      branch: _selectedBranch == 'All' ? null : _selectedBranch,
    );
    if (!mounted || !ok) return;
    final parent = provider.findEmployeeById(_selectedParentId!);
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Mapped ${_mappedUserIds.length} user(s) under ${parent?.fullName ?? 'Parent'}',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EmployeeProvider>();
    final branches = ['All', ...provider.branches];

    final branchEmployees = provider.employees.where((emp) {
      if (_selectedBranch == 'All') return true;
      return emp.branch.toLowerCase() == _selectedBranch.toLowerCase();
    }).toList();

    final parentOptions = branchEmployees.isNotEmpty
        ? branchEmployees
        : provider.employees;

    if (_selectedParentId != null &&
        !parentOptions.any((e) => e.id == _selectedParentId)) {
      _selectedParentId = null;
    }

    final availQuery = _availableSearchCtrl.text.trim().toLowerCase();
    final mappedQuery = _mappedSearchCtrl.text.trim().toLowerCase();

    // Available users include ALL employees (except the selected Parent itself and those
    // already in _mappedUserIds for THIS parent). Users already assigned to OTHER parents
    // remain available here so they can be assigned under multiple parents too!
    final availableUsers = branchEmployees.where((emp) {
      if (emp.id == _selectedParentId) return false;
      if (_mappedUserIds.contains(emp.id)) return false;
      if (availQuery.isEmpty) return true;
      return emp.fullName.toLowerCase().contains(availQuery) ||
          emp.email.toLowerCase().contains(availQuery);
    }).toList();

    final mappedUsers = provider.employees.where((emp) {
      if (!_mappedUserIds.contains(emp.id)) return false;
      if (mappedQuery.isEmpty) return true;
      return emp.fullName.toLowerCase().contains(mappedQuery) ||
          emp.email.toLowerCase().contains(mappedQuery);
    }).toList();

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
        title: Text(
          _isEdit ? 'Edit Mapping' : 'Add Mapping',
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Branch',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: branches.map((branch) {
                              final selected = _selectedBranch == branch;
                              final label =
                                  branch == 'All' ? 'All Branches' : branch;
                              return Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  label: Text(label),
                                  selected: selected,
                                  onSelected: (_) => setState(
                                    () => _selectedBranch = branch,
                                  ),
                                  selectedColor: AppColors.primarySoft,
                                  labelStyle: TextStyle(
                                    fontSize: 12,
                                    fontWeight: selected
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    color: selected
                                        ? AppColors.primary
                                        : AppColors.textSecondary,
                                  ),
                                  side: BorderSide(
                                    color: selected
                                        ? AppColors.primary
                                        : AppColors.border,
                                  ),
                                  backgroundColor: AppColors.surface,
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Select Parent User',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<String>(
                          initialValue: _selectedParentId,
                          isExpanded: true,
                          hint: const Text(
                            'Choose Parent',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.textMuted,
                            ),
                          ),
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: AppColors.background,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide:
                                  const BorderSide(color: AppColors.border),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide:
                                  const BorderSide(color: AppColors.border),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                          ),
                          items: parentOptions
                              .map(
                                (emp) => DropdownMenuItem<String>(
                                  value: emp.id,
                                  child: Text(
                                    '${emp.fullName} (${emp.branch})',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: _isEdit
                              ? null
                              : (val) => _onSelectParent(provider, val),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _EditorTabPill(
                            label: 'Available Users (${availableUsers.length})',
                            isSelected: _activeTab == 0,
                            onTap: () => setState(() => _activeTab = 0),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: _EditorTabPill(
                            label: 'Mapped Users (${mappedUsers.length})',
                            isSelected: _activeTab == 1,
                            onTap: () => setState(() => _activeTab = 1),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (_activeTab == 0)
                    _TransferListCard(
                      searchController: _availableSearchCtrl,
                      onSearchChanged: () => setState(() {}),
                      users: availableUsers,
                      checkedIds: _checkedAvailableIds,
                      actionLabel:
                          'Assign Selected (${_checkedAvailableIds.length})',
                      actionColor: AppColors.primary,
                      onAction: _checkedAvailableIds.isEmpty
                          ? null
                          : _moveSelectedToMapped,
                      onToggleAll: (checked) {
                        setState(() {
                          if (checked) {
                            _checkedAvailableIds
                                .addAll(availableUsers.map((e) => e.id));
                          } else {
                            _checkedAvailableIds.clear();
                          }
                        });
                      },
                      onToggleItem: (id, checked) {
                        setState(() {
                          if (checked) {
                            _checkedAvailableIds.add(id);
                          } else {
                            _checkedAvailableIds.remove(id);
                          }
                        });
                      },
                      onQuickTap: (id) {
                        setState(() {
                          _mappedUserIds.add(id);
                          _checkedAvailableIds.remove(id);
                        });
                      },
                      quickIcon: Icons.add_circle_outline_rounded,
                      quickTooltip: 'Assign user',
                      emptyText: 'No available users in this view',
                      subtitleBuilder: (emp) {
                        final otherParents = provider.parentNamesForUser(
                          emp.id,
                          excludeParentId: _selectedParentId,
                        );
                        if (otherParents.isEmpty) {
                          return '${emp.role} • ${emp.branch}';
                        }
                        return '${emp.branch} • Also mapped to ${otherParents.join(', ')}';
                      },
                    )
                  else
                    _TransferListCard(
                      searchController: _mappedSearchCtrl,
                      onSearchChanged: () => setState(() {}),
                      users: mappedUsers,
                      checkedIds: _checkedMappedIds,
                      actionLabel:
                          'Remove Selected (${_checkedMappedIds.length})',
                      actionColor: AppColors.danger,
                      onAction: _checkedMappedIds.isEmpty
                          ? null
                          : _moveSelectedToAvailable,
                      onToggleAll: (checked) {
                        setState(() {
                          if (checked) {
                            _checkedMappedIds
                                .addAll(mappedUsers.map((e) => e.id));
                          } else {
                            _checkedMappedIds.clear();
                          }
                        });
                      },
                      onToggleItem: (id, checked) {
                        setState(() {
                          if (checked) {
                            _checkedMappedIds.add(id);
                          } else {
                            _checkedMappedIds.remove(id);
                          }
                        });
                      },
                      onQuickTap: (id) {
                        setState(() {
                          _mappedUserIds.remove(id);
                          _checkedMappedIds.remove(id);
                        });
                      },
                      quickIcon: Icons.remove_circle_outline_rounded,
                      quickTooltip: 'Remove user',
                      emptyText: 'No users mapped yet',
                      subtitleBuilder: (emp) => '${emp.role} • ${emp.branch}',
                    ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              decoration: const BoxDecoration(
                color: AppColors.surface,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textPrimary,
                        side: const BorderSide(color: AppColors.border),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed:
                          provider.isSaving ? null : () => _save(provider),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: Text(
                        'Save Mapping (${_mappedUserIds.length})',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EditorTabPill extends StatelessWidget {
  const _EditorTabPill({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primarySoft : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
            color: isSelected ? AppColors.primary : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _TransferListCard extends StatelessWidget {
  const _TransferListCard({
    required this.searchController,
    required this.onSearchChanged,
    required this.users,
    required this.checkedIds,
    required this.actionLabel,
    required this.actionColor,
    required this.onAction,
    required this.onToggleAll,
    required this.onToggleItem,
    required this.onQuickTap,
    required this.quickIcon,
    required this.quickTooltip,
    required this.emptyText,
    required this.subtitleBuilder,
  });

  final TextEditingController searchController;
  final VoidCallback onSearchChanged;
  final List<EmployeeModel> users;
  final Set<String> checkedIds;
  final String actionLabel;
  final Color actionColor;
  final VoidCallback? onAction;
  final ValueChanged<bool> onToggleAll;
  final void Function(String id, bool checked) onToggleItem;
  final ValueChanged<String> onQuickTap;
  final IconData quickIcon;
  final String quickTooltip;
  final String emptyText;
  final String Function(EmployeeModel) subtitleBuilder;

  @override
  Widget build(BuildContext context) {
    final allChecked =
        users.isNotEmpty && users.every((u) => checkedIds.contains(u.id));

    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
        children: [
          TextField(
            controller: searchController,
            onChanged: (_) => onSearchChanged(),
            decoration: InputDecoration(
              hintText: 'Search here',
              hintStyle: const TextStyle(
                fontSize: 13,
                color: AppColors.textMuted,
              ),
              prefixIcon: const Icon(
                Icons.search_rounded,
                size: 18,
                color: AppColors.textMuted,
              ),
              filled: true,
              fillColor: AppColors.background,
              isDense: true,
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
          const SizedBox(height: 8),
          Row(
            children: [
              Checkbox(
                value: allChecked,
                onChanged: users.isEmpty
                    ? null
                    : (val) => onToggleAll(val ?? false),
              ),
              const Expanded(
                child: Text(
                  'Select all',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: onAction,
                style: ElevatedButton.styleFrom(
                  backgroundColor: actionColor,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Text(
                  actionLabel,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const Divider(),
          if (users.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Text(
                emptyText,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textMuted,
                ),
              ),
            )
          else
            ...users.map((emp) {
              final checked = checkedIds.contains(emp.id);
              return CheckboxListTile(
                value: checked,
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
                dense: true,
                onChanged: (val) => onToggleItem(emp.id, val ?? false),
                title: Text(
                  emp.fullName,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                subtitle: Text(
                  subtitleBuilder(emp),
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                secondary: IconButton(
                  tooltip: quickTooltip,
                  onPressed: () => onQuickTap(emp.id),
                  icon: Icon(quickIcon, color: actionColor, size: 22),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
