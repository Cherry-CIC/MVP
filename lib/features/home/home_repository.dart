import 'package:cherry_mvp/features/categories/catalogue_filter.dart';
import 'package:cherry_mvp/features/categories/listing_choice.dart';
import 'package:cherry_mvp/core/models/model.dart';
import 'package:cherry_mvp/core/services/network/api_endpoints.dart';
import 'package:cherry_mvp/core/services/network/api_service.dart';
import 'package:cherry_mvp/core/services/safe_log.dart';
import 'package:cherry_mvp/core/utils/utils.dart';
import 'home_model.dart';

abstract class IHomeRepository {
  Future<Result<ProductPage>> fetchProducts({
    int limit = 20,
    String? cursor,
    String? search,
    String? categoryId,
  });
}

final class ProductPage {
  final List<Product> products;
  final int limit;
  final String? nextCursor;
  final bool hasMore;

  const ProductPage({
    required this.products,
    required this.limit,
    required this.nextCursor,
    required this.hasMore,
  });
}

abstract interface class CatalogueSearch {
  Future<Result<ProductPage>> searchCatalogue({
    required ListingChoice? choice,
    required CatalogueFilter filters,
    required String query,
    String? cursor,
  });
}

final class HomeRepository implements IHomeRepository, CatalogueSearch {
  /// Error code for a recommended feed bookmark that the server no longer accepts
  /// (expired after about an hour, invalid, or the feed is gone). Home restarts from page one.
  static const String recommendedFeedExpiredCode = 'recommended_feed_expired';

  // Bookmarks from the recommended feed carry this prefix, so the next page goes back to the same feed.
  static const String _recommendedCursorPrefix = 'recommended:';
  static const Set<int> _recommendedRestartStatuses = {400, 404, 410};

  final ApiService _apiService;
  final String? Function() _currentUserIdProvider;

  HomeRepository(
    this._apiService, {
    String? Function()? currentUserIdProvider,
    bool guestBrowsingEnabled = false,
  })  : _currentUserIdProvider = currentUserIdProvider ?? (() => null),
        _guestBrowsingEnabled = guestBrowsingEnabled;

  final bool _guestBrowsingEnabled;

  @override
  Future<Result<ProductPage>> fetchProducts({
    int limit = 20,
    String? cursor,
    String? search,
    String? categoryId,
  }) async {
    try {
      SafeLog.event(AppLogEvent.homeProductsLoadStarted);
      final userId = _currentUserIdProvider()?.trim();
      final isSignedIn = userId != null && userId.isNotEmpty;
      final trimmedSearch = search?.trim() ?? '';
      final trimmedCategoryId = categoryId?.trim() ?? '';
      final hasCursor = cursor != null && cursor.isNotEmpty;
      final isBrowsingAll = trimmedSearch.isEmpty && trimmedCategoryId.isEmpty;

      // Next page of a recommended feed: only for the signed-in Home "All" feed that made it.
      if (hasCursor && cursor.startsWith(_recommendedCursorPrefix)) {
        if (!isSignedIn || !isBrowsingAll) {
          SafeLog.event(
            AppLogEvent.homeProductsLoadFailed,
            level: SafeLogLevel.warning,
          );
          return Result.failure(
            'Recommended feed is not available',
            errorCode: recommendedFeedExpiredCode,
          );
        }
        final page = await _loadPage(
          ApiEndpoints.productsRecommended,
          limit: limit,
          cursor: cursor.substring(_recommendedCursorPrefix.length),
          recommended: true,
        );
        final result = page.result;
        if (!result.isSuccess && _recommendedRestartStatuses.contains(result.statusCode)) {
          return Result.failure(
            result.error ?? 'Recommended feed expired',
            statusCode: result.statusCode,
            errorCode: recommendedFeedExpiredCode,
          );
        }
        return result;
      }

      // First page of Home "All" for a signed-in user: personalised feed.
      // Guests never call it, and categories and search use the catalogue, because the
      // recommended feed ignores them.
      if (isSignedIn && !hasCursor && isBrowsingAll) {
        final page = await _loadPage(
          ApiEndpoints.productsRecommended,
          limit: limit,
          recommended: true,
        );
        final result = page.result;
        final isEmptyFeed = result.isSuccess && result.value!.products.isEmpty && !result.value!.hasMore;
        if ((result.isSuccess && !isEmptyFeed) || !page.canFallBack) {
          return result;
        }
        // The personalised feed failed or had nothing: show the normal catalogue instead.
        SafeLog.event(
          AppLogEvent.homeRecommendedFallback,
          level: SafeLogLevel.warning,
        );
      }

      final page = await _loadPage(
        !isSignedIn && _guestBrowsingEnabled
            ? ApiEndpoints.publicProductsWithDetails
            : ApiEndpoints.productsWithDetails,
        limit: limit,
        cursor: hasCursor ? cursor : null,
        search: trimmedSearch,
        categoryId: trimmedCategoryId,
      );
      return page.result;
    } catch (_) {
      SafeLog.event(
        AppLogEvent.homeProductsLoadFailed,
        level: SafeLogLevel.severe,
      );
      return Result.failure('Exception during product fetch');
    }
  }

