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
  String? _loadMoreError;
  int _unreadCount = 0;
  bool _disposed = false;
  int _generation = 0;
  int _countRequestVersion = 0;
  final Set<String> _pendingReadIds = <String>{};

  Status get status => _status;
  List<NotificationItem> get notifications => List.unmodifiable(_notifications);
  int get unreadCount => _unreadCount;
  bool get hasMore => _hasMore;
  bool get isLoadingMore => _isLoadingMore;
  String? get loadMoreError => _loadMoreError;

  void clearForAccountChange() {
    _generation++;
    _countRequestVersion++;
    _status = Status.uninitialized;
    _notifications = const [];
    _nextCursor = null;
    _hasMore = false;
    _isLoadingMore = false;
    _loadMoreError = null;
    _unreadCount = 0;
    _pendingReadIds.clear();
    if (!_disposed) notifyListeners();
  }

  Future<void> loadNotifications() async {
    if (_disposed || _status.type == StatusType.loading) return;
    final generation = ++_generation;
    _isLoadingMore = false;
    _loadMoreError = null;
    _status = Status.loading;
    notifyListeners();
    final result = await repository.fetchNotifications();
    if (!_isCurrent(generation)) return;
    if (result.isSuccess && result.value != null) {
      _setPage(result.value!, replace: true);
      _status = Status.success;
      await refreshUnreadCount(notify: false);
    } else {
      _status = Status.failure(result.error ?? 'Could not load notifications');
    }
    if (_isCurrent(generation)) notifyListeners();
  }

  Future<void> refresh() async {
    await loadNotifications();
  }

  Future<void> loadMore() async {
    if (_disposed || !_hasMore || _isLoadingMore || _nextCursor == null) return;
    final generation = _generation;
    _isLoadingMore = true;
    _loadMoreError = null;
    notifyListeners();
    final result = await repository.fetchNotifications(cursor: _nextCursor);
    if (!_isCurrent(generation)) return;
    if (result.isSuccess && result.value != null) {
      _setPage(result.value!, replace: false);
    } else {
      _loadMoreError = result.error ?? 'Could not load more notifications';
    }
    _isLoadingMore = false;
    notifyListeners();
  }

  Future<void> markRead(NotificationItem notification) async {
    if (_disposed || notification.isRead || _pendingReadIds.contains(notification.id)) return;
    final generation = _generation;
    _pendingReadIds.add(notification.id);
    final result = await repository.markRead(notification.id);
    _pendingReadIds.remove(notification.id);
    if (_isCurrent(generation) && result.isSuccess) {
      final wasUnread = _notifications.any((item) => item.id == notification.id && !item.isRead);
      _notifications = _notifications
          .map((item) => item.id == notification.id ? item.copyWith(readAt: DateTime.now()) : item)
          .toList(growable: false);
      if (wasUnread && _unreadCount > 0) _unreadCount--;
      _countRequestVersion++;
      notifyListeners();
      await refreshUnreadCount();
    }
  }

  Future<void> markAllRead() async {
    if (_disposed || _unreadCount == 0) return;
    final generation = _generation;
    final result = await repository.markAllRead();
    if (_isCurrent(generation) && result.isSuccess) {
      final now = DateTime.now();
      _notifications = _notifications
          .map((item) => item.isRead ? item : item.copyWith(readAt: now))
          .toList(growable: false);
      _unreadCount = 0;
      _countRequestVersion++;
      notifyListeners();
      await refreshUnreadCount();
    }
  }

  Future<void> refreshUnreadCount({bool notify = true}) async {
    final generation = _generation;
    final requestVersion = _countRequestVersion;
    final result = await repository.fetchUnreadCount();
    if (_isCurrent(generation) && requestVersion == _countRequestVersion && result.isSuccess && result.value != null) {
      _unreadCount = result.value!;
      if (notify) notifyListeners();
    }
  }

  bool _isCurrent(int generation) => !_disposed && generation == _generation;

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
