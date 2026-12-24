import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/theme/app_theme.dart';
import 'models/user_profile.dart';
import 'providers/app_providers.dart';
import 'providers/profile_provider.dart';
import 'screens/auth/login_screen.dart';
import 'screens/shell/main_shell_screen.dart';
import 'services/sales_repository.dart';

/// Root application widget configuring MultiProvider, Material theme, and Auth gate.
class SalesApp extends StatefulWidget {
  const SalesApp({
    super.key,
    this.repository,
    this.initialAuthenticated = false,
    this.initialProfile,
  });

  final SalesRepository? repository;
  final bool initialAuthenticated;
  final UserProfile? initialProfile;

  @override
  State<SalesApp> createState() => _SalesAppState();
}

class _SalesAppState extends State<SalesApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  bool _wasAuthenticated = false;

  @override
  void initState() {
    super.initState();
    _wasAuthenticated = widget.initialAuthenticated;
  }

  @override
  Widget build(BuildContext context) {
    final repo = widget.repository ?? SalesRepository();
    return MultiProvider(
      providers: AppProviders.create(
        repo,
        initialAuthenticated: widget.initialAuthenticated,
        initialProfile: widget.initialProfile,
      ),
      child: MaterialApp(
        navigatorKey: _navigatorKey,
        title: 'SalesPro',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        home: Consumer<ProfileProvider>(
          builder: (_, profile, _) {
            if (_wasAuthenticated && !profile.isAuthenticated) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                _navigatorKey.currentState?.popUntil((route) => route.isFirst);
              });
            }
            _wasAuthenticated = profile.isAuthenticated;
            return profile.isAuthenticated
                ? const MainShellScreen()
                : const LoginScreen();
          },
        ),
      ),
    );
  }
}
