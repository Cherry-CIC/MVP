import 'package:cherry_mvp/features/orders/models/order_summary.dart';
import 'package:cherry_mvp/features/orders/orders_view_model.dart';
import 'package:cherry_mvp/features/orders/widgets/order_status_timeline.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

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
                    OrderStatusTimeline(order: order),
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
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: TextButton.icon(
                onPressed: () async {
                  final choice = await showDialog<_DisputeChoice>(
                    context: context,
                    builder: (_) => const _DisputeDialog(),
                  );
                  if (!context.mounted || choice == null) return;
                  final result = await viewModel.submitOrderDispute(
                    order.id,
                    reason: choice.reason,
                    message: choice.message,
                  );
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        result.isSuccess ? 'Dispute submitted' : result.error ?? 'Could not submit the dispute',
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.report_problem_outlined),
                label: const Text('Raise dispute'),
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
        if (order.trackingUrl.isNotEmpty)
          _InfoAction(label: 'Track shipment', icon: Icons.local_shipping_outlined, url: order.trackingUrl),
        if (order.carrier.isEmpty &&
            order.trackingNumber.isEmpty &&
            order.deliveryAddressSummary.isEmpty &&
            order.trackingUrl.isEmpty)
          const Text('Delivery details will appear here when the shipment is available.'),
      ],
    );
  }
}

class _InfoAction extends StatelessWidget {
  final String label;
  final IconData icon;
  final String url;

  const _InfoAction({required this.label, required this.icon, required this.url});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: OutlinedButton.icon(
          onPressed: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
          icon: Icon(icon),
          label: Text(label),
        ),
      ),
    );
  }
}

class _DisputeChoice {
  final String reason;
  final String message;

  const _DisputeChoice({required this.reason, required this.message});
}

class _DisputeDialog extends StatefulWidget {
  const _DisputeDialog();

  @override
  State<_DisputeDialog> createState() => _DisputeDialogState();
}

class _DisputeDialogState extends State<_DisputeDialog> {
  String _reason = 'wrong_item';
  final TextEditingController _messageController = TextEditingController();

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Raise dispute'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _reason,
              items: const [
                DropdownMenuItem(value: 'wrong_item', child: Text('Wrong item')),
                DropdownMenuItem(value: 'item_not_as_described', child: Text('Item not as described')),
                DropdownMenuItem(value: 'item_arrived_damaged', child: Text('Item arrived damaged')),
                DropdownMenuItem(value: 'something_else', child: Text('Something else')),
              ],
              onChanged: (value) => setState(() => _reason = value ?? _reason),
              decoration: const InputDecoration(labelText: 'Reason'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _messageController,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Tell us what went wrong',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(
            _DisputeChoice(reason: _reason, message: _messageController.text),
          ),
          child: const Text('Submit'),
        ),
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
