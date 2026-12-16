import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/theme/app_theme.dart';
import 'providers/app_providers.dart';
import 'providers/profile_provider.dart';
import 'screens/auth/login_screen.dart';
import 'screens/shell/main_shell_screen.dart';
import 'services/sales_repository.dart';

/// Root application widget configuring MultiProvider, Material theme, and Auth gate.
class SalesApp extends StatelessWidget {
  const SalesApp({
    super.key,
    this.repository,
    this.initialAuthenticated = false,
  });

  final SalesRepository? repository;
  final bool initialAuthenticated;

  @override
  Widget build(BuildContext context) {
    final repo = repository ?? SalesRepository();
    return MultiProvider(
      providers: AppProviders.create(
        repo,
        initialAuthenticated: initialAuthenticated,
      ),
      child: MaterialApp(
        title: 'SAAS Sales',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        home: Consumer<ProfileProvider>(
          builder: (_, profile, _) => profile.isAuthenticated
              ? const MainShellScreen()
              : const LoginScreen(),
        ),
      ),
    );
  }
}
