import 'package:cherry_mvp/core/services/network/api_endpoints.dart';
import 'package:cherry_mvp/core/services/network/api_service.dart';
import 'package:cherry_mvp/core/utils/result.dart';
import 'package:cherry_mvp/features/orders/models/order_summary.dart';

abstract interface class ISalesRepository {
  Future<Result<List<OrderSummary>>> fetchSales();
  Future<Result<List<int>>> downloadSaleShippingLabel(String saleId);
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
      if (sales.isEmpty) {
        return Result.success(sales);
      }

      final products = await Future.wait(
        sales.map((sale) => _fetchProductImage(sale.productId)),
      );
      final enrichedSales = <OrderSummary>[];
      for (var index = 0; index < sales.length; index++) {
        final imageUrl = products[index];
        enrichedSales.add(
          imageUrl.isEmpty ? sales[index] : sales[index].copyWith(imageUrl: imageUrl),
        );
      }
      return Result.success(enrichedSales);
    } catch (_) {
      return Result.failure('Could not load your sales');
    }
  }

  Future<String> _fetchProductImage(String productId) async {
    if (productId.trim().isEmpty) {
      return '';
    }

    try {
      final result = await _apiService.get<dynamic>(ApiEndpoints.productById(productId));
      if (!result.isSuccess || result.value is! Map) {
        return '';
      }
      final response = result.value as Map;
      final data = response['data'];
      if (data is! Map) {
        return '';
      }
      final rawImages = data['product_images'] ?? data['images'] ?? data['productImages'];
      if (rawImages is! List) {
        return '';
      }
      for (final image in rawImages) {
        if (image is String && image.trim().isNotEmpty) {
          return image.trim();
        }
      }
    } catch (_) {
      // The sale remains usable when a listing image cannot be loaded.
    }
    return '';
  }

  @override
  Future<Result<List<int>>> downloadSaleShippingLabel(String saleId) async {
    try {
      final result = await _apiService.getBytes(ApiEndpoints.saleShippingLabel(saleId));
      if (!result.isSuccess || result.value == null || result.value!.isEmpty) {
        return Result.failure(result.error ?? 'Shipping QR code is not available yet');
      }
      return Result.success(result.value!);
    } catch (_) {
      return Result.failure('Could not download the shipping QR code');
    }
  }
}
