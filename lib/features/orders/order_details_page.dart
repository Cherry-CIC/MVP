import 'package:cherry_mvp/features/orders/models/order_summary.dart';
import 'package:cherry_mvp/features/orders/orders_view_model.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class OrderDetailsPage extends StatelessWidget {
  final String orderId;
  final OrdersViewModel? viewModel;

  const OrderDetailsPage({super.key, required this.orderId, this.viewModel});

  @override
  Widget build(BuildContext context) {
    final orders = viewModel ?? context.read<OrdersViewModel>();
    return ChangeNotifierProvider<OrdersViewModel>.value(
      value: orders,
      child: _OrderDetailsView(orderId: orderId),
    );
  }
}

class _OrderDetailsView extends StatelessWidget {
  final String orderId;

  const _OrderDetailsView({required this.orderId});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<OrdersViewModel>();
    final order = viewModel.orders.cast<OrderSummary?>().firstWhere(
      (item) => item?.id == orderId,
      orElse: () => null,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Order details')),
      body: order == null
          ? const Center(child: Text('This order is no longer available.'))
          : SafeArea(
              child: RefreshIndicator(
                onRefresh: viewModel.refreshOrders,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                  children: [
                    _OrderHero(order: order),
                    const SizedBox(height: 16),
                    _StatusPanel(order: order),
                    const SizedBox(height: 16),
                    if (_canConfirm(order)) ...[
                      _ConfirmationPanel(order: order, viewModel: viewModel),
                      const SizedBox(height: 16),
                    ],
                    _OrderInformation(order: order),
                    const SizedBox(height: 16),
                    _DeliveryInformation(order: order),
                  ],
                ),
              ),
            ),
    );
  }

  bool _canConfirm(OrderSummary order) {
    final state = order.deliveryState.trim().toLowerCase();
    return state == 'awaiting_confirmation' || state == 'delivered';
  }
}

class _OrderHero extends StatelessWidget {
  final OrderSummary order;

  const _OrderHero({required this.order});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (order.imageUrl.isNotEmpty)
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(order.imageUrl, width: 96, height: 96, fit: BoxFit.cover),
              )
            else
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.shopping_bag_outlined, size: 36),
              ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(order.productName, style: theme.textTheme.titleLarge),
                  const SizedBox(height: 8),
                  Text('Order ${_shortId(order.id)}', style: theme.textTheme.bodySmall),
                  const SizedBox(height: 8),
                  Text(
                    _formatMoney(order.totalAmountMinor ?? order.itemPriceMinor, order.currency),
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _shortId(String value) => value.length <= 12 ? value : value.substring(0, 12);

  String _formatMoney(int? minor, String currency) {
    if (minor == null) return 'Price unavailable';
    return '${currency.isEmpty ? 'GBP' : currency} ${(minor / 100).toStringAsFixed(2)}';
  }
}

class _StatusPanel extends StatelessWidget {
  final OrderSummary order;

  const _StatusPanel({required this.order});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final current = _statusIndex(order.deliveryState);
    final steps = const [
      ('pending', 'Order placed'),
      ('preparing', 'Preparing shipment'),
      ('shipped', 'On the way'),
      ('out_for_delivery', 'Out for delivery'),
      ('delivered', 'Delivered'),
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
              order.deliveryLabel.isEmpty ? _pretty(order.deliveryState) : order.deliveryLabel,
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            ...steps.asMap().entries.map((entry) {
              final index = entry.key;
              final step = entry.value;
              final complete = index <= current;
              return _StatusStep(
                label: step.$2,
                complete: complete,
                active: index == current,
                isLast: index == steps.length - 1,
              );
            }),
            if (order.deliveryState == 'awaiting_confirmation')
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('Your delivery has arrived. Please confirm that you received it.'),
              ),
          ],
        ),
      ),
    );
  }

  int _statusIndex(String raw) {
    final state = raw.trim().toLowerCase();
    if (state == 'confirmed') return 4;
    if (state == 'awaiting_confirmation' || state == 'delivered') return 4;
    if (state == 'out_for_delivery') return 3;
    if (state == 'shipped') return 2;
    if (state == 'preparing') return 1;
    return 0;
  }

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
    final color = complete ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.outline;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Icon(complete ? Icons.check_circle : Icons.radio_button_unchecked, size: 20, color: color),
            if (!isLast) Container(width: 2, height: 24, color: complete ? color : color.withValues(alpha: .35)),
          ],
        ),
        const SizedBox(width: 12),
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.bodyLarge?.copyWith(fontWeight: active ? FontWeight.bold : null, color: color),
          ),
        ),
      ],
    );
  }
}

class _ConfirmationPanel extends StatelessWidget {
  final OrderSummary order;
  final OrdersViewModel viewModel;

  const _ConfirmationPanel({required this.order, required this.viewModel});

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Theme.of(context).colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Action needed', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            const Text('Please confirm that you received this order.'),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () async {
                  final result = await viewModel.confirmOrderReceived(order.id);
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        result.isSuccess ? 'Receipt confirmed' : result.error ?? 'Could not confirm this order',
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.check),
                label: const Text('Confirm receipt'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrderInformation extends StatelessWidget {
  final OrderSummary order;

  const _OrderInformation({required this.order});

  @override
  Widget build(BuildContext context) {
    return _InformationCard(
      title: 'Order information',
      children: [
        _InfoRow(label: 'Order ID', value: order.id),
        if (order.paymentState.isNotEmpty) _InfoRow(label: 'Payment', value: _pretty(order.paymentState)),
        if (order.createdAt != null) _InfoRow(label: 'Placed', value: _date(order.createdAt!)),
        if (order.condition.isNotEmpty) _InfoRow(label: 'Condition', value: order.condition),
      ],
    );
  }

  String _pretty(String value) => value.replaceAll('_', ' ');
  String _date(DateTime value) => '${value.day}/${value.month}/${value.year}';
}

class _DeliveryInformation extends StatelessWidget {
  final OrderSummary order;

  const _DeliveryInformation({required this.order});

  @override
  Widget build(BuildContext context) {
    return _InformationCard(
      title: 'Delivery details',
      children: [
        if (order.carrier.isNotEmpty) _InfoRow(label: 'Carrier', value: order.carrier),
        if (order.shipmentStatus.isNotEmpty) _InfoRow(label: 'Shipment status', value: order.shipmentStatus),
        if (order.trackingNumber.isNotEmpty) _InfoRow(label: 'Tracking number', value: order.trackingNumber),
        if (order.deliveryAddressSummary.isNotEmpty)
          _InfoRow(label: 'Delivery address', value: order.deliveryAddressSummary),
        if (order.carrier.isEmpty && order.trackingNumber.isEmpty && order.deliveryAddressSummary.isEmpty)
          const Text('Delivery details will appear here when the shipment is available.'),
      ],
    );
  }
}

class _InformationCard extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const _InformationCard({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 132, child: Text(label, style: Theme.of(context).textTheme.bodySmall)),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
