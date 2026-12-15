import 'dart:async';

import 'package:cherry_mvp/core/widgets/empty_state_card.dart';
import 'package:cherry_mvp/features/notifications/models/notification_item.dart';
import 'package:cherry_mvp/features/notifications/notifications_view_model.dart';
import 'package:cherry_mvp/features/notifications/widgets/notification_tile.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cherry_mvp/core/utils/status.dart';

class NotificationsPage extends StatefulWidget {
  final ValueChanged<NotificationItem>? onNotificationTap;

  const NotificationsPage({super.key, this.onNotificationTap});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<NotificationsViewModel>().loadNotifications();
    });
  }

  void _onScroll() {
    if (!_scrollController.hasClients || _scrollController.position.extentAfter > 240) return;
    final viewModel = context.read<NotificationsViewModel>();
    if (viewModel.hasMore && !viewModel.isLoadingMore && viewModel.loadMoreError == null) {
      unawaited(viewModel.loadMore());
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<NotificationsViewModel>(
      builder: (context, viewModel, _) {
        final showLoading = viewModel.status.type == StatusType.loading && viewModel.notifications.isEmpty;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Notifications'),
            actions: [
              if (viewModel.unreadCount > 0)
                TextButton(
                  onPressed: viewModel.markAllRead,
                  child: const Text('Mark all read'),
                ),
            ],
          ),
          body: showLoading
              ? const Center(child: CircularProgressIndicator())
              : viewModel.status.type == StatusType.failure && viewModel.notifications.isEmpty
              ? _ErrorState(onRetry: viewModel.loadNotifications)
              : viewModel.notifications.isEmpty
              ? const EmptyStateCard(message: 'No notifications yet.')
              : RefreshIndicator(
                  onRefresh: viewModel.refresh,
                  child: ListView.separated(
                    controller: _scrollController,
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: viewModel.notifications.length + (viewModel.hasMore ? 1 : 0),
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      if (index == viewModel.notifications.length) {
                        if (viewModel.loadMoreError != null) {
                          return Padding(
                            padding: const EdgeInsets.all(16),
                            child: Center(
                              child: OutlinedButton(
                                onPressed: viewModel.loadMore,
                                child: const Text('Retry'),
                              ),
                            ),
                          );
                        }
                        return const Padding(
                          padding: EdgeInsets.all(16),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }
                      final notification = viewModel.notifications[index];
                      return NotificationTile(
                        notification: notification,
                        onTap: () {
                          viewModel.markRead(notification);
                          widget.onNotificationTap?.call(notification);
                        },
                      );
                    },
                  ),
                ),
        );
      },
    );
  }
}

class _ErrorState extends StatelessWidget {
  final VoidCallback onRetry;

  const _ErrorState({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('We could not load your notifications.'),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}
