import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/widgets/placeholder_module_view.dart';
import '../../providers/lead_provider.dart';

/// Lead configuration module (Statuses, Sources, Follow-up rules) wired to [LeadProvider].
class LeadSettingsScreen extends StatelessWidget {
  const LeadSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<LeadProvider>();
    return PlaceholderModuleView(
      title: 'Lead Settings',
      subtitle: 'Configure lead pipeline statuses, sources, and follow-up rules.',
      icon: Icons.settings_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Configured Statuses',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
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
        ],
      ),
    );
  }
}
