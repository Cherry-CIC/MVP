import 'package:cherry_mvp/features/orders/models/order_summary.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class SaleDetailsPage extends StatelessWidget {
  final OrderSummary sale;

  const SaleDetailsPage({super.key, required this.sale});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Sale details')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.sell_outlined),
              title: Text(sale.productName),
              subtitle: Text('Order ${_shortId(sale.id)}'),
              trailing: Text(_money(sale.totalAmountMinor, sale.currency), style: theme.textTheme.titleSmall),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Order status', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Text(sale.deliveryLabel.isEmpty ? _pretty(sale.deliveryState) : sale.deliveryLabel),
                  if (sale.shipmentStatus.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text('Shipment: ${_pretty(sale.shipmentStatus)}'),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Delivery details', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  if (sale.carrier.isNotEmpty) Text('Carrier: ${sale.carrier}'),
                  if (sale.trackingNumber.isNotEmpty) Text('Tracking: ${sale.trackingNumber}'),
                  if (sale.deliveryAddressSummary.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(sale.deliveryAddressSummary),
                  ],
                  if (sale.trackingUrl.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () => launchUrl(Uri.parse(sale.trackingUrl), mode: LaunchMode.externalApplication),
                      icon: const Icon(Icons.local_shipping_outlined),
                      label: const Text('Track shipment'),
                    ),
                  ],
                  if (sale.labelUrl.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      onPressed: () => launchUrl(Uri.parse(sale.labelUrl), mode: LaunchMode.externalApplication),
                      icon: const Icon(Icons.qr_code_2),
                      label: const Text('Open shipping label / QR code'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _shortId(String value) => value.length <= 12 ? value : value.substring(0, 12);
  String _money(int? minor, String currency) => minor == null
      ? 'Price unavailable'
      : '${currency.isEmpty ? 'GBP' : currency} ${(minor / 100).toStringAsFixed(2)}';
  String _pretty(String value) => value
      .replaceAll('_', ' ')
      .split(' ')
      .map((part) => part.isEmpty ? part : '${part[0].toUpperCase()}${part.substring(1)}')
      .join(' ');
}
