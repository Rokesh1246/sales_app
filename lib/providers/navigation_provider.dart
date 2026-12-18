import 'package:material_ui/material_ui.dart';

import '../core/constants/app_routes.dart';

/// Manages active screen/module selection, navigation back stack, drawer expansion, and global search.
class NavigationProvider extends ChangeNotifier {
  final List<AppSection> _history = [AppSection.dashboard];
  AppSection _currentSection = AppSection.dashboard;
  bool _isLeadSettingsExpanded = false;
  String _searchQuery = '';

  AppSection get currentSection => _currentSection;
  bool get canGoBack => _currentSection != AppSection.dashboard;
  bool get isDrawerSection => const {
        AppSection.mapping,
        AppSection.myPlan,
        AppSection.myTeamFollowup,
        AppSection.payment,
        AppSection.leadSettings,
      }.contains(_currentSection);
  bool get isLeadSettingsExpanded => _isLeadSettingsExpanded;
  String get searchQuery => _searchQuery;

  void selectSection(AppSection section) {
    if (_currentSection == section) return;
    _currentSection = section;
    if (section == AppSection.dashboard) {
      _history
        ..clear()
        ..add(AppSection.dashboard);
    } else {
      _history.add(section);
    }
    notifyListeners();
  }

  void goBack() {
    if (_history.length > 1) {
      _history.removeLast();
      _currentSection = _history.last;
    } else {
      _currentSection = AppSection.dashboard;
    }
    notifyListeners();
  }

  void toggleLeadSettings() {
    _isLeadSettingsExpanded = !_isLeadSettingsExpanded;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }
}
