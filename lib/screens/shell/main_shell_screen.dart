import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_routes.dart';
import '../../core/widgets/app_drawer.dart';
import '../../core/widgets/app_header.dart';
import '../../providers/navigation_provider.dart';
import '../../providers/profile_provider.dart';
import '../billing/my_plan_screen.dart';
import '../billing/payment_screen.dart';
import '../dashboard/dashboard_screen.dart';
import '../employee/employee_screen.dart';
import '../employee/mapping_screen.dart';
import '../leads/follow_up_hub_screen.dart';
import '../leads/lead_settings_screen.dart';
import '../leads/leads_screen.dart';

/// Root mobile shell providing the branded AppHeader, Drawer, BottomNav, and active screen.
class MainShellScreen extends StatefulWidget {
  const MainShellScreen({super.key});

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  Widget build(BuildContext context) {
    final nav = context.watch<NavigationProvider>();
    final canManageEmployees =
        context.watch<ProfileProvider>().profile.canManageEmployees;

    final tabSections = [
      AppSection.dashboard,
      AppSection.leads,
      AppSection.myFollowupHistory,
      if (canManageEmployees) AppSection.employee,
    ];
    final currentTabPos = tabSections.indexOf(nav.currentSection);
    final selectedTabIndex =
        currentTabPos >= 0 ? currentTabPos : tabSections.length;

    return Scaffold(
      key: _scaffoldKey,
      appBar: const AppHeader(),
      drawer: const AppDrawer(),
      body: SafeArea(
        top: false,
        child: _buildBody(context, nav.currentSection),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 14,
              offset: const Offset(0, -3),
            ),
          ],
        ),
        child: NavigationBar(
          selectedIndex: selectedTabIndex,
          height: 66,
          indicatorColor: AppColors.accentGreen.withValues(alpha: 0.14),
          onDestinationSelected: (index) {
            if (index == tabSections.length) {
              _scaffoldKey.currentState?.openDrawer();
              return;
            }
            nav.selectSection(tabSections[index]);
          },
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(
                Icons.home_rounded,
                color: AppColors.accentGreen,
              ),
              label: 'Home',
            ),
            const NavigationDestination(
              icon: Icon(Icons.drive_file_rename_outline_rounded),
              selectedIcon: Icon(
                Icons.drive_file_rename_outline_rounded,
                color: AppColors.accentGreen,
              ),
              label: 'Leads',
            ),
            const NavigationDestination(
              icon: Icon(Icons.history_rounded),
              selectedIcon: Icon(
                Icons.history_rounded,
                color: AppColors.accentGreen,
              ),
              label: 'Follow-ups',
            ),
            if (canManageEmployees)
              const NavigationDestination(
                icon: Icon(Icons.groups_outlined),
                selectedIcon: Icon(
                  Icons.groups_rounded,
                  color: AppColors.accentGreen,
                ),
                label: 'Employee',
              ),
            const NavigationDestination(
              icon: Icon(Icons.menu_rounded),
              selectedIcon: Icon(
                Icons.menu_rounded,
                color: AppColors.accentGreen,
              ),
              label: 'More',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, AppSection section) {
    return switch (section) {
      AppSection.dashboard => const DashboardScreen(),
      AppSection.employee => const EmployeeScreen(),
      AppSection.mapping => const MappingScreen(),
      AppSection.myPlan => const MyPlanScreen(),
      AppSection.leads => const LeadsScreen(),
      AppSection.myFollowupHistory => const FollowUpHubScreen(initialTabIndex: 0),
      AppSection.myTeamFollowup => const FollowUpHubScreen(initialTabIndex: 1),
      AppSection.payment => const PaymentScreen(),
      AppSection.leadSettings => const LeadSettingsScreen(),
    };
  }
}
