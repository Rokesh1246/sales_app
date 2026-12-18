import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../models/employee_model.dart';
import '../../../providers/dashboard_provider.dart';
import '../../../providers/employee_provider.dart';
import '../../../providers/lead_provider.dart';
import '../../../providers/profile_provider.dart';

/// Counts leads and follow-ups currently assigned to [employeeName].
({int leadsCount, int followUpsCount}) countEmployeeTasks(
  LeadProvider leadProvider,
  String employeeName,
) {
  final norm = employeeName.trim().toLowerCase();
  final leadsCount = leadProvider.leads
      .where((l) => (l.assignedTo ?? '').trim().toLowerCase() == norm)
      .length;
  final followUpsCount = leadProvider.followUps
      .where((f) => f.employeeName.trim().toLowerCase() == norm)
      .length;
  return (leadsCount: leadsCount, followUpsCount: followUpsCount);
}

/// Centered dialog to share/reassign an employee's leads and follow-ups
/// to another active team member (triggered when deactivating or manually sharing).
class ReassignTasksDialog extends StatefulWidget {
  const ReassignTasksDialog({
    super.key,
    required this.employee,
    required this.leadsCount,
    required this.followUpsCount,
    required this.markInactiveAfterShare,
  });

  final EmployeeModel employee;
  final int leadsCount;
  final int followUpsCount;
  final bool markInactiveAfterShare;

  /// Returns `true` if the operation completed (employee deactivated and/or tasks shared).
  static Future<bool> show(
    BuildContext context, {
    required EmployeeModel employee,
    required int leadsCount,
    required int followUpsCount,
    required bool markInactiveAfterShare,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => ReassignTasksDialog(
        employee: employee,
        leadsCount: leadsCount,
        followUpsCount: followUpsCount,
        markInactiveAfterShare: markInactiveAfterShare,
      ),
    );
    return result ?? false;
  }

  @override
  State<ReassignTasksDialog> createState() => _ReassignTasksDialogState();
}

class _ReassignTasksDialogState extends State<ReassignTasksDialog> {
  String? _selectedTargetId;

  @override
  void initState() {
    super.initState();
    final activePeers = context
        .read<EmployeeProvider>()
        .activeEmployeesExcluding(widget.employee.id);
    if (activePeers.isNotEmpty) {
      _selectedTargetId = activePeers.first.id;
    }
  }

  Future<void> _shareAndProceed() async {
    final empProvider = context.read<EmployeeProvider>();
    final leadProvider = context.read<LeadProvider>();
    final dashProvider = context.read<DashboardProvider>();
    final currentUserName = context.read<ProfileProvider>().profile.name;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    final activePeers =
        empProvider.activeEmployeesExcluding(widget.employee.id);
    final target = activePeers.cast<EmployeeModel?>().firstWhere(
          (e) => e?.id == _selectedTargetId,
          orElse: () => null,
        );
    if (target == null) return;

    final isCurrentUser =
        target.fullName.toLowerCase() == currentUserName.trim().toLowerCase();

    final counts = await empProvider.reassignEmployeeTasks(
      fromEmployeeName: widget.employee.fullName,
      toEmployeeName: target.fullName,
      toIsCurrentUser: isCurrentUser,
    );

    if (widget.markInactiveAfterShare) {
      await empProvider.setEmployeeActive(widget.employee, false);
    }

    await Future.wait([
      leadProvider.loadLeadsData(),
      dashProvider.loadDashboard(),
    ]);

    if (!mounted) return;
    navigator.pop(true);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Shared ${counts.leadsUpdated} lead(s) & ${counts.followUpsUpdated} follow-up(s) to ${target.fullName}',
        ),
      ),
    );
  }

  Future<void> _inactiveOnly() async {
    final empProvider = context.read<EmployeeProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    await empProvider.setEmployeeActive(widget.employee, false);
    if (!mounted) return;
    navigator.pop(true);
    messenger.showSnackBar(
      SnackBar(content: Text('${widget.employee.fullName} set to Inactive')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final empProvider = context.watch<EmployeeProvider>();
    final activePeers =
        empProvider.activeEmployeesExcluding(widget.employee.id);
    final isSaving = empProvider.isSaving;

    return Dialog(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 430),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.warningBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.swap_horiz_rounded,
                      color: AppColors.warningText,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.markInactiveAfterShare
                          ? 'Share Tasks & Deactivate'
                          : 'Share Employee Tasks',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed:
                        isSaving ? null : () => Navigator.of(context).pop(false),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                  '${widget.employee.fullName} currently has ${widget.leadsCount} Lead(s) and ${widget.followUpsCount} Follow-up(s). Select an active team member to share these tasks with.',
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Share Tasks To (Active Team Member)',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              if (activePeers.isEmpty)
                const Text(
                  'No other active team members available.',
                  style: TextStyle(fontSize: 13, color: AppColors.danger),
                )
              else
                DropdownButtonFormField<String>(
                  initialValue: _selectedTargetId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: AppColors.surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                  ),
                  items: activePeers
                      .map(
                        (peer) => DropdownMenuItem(
                          value: peer.id,
                          child: Text(
                            '${peer.fullName} (${peer.role})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (val) => setState(() => _selectedTargetId = val),
                ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: ElevatedButton(
                  onPressed: isSaving || activePeers.isEmpty
                      ? null
                      : _shareAndProceed,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    widget.markInactiveAfterShare
                        ? 'Share Tasks & Set Inactive'
                        : 'Share Tasks',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              if (widget.markInactiveAfterShare) ...[
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  height: 42,
                  child: OutlinedButton(
                    onPressed: isSaving ? null : _inactiveOnly,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.textSecondary,
                      side: const BorderSide(color: AppColors.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Set Inactive Only',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
