import 'package:cherry_mvp/core/utils/status.dart';
import 'package:cherry_mvp/features/notifications/models/notification_item.dart';
import 'package:cherry_mvp/features/notifications/notifications_repository.dart';
import 'package:flutter/foundation.dart';

class NotificationsViewModel extends ChangeNotifier {
  final INotificationsRepository repository;

  NotificationsViewModel({required this.repository});

  Status _status = Status.uninitialized;
  List<NotificationItem> _notifications = const [];
  String? _nextCursor;
  bool _hasMore = false;
  bool _isLoadingMore = false;
  int _unreadCount = 0;
  bool _disposed = false;

  Status get status => _status;
  List<NotificationItem> get notifications => List.unmodifiable(_notifications);
  int get unreadCount => _unreadCount;
  bool get hasMore => _hasMore;
  bool get isLoadingMore => _isLoadingMore;

  Future<void> loadNotifications() async {
    if (_disposed || _status.type == StatusType.loading) return;
    _status = Status.loading;
    notifyListeners();
    final result = await repository.fetchNotifications();
    if (_disposed) return;
    if (result.isSuccess && result.value != null) {
      _setPage(result.value!, replace: true);
      _status = Status.success;
      await refreshUnreadCount(notify: false);
    } else {
      _status = Status.failure(result.error ?? 'Could not load notifications');
    }
    notifyListeners();
  }

  Future<void> refresh() async {
    await loadNotifications();
  }

  Future<void> loadMore() async {
    if (_disposed || !_hasMore || _isLoadingMore || _nextCursor == null) return;
    _isLoadingMore = true;
    notifyListeners();
    final result = await repository.fetchNotifications(cursor: _nextCursor);
    if (!_disposed && result.isSuccess && result.value != null) {
      _setPage(result.value!, replace: false);
    }
    _isLoadingMore = false;
    if (!_disposed) notifyListeners();
  }

  Future<void> markRead(NotificationItem notification) async {
    if (_disposed || notification.isRead) return;
    final result = await repository.markRead(notification.id);
    if (!_disposed && result.isSuccess) {
      _notifications = _notifications
          .map((item) => item.id == notification.id ? item.copyWith(readAt: DateTime.now()) : item)
          .toList(growable: false);
      if (_unreadCount > 0) _unreadCount--;
      notifyListeners();
    }
  }

  Future<void> markAllRead() async {
    if (_disposed || _unreadCount == 0) return;
    final result = await repository.markAllRead();
    if (!_disposed && result.isSuccess) {
      final now = DateTime.now();
      _notifications = _notifications
          .map((item) => item.isRead ? item : item.copyWith(readAt: now))
          .toList(growable: false);
      _unreadCount = 0;
      notifyListeners();
    }
  }

  Future<void> refreshUnreadCount({bool notify = true}) async {
    final result = await repository.fetchUnreadCount();
    if (!_disposed && result.isSuccess && result.value != null) {
      _unreadCount = result.value!;
      if (notify) notifyListeners();
    }
  }

  void _setPage(NotificationPageResult page, {required bool replace}) {
    _notifications = replace ? page.notifications : [..._notifications, ...page.notifications];
    _nextCursor = page.nextCursor;
    _hasMore = page.hasMore;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
