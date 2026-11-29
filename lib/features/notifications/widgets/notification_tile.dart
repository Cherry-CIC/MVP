import 'package:cherry_mvp/features/notifications/models/notification_item.dart';
import 'package:flutter/material.dart';

class NotificationTile extends StatelessWidget {
  final NotificationItem notification;
  final VoidCallback onTap;

  const NotificationTile({super.key, required this.notification, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: notification.isRead ? colors.surface : colors.primaryContainer,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: colors.primary.withValues(alpha: 0.12),
                child: Icon(_iconFor(notification.type), color: colors.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(notification.title, style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: 4),
                    Text(notification.body, style: Theme.of(context).textTheme.bodyMedium),
                    const SizedBox(height: 6),
                    Text(_relativeTime(notification.createdAt), style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
              if (!notification.isRead)
                Padding(
                  padding: const EdgeInsets.only(left: 8, top: 6),
                  child: CircleAvatar(radius: 4, backgroundColor: colors.primary),
                ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _iconFor(String type) {
    switch (type) {
      case 'shipping':
        return Icons.local_shipping_outlined;
      case 'dispute':
        return Icons.report_problem_outlined;
      case 'refund':
        return Icons.currency_pound;
      case 'order':
        return Icons.shopping_bag_outlined;
      default:
        return Icons.notifications_none;
    }
  }

  String _relativeTime(DateTime value) {
    final localValue = value.toLocal();
    final difference = DateTime.now().difference(localValue);
    if (difference.inMinutes < 1) return 'Just now';
    if (difference.inHours < 1) return '${difference.inMinutes}m ago';
    if (difference.inDays < 1) return '${difference.inHours}h ago';
    if (difference.inDays < 7) return '${difference.inDays}d ago';
    return '${localValue.day}/${localValue.month}/${localValue.year}';
  }
}
