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
        final product = products[index];
        enrichedSales.add(
          product.isEmpty
              ? sales[index]
              : sales[index].copyWith(
                  imageUrl: product.imageUrl,
                  size: product.size,
                ),
        );
      }
      return Result.success(enrichedSales);
    } catch (_) {
      return Result.failure('Could not load your sales');
    }
  }

  Future<_SaleProductDetails> _fetchProductImage(String productId) async {
    if (productId.trim().isEmpty) {
      return const _SaleProductDetails.empty();
    }

    try {
      final result = await _apiService.get<dynamic>(ApiEndpoints.productById(productId));
      if (!result.isSuccess || result.value is! Map) {
        return const _SaleProductDetails.empty();
      }
      final response = result.value as Map;
      final data = response['data'];
      if (data is! Map) {
        return const _SaleProductDetails.empty();
      }
      final rawImages = data['product_images'] ?? data['images'] ?? data['productImages'];
      var imageUrl = '';
      if (rawImages is List) {
        for (final image in rawImages) {
          if (image is String && image.trim().isNotEmpty) {
            imageUrl = image.trim();
            break;
          }
        }
      }
      final size = data['size'] is String ? (data['size'] as String).trim() : '';
      return _SaleProductDetails(imageUrl: imageUrl, size: size);
    } catch (_) {
      // The sale remains usable when a listing image cannot be loaded.
    }
    return const _SaleProductDetails.empty();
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

final class _SaleProductDetails {
  final String imageUrl;
  final String size;

  const _SaleProductDetails({required this.imageUrl, required this.size});

  const _SaleProductDetails.empty() : imageUrl = '', size = '';

  bool get isEmpty => imageUrl.isEmpty && size.isEmpty;
}
