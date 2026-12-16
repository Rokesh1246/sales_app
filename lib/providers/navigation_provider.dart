import 'package:material_ui/material_ui.dart';

import '../core/constants/app_routes.dart';

/// Manages active screen/module selection, drawer expansion, and global search.
class NavigationProvider extends ChangeNotifier {
  AppSection _currentSection = AppSection.dashboard;
  bool _isLeadSettingsExpanded = false;
  String _searchQuery = '';

  AppSection get currentSection => _currentSection;
  bool get isLeadSettingsExpanded => _isLeadSettingsExpanded;
  String get searchQuery => _searchQuery;

  /// Maps primary mobile bottom-bar tabs to sections.
  static const List<AppSection> bottomNavSections = [
    AppSection.dashboard,
    AppSection.leads,
    AppSection.myFollowupHistory,
    AppSection.employee,
  ];

  int get bottomNavIndex => bottomNavSections.indexOf(_currentSection);

  void selectSection(AppSection section) {
    if (_currentSection == section) return;
    _currentSection = section;
    notifyListeners();
  }

  void selectBottomNavIndex(int index) {
    if (index < 0 || index >= bottomNavSections.length) return;
    selectSection(bottomNavSections[index]);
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
