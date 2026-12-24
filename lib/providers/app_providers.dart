import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../models/user_profile.dart';
import '../services/sales_repository.dart';
import 'billing_provider.dart';
import 'dashboard_provider.dart';
import 'employee_provider.dart';
import 'lead_provider.dart';
import 'navigation_provider.dart';
import 'notification_provider.dart';
import 'profile_provider.dart';

/// Central Provider registry for the Sales Mobile App.
/// Register new feature providers here as modules are added.
abstract final class AppProviders {
  static List<SingleChildWidget> create(
    SalesRepository repository, {
    bool initialAuthenticated = false,
    UserProfile? initialProfile,
  }) {
    return [
      Provider<SalesRepository>.value(value: repository),
      ChangeNotifierProvider<NavigationProvider>(
        create: (_) => NavigationProvider(),
      ),
      ChangeNotifierProvider<ProfileProvider>(
        create: (_) {
          final provider = ProfileProvider(
            repository,
            initialAuthenticated: initialAuthenticated,
            initialProfile: initialProfile,
          );
          if (initialProfile == null && !repository.hasTokens) {
            provider.loadProfile();
          }
          return provider;
        },
      ),
      ChangeNotifierProvider<NotificationProvider>(
        create: (_) => NotificationProvider(repository)..loadNotifications(),
      ),
      ChangeNotifierProvider<DashboardProvider>(
        create: (_) => DashboardProvider(repository)..loadDashboard(),
      ),
      ChangeNotifierProvider<EmployeeProvider>(
        create: (_) => EmployeeProvider(repository)..loadEmployees(),
      ),
      ChangeNotifierProvider<LeadProvider>(
        create: (_) => LeadProvider(repository)..loadLeadsData(),
      ),
      ChangeNotifierProvider<BillingProvider>(
        create: (_) => BillingProvider(),
      ),
    ];
  }
}
