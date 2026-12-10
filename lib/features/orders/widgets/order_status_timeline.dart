import 'package:cherry_mvp/features/orders/models/order_summary.dart';
import 'package:flutter/material.dart';

class OrderStatusTimeline extends StatelessWidget {
  final OrderSummary order;

  const OrderStatusTimeline({super.key, required this.order});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = order.deliveryState.trim().toLowerCase();
    final isPickupReady = !_isTerminalIssue(state) &&
        (state == 'awaiting_collection' ||
            (order.pickupStatus.trim().toLowerCase() == 'awaiting_collection' &&
                state != 'awaiting_confirmation' &&
                state != 'delivered' &&
                state != 'confirmed'));
    final current = _statusIndex(state, isPickupReady: isPickupReady);
    final steps = [
      'Order placed',
      'Preparing shipment',
      'On the way',
      isPickupReady || order.hasCollectionLocation ? 'Ready to collect' : 'Out for delivery',
      'Delivered',
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Order status', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(
              order.deliveryLabel.isEmpty ? _pretty(state) : order.deliveryLabel,
              style: theme.textTheme.titleLarge,
            ),
            if (_isTerminalIssue(state)) ...[
              const SizedBox(height: 8),
              Text(
                'This order needs attention.',
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ],
            const SizedBox(height: 16),
            ...steps.asMap().entries.map((entry) {
              final index = entry.key;
              final complete = !_isTerminalIssue(state) && index <= current;
              return _StatusStep(
                label: entry.value,
                complete: complete,
                active: index == current && !_isTerminalIssue(state),
                isLast: index == steps.length - 1,
              );
            }),
            if (isPickupReady)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('Your parcel is waiting at the pickup point. Please collect it before the window ends.'),
              ),
            if (state == 'awaiting_confirmation')
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('Your delivery has arrived. Please confirm that you received it.'),
              ),
          ],
        ),
      ),
    );
  }

  int _statusIndex(String state, {bool isPickupReady = false}) {
    if (state == 'confirmed' || state == 'awaiting_confirmation' || state == 'delivered') return 4;
    if (isPickupReady || state == 'awaiting_collection' || state == 'out_for_delivery') return 3;
    if (state == 'shipped') return 2;
    if (state == 'preparing') return 1;
    return 0;
  }

  bool _isTerminalIssue(String state) => state == 'failed' || state == 'cancelled' || state == 'disputed';

  String _pretty(String value) => value
      .replaceAll('_', ' ')
      .split(' ')
      .map((part) => part.isEmpty ? part : '${part[0].toUpperCase()}${part.substring(1)}')
      .join(' ');
}

class _StatusStep extends StatelessWidget {
  final String label;
  final bool complete;
  final bool active;
  final bool isLast;

  const _StatusStep({required this.label, required this.complete, required this.active, required this.isLast});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    // `outline` is intentionally subtle and can become too faint in light mode.
    // Keep inactive labels readable while retaining a softer connector line.
    final color = complete ? colors.primary : colors.onSurfaceVariant;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Icon(complete ? Icons.check_circle : Icons.radio_button_unchecked, size: 20, color: color),
            if (!isLast)
              Container(
                width: 2,
                height: 24,
                color: complete ? color : colors.outlineVariant,
              ),
          ],
        ),
        const SizedBox(width: 12),
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              fontWeight: active ? FontWeight.bold : null,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}
