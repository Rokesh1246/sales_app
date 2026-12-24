import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'services/api_client.dart';
import 'services/auth_session_storage.dart';
import 'services/sales_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = SharedPreferencesAuthSessionStorage();
  final restored = await storage.load();
  final apiClient = ApiClient();
  final hasStoredSession = restored != null && restored.accessToken.isNotEmpty;
  if (hasStoredSession) {
    apiClient.setTokens(
      accessToken: restored.accessToken,
      refreshToken: restored.refreshToken,
    );
  }
  final repository = SalesRepository(
    apiClient: apiClient,
    sessionStorage: storage,
  );
  runApp(
    SalesApp(
      repository: repository,
      initialAuthenticated: hasStoredSession,
      initialProfile: restored?.profile,
    ),
  );
}