  @override
  Future<Result<ProductPage>> searchCatalogue({
    required ListingChoice? choice,
    required CatalogueFilter filters,
    required String query,
    String? cursor,
  }) async {
    final signedIn = _currentUserIdProvider()?.trim().isNotEmpty ?? false;
    final sciFi =
        RegExp(r'^(sci[- ]?fi|science fiction)$', caseSensitive: false).hasMatch(query) &&
        (choice == null || choice.root == 'books');
    final path = choice?.path;
    final response = await _loadPage(
      !signedIn && _guestBrowsingEnabled ? ApiEndpoints.publicProductsWithDetails : ApiEndpoints.productsWithDetails,
      limit: 20,
      cursor: cursor,
      search: sciFi ? '' : query,
      categoryId: filters.includeUnisex ? '' : choice?.parent.id ?? '',
      subcategoryId: filters.includeUnisex || path == 'maternity' || path == 'school'
          ? null
          : choice?.hasShortcuts == true
          ? choice!.branch
          : path,
      catalogue: true,
    );
    final page = response.result.value;
    if (page == null) return response.result;
    if (page.hasMore && ((page.nextCursor?.trim().isEmpty ?? true) || page.nextCursor == cursor)) {
      return Result.failure('Could not confirm the next page.');
    }
    // Keep label ranges and other refinements local to avoid new index
    // combinations. The view model continues through empty pages.
    return Result.success(
      ProductPage(
        products: page.products
            .where(
              (p) =>
                  (!sciFi ||
                      p.subcategoryId == 'fiction/science-fiction' ||
                      p.name.toLowerCase().contains(query.toLowerCase()) ||
                      p.description.toLowerCase().contains(query.toLowerCase())) &&
                  filters.matches(p, choice),
            )
            .toList(),
        limit: page.limit,
        nextCursor: page.nextCursor,
        hasMore: page.hasMore,
      ),
    );
  }

