import 'package:material_ui/material_ui.dart';

import '../models/notification_item.dart';
import '../services/sales_repository.dart';

/// Manages header notifications, unread badge count, and read state.
class NotificationProvider extends ChangeNotifier {
  NotificationProvider(this._repository);

  final SalesRepository _repository;

  List<NotificationItem> _items = const [];
  bool _isLoading = false;

  List<NotificationItem> get items => List.unmodifiable(_items);
  bool get isLoading => _isLoading;
  int get unreadCount => _items.where((item) => !item.isRead).length;

  Future<void> loadNotifications() async {
    _isLoading = true;
    notifyListeners();
    try {
      _items = await _repository.fetchNotifications();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void markAsRead(String id) {
    _items = [
      for (final item in _items)
        if (item.id == id) item.copyWith(isRead: true) else item,
    ];
    notifyListeners();
  }

  void markAllAsRead() {
    _items = [
      for (final item in _items) item.copyWith(isRead: true),
    ];
    notifyListeners();
  }

  void clearAll() {
    _items = const [];
    notifyListeners();
  }
}
