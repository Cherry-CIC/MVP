import 'package:cherry_mvp/core/utils/status.dart';
import 'package:cherry_mvp/features/orders/models/order_summary.dart';
import 'package:cherry_mvp/features/sales/sales_repository.dart';
import 'package:flutter/foundation.dart';

class SalesViewModel extends ChangeNotifier {
  final ISalesRepository repository;
  Status _status = Status.uninitialized;
  List<OrderSummary> _sales = const [];
  bool _isDisposed = false;

  SalesViewModel({required this.repository});

  Status get status => _status;
  List<OrderSummary> get sales => List.unmodifiable(_sales);

  Future<void> loadSales() async {
    if (_isDisposed) return;
    _status = Status.loading;
    notifyListeners();
    final result = await repository.fetchSales();
    if (_isDisposed) return;
    if (result.isSuccess && result.value != null) {
      _sales = List.unmodifiable(result.value!);
      _status = Status.success;
    } else {
      _status = Status.failure(result.error ?? 'Could not load your sales');
    }
    notifyListeners();
  }

  Future<void> refreshSales() => loadSales();

  @override
  void dispose() {
    _isDisposed = true;
    _sales = const [];
    super.dispose();
  }
}
