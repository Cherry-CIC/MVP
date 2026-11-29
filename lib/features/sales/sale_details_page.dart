import 'package:cherry_mvp/features/orders/models/order_summary.dart';
import 'package:cherry_mvp/features/orders/widgets/order_status_timeline.dart';
import 'package:cherry_mvp/features/sales/sales_repository.dart';
import 'package:flutter/material.dart';
import 'dart:io';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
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
          OrderStatusTimeline(order: sale),
          const SizedBox(height: 16),
          _InformationCard(sale: sale),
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
                  if (sale.recipientName.isNotEmpty) Text('Recipient: ${sale.recipientName}'),
                  if (sale.recipientTelephone.isNotEmpty) Text('Phone: ${sale.recipientTelephone}'),
                  if (sale.buyerEmail.isNotEmpty) Text('Buyer email: ${sale.buyerEmail}'),
                  if (sale.trackingUrl.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () => launchUrl(Uri.parse(sale.trackingUrl), mode: LaunchMode.externalApplication),
                      icon: const Icon(Icons.local_shipping_outlined),
                      label: const Text('Track shipment'),
                    ),
                  ],
                  if (sale.shippingLabelAvailable) ...[
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      onPressed: () => _downloadQr(context),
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

  Future<void> _downloadQr(BuildContext context) async {
    final result = await context.read<ISalesRepository>().downloadSaleShippingLabel(sale.id);
    if (!context.mounted) return;
    if (!result.isSuccess || result.value == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.error ?? 'Shipping QR code is not available yet')),
      );
      return;
    }

    final directory = await getApplicationDocumentsDirectory();
    final safeOrderId = sale.id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final file = File('${directory.path}/cherry-$safeOrderId-shipping-qr.pdf');
    await file.writeAsBytes(result.value!, flush: true);
    final opened = await OpenFilex.open(file.path, type: 'application/pdf');
    if (!context.mounted || opened.type == ResultType.done) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(opened.message.isEmpty ? 'QR PDF saved to the app documents' : opened.message)),
    );
  }
}

class _InformationCard extends StatelessWidget {
  final OrderSummary sale;

  const _InformationCard({required this.sale});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Order information', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            _row('Order ID', sale.id),
            if (sale.paymentState.isNotEmpty) _row('Payment', _pretty(sale.paymentState)),
            if (sale.createdAt != null)
              _row('Placed', '${sale.createdAt!.day}/${sale.createdAt!.month}/${sale.createdAt!.year}'),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 96, child: Text(label)),
        Expanded(child: Text(value)),
      ],
    ),
  );

  String _pretty(String value) => value.replaceAll('_', ' ');
}
