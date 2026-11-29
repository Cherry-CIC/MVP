import 'package:cherry_mvp/core/services/network/api_endpoints.dart';
import 'package:cherry_mvp/core/services/network/api_service.dart';
import 'package:cherry_mvp/core/utils/result.dart';
import 'package:cherry_mvp/features/orders/models/order_summary.dart';

abstract interface class ISalesRepository {
  Future<Result<List<OrderSummary>>> fetchSales();
}

final class SalesRepository implements ISalesRepository {
  final ApiService _apiService;

  SalesRepository(this._apiService);

  @override
  Future<Result<List<OrderSummary>>> fetchSales() async {
    try {
      final result = await _apiService.get<dynamic>(ApiEndpoints.mySales);
      if (!result.isSuccess || result.value == null) {
        return Result.failure(result.error ?? 'Could not load your sales');
      }

      final response = result.value;
      if (response is! Map || response['success'] == false) {
        return Result.failure('Could not load your sales');
      }
      final data = response['data'];
      if (data is! Map || data['orders'] is! List) {
        return Result.failure('Could not load your sales');
      }

      final sales = (data['orders'] as List)
          .map(OrderSummary.tryFromOrderJson)
          .whereType<OrderSummary>()
          .toList(growable: false);
      return Result.success(sales);
    } catch (_) {
      return Result.failure('Could not load your sales');
    }
  }
}