  /// Loads one page. [canFallBack] is false when the server was not reached (offline or timeout)
  /// or the user is not signed in (401): the catalogue would fail the same way.
  Future<({Result<ProductPage> result, bool canFallBack})> _loadPage(
    String endpoint, {
    required int limit,
    String? cursor,
    String search = '',
    String categoryId = '',
    String? subcategoryId,
    bool catalogue = false,
    bool recommended = false,
  }) async {
    final result = await _apiService.get(
      endpoint,
      queryParameters: {
        'limit': limit,
        'cursor': ?cursor,
        if (search.isNotEmpty) 'search': search,
        if (categoryId.isNotEmpty) 'categoryId': categoryId,
        if (subcategoryId != null && subcategoryId.isNotEmpty) 'subcategoryId': subcategoryId,
      },
    );

    if (!result.isSuccess || result.value == null) {
      SafeLog.event(
        AppLogEvent.homeProductsLoadFailed,
        level: SafeLogLevel.warning,
      );
      final statusCode = result.statusCode;
      return (
        result: Result<ProductPage>.failure(
          result.error ?? 'Products API request failed',
          statusCode: statusCode,
          errorCode: result.errorCode,
        ),
        canFallBack: statusCode != null && statusCode != 401,
      );
    }

    final data = result.value;
    if (data is Map<String, dynamic> && data['success'] == false) {
      SafeLog.event(
        AppLogEvent.homeProductsResponseInvalid,
        level: SafeLogLevel.warning,
      );
      return (
        result: Result<ProductPage>.failure(
          'Products API returned an unsuccessful response',
        ),
        canFallBack: true,
      );
    }

    final jsonList = _extractProductList(data);
    if (jsonList == null) {
      SafeLog.event(
        AppLogEvent.homeProductsResponseInvalid,
        level: SafeLogLevel.warning,
      );
      return (
        result: Result<ProductPage>.failure('Unexpected products response structure'),
        canFallBack: true,
      );
    }

    final List<Product> products = [];
    for (int i = 0; i < jsonList.length; i++) {
      try {
        final json = Map<String, dynamic>.from(jsonList[i] as Map);
        json['description'] ??= '';
        final product = Product.fromJson(json);
        products.add(product);
      } catch (_) {
        SafeLog.event(
          AppLogEvent.homeProductParseFailed,
          level: SafeLogLevel.warning,
        );
      }
    }

    if (catalogue && jsonList.isNotEmpty && products.isEmpty) {
      return (result: Result<ProductPage>.failure('Could not read listings.'), canFallBack: false);
    }
    SafeLog.count(AppLogEvent.homeProductsLoadSucceeded, products.length);
    final meta = _extractMeta(data);
    final nextCursor = meta.nextCursor;
    return (
      result: Result.success(
        ProductPage(
          products: excludeCurrentSellerProducts(
            products,
            _currentUserIdProvider(),
          ),
          limit: meta.limit ?? limit,
          nextCursor: recommended && nextCursor != null && nextCursor.isNotEmpty
              ? '$_recommendedCursorPrefix$nextCursor'
              : nextCursor,
          hasMore: meta.hasMore,
        ),
      ),
      canFallBack: true,
    );
  }

  List<dynamic>? _extractProductList(dynamic data) {
    if (data is List) {
      return data;
    }

    if (data is Map<String, dynamic>) {
      final directData = data['data'];
      if (directData is List) {
        return directData;
      }

      if (directData is Map<String, dynamic>) {
        final nestedProducts = directData['products'];
        if (nestedProducts is List) {
          return nestedProducts;
        }
      }

      final directProducts = data['products'];
      if (directProducts is List) {
        return directProducts;
      }
    }

    return null;
  }

  _ProductMeta _extractMeta(dynamic data) {
    if (data is! Map<String, dynamic>) {
      return const _ProductMeta();
    }

    final meta = data['meta'];
    if (meta is! Map<String, dynamic>) {
      return const _ProductMeta();
    }

    return _ProductMeta(
      limit: _parseInt(meta['limit']),
      nextCursor: meta['nextCursor'] is String
          ? meta['nextCursor'] as String
          : null,
      hasMore: meta['hasMore'] == true,
    );
  }

  int? _parseInt(dynamic value) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    if (value is String) {
      return int.tryParse(value);
    }
    return null;
  }
}

final class HomeRepositoryMock implements IHomeRepository {
  final String? Function() _currentUserIdProvider;

  HomeRepositoryMock({String? Function()? currentUserIdProvider})
    : _currentUserIdProvider = currentUserIdProvider ?? (() => null);

  @override
  Future<Result<ProductPage>> fetchProducts({
    int limit = 20,
    String? cursor,
    String? search,
    String? categoryId,
  }) async {
    return Result.success(
      ProductPage(
        products: excludeCurrentSellerProducts(
          dummyProducts,
          _currentUserIdProvider(),
        ).take(limit).toList(),
        limit: limit,
        nextCursor: null,
        hasMore: false,
      ),
    );
  }
}

List<Product> excludeCurrentSellerProducts(
  Iterable<Product> products,
  String? currentUserId,
) {
  final normalizedUserId = currentUserId?.trim();
  if (normalizedUserId == null || normalizedUserId.isEmpty) {
    return products.toList();
  }

  return products
      .where((product) => product.userId?.trim() != normalizedUserId)
      .toList();
}

final class _ProductMeta {
  final int? limit;
  final String? nextCursor;
  final bool hasMore;

  const _ProductMeta({this.limit, this.nextCursor, this.hasMore = false});
}
