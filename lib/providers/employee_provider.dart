import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models/employee_model.dart';
import '../services/sales_repository.dart';

/// Manages Employee directory CRUD, search, multi-select delete, and pagination.
/// Backed by [SalesRepository] for seamless REST API integration.
class EmployeeProvider extends ChangeNotifier {
  EmployeeProvider(this._repository);

  final SalesRepository _repository;

  static const int pageSize = 10;

  List<EmployeeModel> _employees = const [];
  final Set<String> _selectedIds = <String>{};
  String _searchQuery = '';
  int _currentPage = 1;
  bool _isGridView = false;
  bool _isLoading = false;
  bool _isSaving = false;
  String? _errorMessage;

  List<EmployeeModel> get employees => List.unmodifiable(_employees);
  Set<String> get selectedIds => Set.unmodifiable(_selectedIds);
  String get searchQuery => _searchQuery;
  int get currentPage => _currentPage;
  bool get isGridView => _isGridView;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  String? get errorMessage => _errorMessage;

  int get activeCount => _employees.where((e) => e.isActive).length;
  bool get hasSelection => _selectedIds.isNotEmpty;

  List<EmployeeModel> get filteredEmployees {
    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) return _employees;
    return _employees.where((emp) {
      return emp.firstName.toLowerCase().contains(query) ||
          emp.lastName.toLowerCase().contains(query) ||
          emp.fullName.toLowerCase().contains(query) ||
          emp.email.toLowerCase().contains(query) ||
          emp.phone.toLowerCase().contains(query);
    }).toList();
  }

  int get totalPages {
    final count = filteredEmployees.length;
    if (count == 0) return 1;
    return (count / pageSize).ceil();
  }

  List<EmployeeModel> get pagedEmployees {
    final filtered = filteredEmployees;
    if (filtered.isEmpty) return const [];
    final safePage = _currentPage.clamp(1, totalPages);
    final start = (safePage - 1) * pageSize;
    final end = math.min(start + pageSize, filtered.length);
    return filtered.sublist(start, end);
  }

  bool get isCurrentPageAllSelected {
    final pageItems = pagedEmployees;
    if (pageItems.isEmpty) return false;
    return pageItems.every((e) => _selectedIds.contains(e.id));
  }

  Future<void> loadEmployees() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      _employees = await _repository.fetchEmployees();
      _selectedIds.removeWhere(
        (id) => !_employees.any((emp) => emp.id == id),
      );
      _clampPage();
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void setGridView(bool grid) {
    if (_isGridView == grid) return;
    _isGridView = grid;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    _currentPage = 1;
    notifyListeners();
  }

  void toggleSelect(String id) {
    if (_selectedIds.contains(id)) {
      _selectedIds.remove(id);
    } else {
      _selectedIds.add(id);
    }
    notifyListeners();
  }

  void toggleSelectAllOnPage() {
    final pageItems = pagedEmployees;
    if (pageItems.isEmpty) return;
    if (isCurrentPageAllSelected) {
      for (final item in pageItems) {
        _selectedIds.remove(item.id);
      }
    } else {
      for (final item in pageItems) {
        _selectedIds.add(item.id);
      }
    }
    notifyListeners();
  }

  void goToPage(int page) {
    _currentPage = page.clamp(1, totalPages);
    notifyListeners();
  }

  Future<bool> addEmployee({
    required String firstName,
    required String lastName,
    required String email,
    required String phone,
    required bool isActive,
    String? avatarUrl,
  }) async {
    _isSaving = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _repository.createEmployee(
        firstName: firstName,
        lastName: lastName,
        email: email,
        phone: phone,
        isActive: isActive,
        avatarUrl: avatarUrl,
      );
      _employees = await _repository.fetchEmployees();
      _currentPage = 1;
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<bool> updateEmployee(EmployeeModel updated) async {
    _isSaving = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _repository.updateEmployee(updated);
      _employees = await _repository.fetchEmployees();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<int> deleteSelected() async {
    if (_selectedIds.isEmpty) return 0;
    final idsToDelete = _selectedIds.toList();
    _isSaving = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _repository.deleteEmployees(idsToDelete);
      _selectedIds.clear();
      _employees = await _repository.fetchEmployees();
      _clampPage();
      return idsToDelete.length;
    } catch (e) {
      _errorMessage = e.toString();
      return 0;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<bool> deleteSingle(String id) async {
    _isSaving = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _repository.deleteEmployees([id]);
      _selectedIds.remove(id);
      _employees = await _repository.fetchEmployees();
      _clampPage();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  String buildCsvExport() {
    final buffer = StringBuffer(
      'First name,Last name,Email,Phone no.,Is active,Created at\n',
    );
    for (final e in filteredEmployees) {
      buffer.writeln(
        '"${e.firstName}","${e.lastName}","${e.email}","${e.phone}","${e.isActive ? 'Yes' : 'No'}","${e.createdAt.toIso8601String()}"',
      );
    }
    return buffer.toString();
  }

  void _clampPage() {
    if (_currentPage > totalPages) {
      _currentPage = totalPages;
    }
    if (_currentPage < 1) {
      _currentPage = 1;
    }
  }
}
