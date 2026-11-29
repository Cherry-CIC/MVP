import 'package:cherry_mvp/core/utils/result.dart';
import 'package:cherry_mvp/features/notifications/models/notification_item.dart';
import 'package:cherry_mvp/features/notifications/notifications_repository.dart';
import 'package:cherry_mvp/features/notifications/notifications_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeNotificationsRepository implements INotificationsRepository {
  final List<NotificationItem> items;
  int unreadCount;
  int fetchPageCalls = 0;
  String? lastCursor;
  String? markedReadId;
  int markAllReadCalls = 0;

  _FakeNotificationsRepository({required this.items, this.unreadCount = 0});

  @override
  Future<Result<NotificationPageResult>> fetchNotifications({String? cursor}) async {
    fetchPageCalls += 1;
    lastCursor = cursor;
    return Result.success(
      NotificationPageResult(
        notifications: items,
        nextCursor: null,
        hasMore: false,
      ),
    );
  }

  @override
  Future<Result<int>> fetchUnreadCount() async => Result.success(unreadCount);

  @override
  Future<Result<void>> markRead(String notificationId) async {
    markedReadId = notificationId;
    unreadCount = unreadCount > 0 ? unreadCount - 1 : 0;
    return Result.success(null);
  }

  @override
  Future<Result<void>> markAllRead() async {
    markAllReadCalls += 1;
    unreadCount = 0;
    return Result.success(null);
  }
}

NotificationItem _notification({String id = 'notification-1', DateTime? readAt}) {
  return NotificationItem(
    id: id,
    type: 'shipping',
    title: 'Order update',
    body: 'Your order has shipped.',
    data: const {'orderId': 'order-1'},
    createdAt: DateTime(2026, 1, 1),
    readAt: readAt,
  );
}

void main() {
  test('loads notifications and unread count', () async {
    final repository = _FakeNotificationsRepository(
      items: [_notification()],
      unreadCount: 1,
    );
    final viewModel = NotificationsViewModel(repository: repository);

    await viewModel.loadNotifications();

    expect(viewModel.notifications, hasLength(1));
    expect(viewModel.unreadCount, 1);
    expect(viewModel.notifications.single.isRead, isFalse);
    expect(repository.fetchPageCalls, 1);
  });

  test('marking a notification read updates the local inbox and badge', () async {
    final repository = _FakeNotificationsRepository(
      items: [_notification()],
      unreadCount: 1,
    );
    final viewModel = NotificationsViewModel(repository: repository);
    await viewModel.loadNotifications();

    await viewModel.markRead(viewModel.notifications.single);

    expect(repository.markedReadId, 'notification-1');
    expect(viewModel.notifications.single.isRead, isTrue);
    expect(viewModel.unreadCount, 0);
  });

  test('mark all read updates every loaded notification', () async {
    final repository = _FakeNotificationsRepository(
      items: [
        _notification(),
        _notification(id: 'notification-2'),
      ],
      unreadCount: 2,
    );
    final viewModel = NotificationsViewModel(repository: repository);
    await viewModel.loadNotifications();

    await viewModel.markAllRead();

    expect(repository.markAllReadCalls, 1);
    expect(viewModel.unreadCount, 0);
    expect(viewModel.notifications.every((item) => item.isRead), isTrue);
  });
}
