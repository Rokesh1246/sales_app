import 'package:material_ui/material_ui.dart';

import '../../core/widgets/placeholder_module_view.dart';

/// Employee-to-Lead/Territory mapping module.
class MappingScreen extends StatelessWidget {
  const MappingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const PlaceholderModuleView(
      title: 'Mapping',
      subtitle:
          'Assign territories, lead sources, and reporting hierarchies to employees.',
      icon: Icons.edit_note_rounded,
    );
  }
}
