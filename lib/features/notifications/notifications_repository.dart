import 'package:cherry_mvp/core/services/network/api_endpoints.dart';
import 'package:cherry_mvp/core/services/network/api_service.dart';
import 'package:cherry_mvp/core/utils/result.dart';
import 'package:cherry_mvp/features/notifications/models/notification_item.dart';

class NotificationPageResult {
  final List<NotificationItem> notifications;
  final String? nextCursor;
  final bool hasMore;

  const NotificationPageResult({
    required this.notifications,
    required this.nextCursor,
    required this.hasMore,
  });
}

abstract class INotificationsRepository {
  Future<Result<NotificationPageResult>> fetchNotifications({String? cursor});
  Future<Result<int>> fetchUnreadCount();
  Future<Result<void>> markRead(String notificationId);
  Future<Result<void>> markAllRead();
}

final class NotificationsRepository implements INotificationsRepository {
  final ApiService _apiService;

  NotificationsRepository(this._apiService);

  @override
  Future<Result<NotificationPageResult>> fetchNotifications({String? cursor}) async {
    final result = await _apiService.get<dynamic>(
      ApiEndpoints.notifications,
      queryParameters: {
        'limit': 20,
        if (cursor != null) 'cursor': cursor,
      },
    );
    if (!result.isSuccess || result.value is! Map) {
      return Result.failure(result.error ?? 'Could not load notifications');
    }

    final response = result.value as Map;
    final data = response['data'];
    final meta = response['meta'];
    final rawNotifications = data is Map ? data['notifications'] : null;
    if (rawNotifications is! List) {
      return Result.failure('Could not load notifications');
    }

    final notifications = rawNotifications
        .whereType<Map>()
        .map((item) => NotificationItem.fromJson(Map<String, dynamic>.from(item)))
        .toList(growable: false);
    return Result.success(
      NotificationPageResult(
        notifications: notifications,
        nextCursor: meta is Map ? meta['nextCursor']?.toString() : null,
        hasMore: meta is Map && meta['hasMore'] == true,
      ),
    );
  }

  @override
  Future<Result<int>> fetchUnreadCount() async {
    final result = await _apiService.get<dynamic>(ApiEndpoints.notificationUnreadCount);
    if (!result.isSuccess || result.value is! Map) {
      return Result.failure(result.error ?? 'Could not load notification count');
    }
    final data = (result.value as Map)['data'];
    final count = data is Map ? data['count'] : null;
    return count is num ? Result.success(count.toInt()) : Result.failure('Could not load notification count');
  }

  @override
  Future<Result<void>> markRead(String notificationId) async {
    final result = await _apiService.post<dynamic>(ApiEndpoints.notificationRead(notificationId));
    return result.isSuccess
        ? Result.success(null)
        : Result.failure(result.error ?? 'Could not mark notification as read');
  }

  @override
  Future<Result<void>> markAllRead() async {
    final result = await _apiService.post<dynamic>(ApiEndpoints.notificationReadAll);
    return result.isSuccess
        ? Result.success(null)
        : Result.failure(result.error ?? 'Could not mark notifications as read');
  }
}
