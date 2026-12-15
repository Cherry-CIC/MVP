import 'package:cherry_mvp/core/utils/status.dart';
import 'package:cherry_mvp/features/orders/widgets/order_card.dart';
import 'package:cherry_mvp/features/sales/sales_view_model.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'sale_details_page.dart';

class SalesPage extends StatefulWidget {
  final VoidCallback onBack;

  const SalesPage({super.key, required this.onBack});

  @override
  State<SalesPage> createState() => _SalesPageState();
}

class _SalesPageState extends State<SalesPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<SalesViewModel>().loadSales();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(onPressed: widget.onBack, icon: const Icon(Icons.arrow_back)),
        title: const Text('Sales'),
      ),
      body: Consumer<SalesViewModel>(
        builder: (context, viewModel, _) {
          if (viewModel.status.type == StatusType.loading && viewModel.sales.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (viewModel.status.type == StatusType.failure && viewModel.sales.isEmpty) {
            return Center(
              child: FilledButton(onPressed: viewModel.loadSales, child: const Text('Retry')),
            );
          }
          if (viewModel.status.type == StatusType.success && viewModel.sales.isEmpty) {
            return RefreshIndicator(
              onRefresh: viewModel.refreshSales,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 220),
                  Center(child: Text('You have no sales yet.')),
                ],
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: viewModel.refreshSales,
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              itemCount: viewModel.sales.length,
              separatorBuilder: (_, _) => const SizedBox(height: 16),
              itemBuilder: (context, index) {
                final sale = viewModel.sales[index];
                return OrderCard(
                  key: ValueKey(sale.id),
                  order: sale,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => SaleDetailsPage(sale: sale)),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
