import 'package:cherry_mvp/core/models/product.dart';
import 'package:cherry_mvp/core/services/network/api_endpoints.dart';
import 'package:cherry_mvp/core/services/network/api_service.dart';
import 'package:cherry_mvp/core/utils/result.dart';
import 'package:cherry_mvp/features/charity_page/charity_model.dart';
import 'package:cherry_mvp/features/products/blocked_users.dart';
import 'package:cherry_mvp/features/products/deleted_listings.dart';
import 'package:firebase_auth/firebase_auth.dart';

typedef LikedProductsPageListener = void Function(List<Product> products);

/// Valid rows can restore likes, but missing rows cannot prove an unlike.
final class PartialLikedProducts extends Result<List<Product>> {
  PartialLikedProducts(List<Product> products) : super.success(products);
}

final class ProductLikeUpdate {
  const ProductLikeUpdate({required this.liked, required this.likes});

  final bool liked;
  final int likes;
}

final class CharityLikeUpdate {
  const CharityLikeUpdate({
    required this.liked,
    required this.likes,
    this.charity,
  });

  final bool liked;
  final int likes;
  final Charity? charity;
}

class ProductRepository {
  ProductRepository(
    this._apiService, {
    this.deletedListings,
    this.blockedUsers,
    FirebaseAuth? firebaseAuth,
    bool guestBrowsingEnabled = false,
  })  : _firebaseAuth = firebaseAuth,
        _guestBrowsingEnabled = guestBrowsingEnabled;

  static const int _likedProductsPageLimit = 50;
  static const int _likedCharitiesPageLimit = 50;
  static const String _loadFailureMessage =
      'We couldn’t load your liked items.';
  static const String _loadCharitiesFailureMessage =
      'We couldn’t load your liked charities.';

  final ApiService _apiService;
  final DeletedListings? deletedListings;
  final BlockedUsers? blockedUsers;
  final FirebaseAuth? _firebaseAuth;
  final bool _guestBrowsingEnabled;

  bool get _isGuest => _guestBrowsingEnabled &&
      (_firebaseAuth ?? FirebaseAuth.instance).currentUser == null;

  Future<Result<Product>> fetchProduct(String productId) =>
      _fetchProduct(productId, publicOnly: false);

  // Recheck availability after sign-in, including the buyer's block list.
  Future<Result<Product>> fetchPublicProduct(String productId) =>
      _fetchProduct(productId, publicOnly: true);

  Future<Result<Product>> _fetchProduct(String productId, {required bool publicOnly}) async {
    final validationError = _validateProductId(productId);
    if (validationError != null) {
      return Result.failure(validationError);
    }
    if (deletedListings?.contains(productId) ?? false) {
      return _deletedListingFailure();
    }

    const failureMessage = 'We couldn’t load this listing.';

    try {
      final isGuest = _isGuest;
      final blockedHydration = isGuest ? null : blockedUsers?.ensureHydrated();
      final visibilityRead = deletedListings?.beginRead();
      final result = await _apiService.get<dynamic>(
        isGuest || publicOnly
            ? ApiEndpoints.publicProductWithDetailsById(productId)
            : ApiEndpoints.productWithDetailsById(productId),
      );
      if (blockedHydration != null) {
        await blockedHydration;
      }
      // A response which started before deletion must not restore the listing.
      if (deletedListings?.contains(productId) ?? false) {
        return _deletedListingFailure();
      }
      if (!isGuest && blockedUsers != null && !blockedUsers!.isAuthoritative) {
        return Result.failure(failureMessage);
      }
      if (!result.isSuccess) {
        return Result.failure(
          result.error ?? failureMessage,
          statusCode: result.statusCode,
          errorCode: result.errorCode,
        );
      }

      final response = result.value;
      if (response is! Map || response['success'] != true) {
        return Result.failure(failureMessage);
      }

      final productData = response['data'];
      if (productData is! Map) {
        return Result.failure(failureMessage);
      }

      final product = _parseProduct(productData);
      // Ownership must be known before the detail page can offer buyer actions.
      if (product.id != productId || (product.userId?.trim().isEmpty ?? true)) {
        return Result.failure(failureMessage);
      }
      if (!isGuest && (blockedUsers?.contains(product.userId) ?? false)) {
        return _deletedListingFailure();
      }

      if (product.status == 'active' || product.status == 'unlisted') {
        deletedListings?.setUnlisted(product.id, product.status == 'unlisted', read: visibilityRead);
      }
      return Result.success(product);
    } catch (_) {
      return Result.failure(failureMessage);
    }
  }

  Future<Result<void>> setListingHidden(String productId, {required String ownerId, required bool hidden}) async {
    const failure = 'We couldn’t confirm the change. Refresh your listings to check.';
    if (_validateProductId(productId) != null || ownerId.trim().isEmpty || deletedListings?.contains(productId) == true) {
      return Result.failure(failure);
    }
    try {
      final result = await _apiService.post<dynamic>(
        hidden ? ApiEndpoints.unlistProduct(productId) : ApiEndpoints.relistProduct(productId),
      );
      if (!result.isSuccess) {
        return Result.failure(failure, statusCode: result.statusCode, errorCode: result.errorCode);
      }
      final response = result.value;
      final data = response is Map && response['success'] == true ? response['data'] : null;
      if (result.statusCode != 200 ||
          data is! Map ||
          data['id'] != productId ||
          data['userId'] != ownerId ||
          data['status'] != (hidden ? 'unlisted' : 'active')) {
        return Result.failure(failure);
      }
      return Result.success(null, statusCode: 200);
    } catch (_) {
      return Result.failure(failure);
    }
  }

  Future<Result<void>> deleteProduct(String productId) async {
    final validationError = _validateProductId(productId);
    if (validationError != null) {
      return Result.failure(validationError);
    }

    const failureMessage = 'We couldn’t confirm that this listing was deleted.';
    try {
      final result = await _apiService.delete<dynamic>(
        ApiEndpoints.productById(productId),
      );
      if (!result.isSuccess) {
        return Result.failure(
          failureMessage,
          statusCode: result.statusCode,
          errorCode: result.errorCode,
        );
      }
      final response = result.value;
      if (result.statusCode != 200 ||
          response is! Map ||
          response['success'] != true) {
        return Result.failure(failureMessage, statusCode: result.statusCode);
      }
      // The deletion response deliberately contains data:null. Recording the
      // tombstone belongs to the caller after checking the account is unchanged.
      return Result.success(null, statusCode: result.statusCode);
    } catch (_) {
      return Result.failure(failureMessage);
    }
  }

  Result<Product> _deletedListingFailure() => Result.failure(
    'This listing is no longer available.',
    statusCode: 404,
    errorCode: 'LISTING_NOT_FOUND',
  );

  Future<Result<ProductLikeUpdate>> likeProduct(Product product) async {
    return _setProductLiked(product.id, liked: true);
  }

  Future<Result<ProductLikeUpdate>> unlikeProduct(String productId) async {
    return _setProductLiked(productId, liked: false);
  }

  Future<Result<CharityLikeUpdate>> likeCharity(Charity charity) async {
    return _setCharityLiked(charity.id, liked: true);
  }

  Future<Result<CharityLikeUpdate>> unlikeCharity(String charityId) async {
    return _setCharityLiked(charityId, liked: false);
  }

  Future<Result<List<Charity>>> fetchCharities() async {
    try {
      final result = await _apiService.get<dynamic>(ApiEndpoints.charities);
      if (!result.isSuccess) {
        return Result.failure(result.error ?? 'Failed to fetch charities');
      }

      final response = result.value;
      if (_isUnsuccessfulResponse(response)) {
        return Result.failure('Failed to fetch charities');
      }

      final charityList = _extractCharityList(response);
      if (charityList == null) {
        return Result.success(const <Charity>[]);
      }

      return Result.success(_parseCharityList(charityList));
    } catch (_) {
      return Result.failure('Failed to fetch charities');
    }
  }

  Future<Result<List<Charity>>> fetchLikedCharities() async {
    if (_isGuest) return Result.success(const []);
    try {
      final result = await _apiService.get<dynamic>(
        ApiEndpoints.likedCharities,
        queryParameters: const {'limit': _likedCharitiesPageLimit},
      );
      if (!result.isSuccess) {
        return Result.failure(result.error ?? _loadCharitiesFailureMessage);
      }

      final response = result.value;
      if (_isUnsuccessfulResponse(response)) {
        return Result.failure(_loadCharitiesFailureMessage);
      }

      final charityList = _extractCharityList(response);
      if (charityList == null) {
        return Result.success(const <Charity>[]);
      }

      return Result.success(_parseCharityList(charityList));
    } catch (_) {
      return Result.failure(_loadCharitiesFailureMessage);
    }
  }

  Future<Result<List<Product>>> fetchLikedProducts({LikedProductsPageListener? onConfirmedPage}) async {
    if (_isGuest) return Result.success(const []);
    try {
      final blockedHydration = blockedUsers?.ensureHydrated();
      final products = <Product>[];
      var skippedRows = false;
      final seenCursors = <String>{};
      final visibilityRead = deletedListings?.beginRead();
      String? cursor;
      do {
        final result = await _apiService.get<dynamic>(
          ApiEndpoints.likedProducts,
          queryParameters: {'limit': _likedProductsPageLimit, 'cursor': ?cursor},
        );
        if (blockedHydration != null) await blockedHydration;
        if (blockedUsers != null && !blockedUsers!.isAuthoritative) {
          return Result.failure(_loadFailureMessage);
        }
        if (!result.isSuccess) return Result.failure(result.error ?? _loadFailureMessage);
        final response = result.value;
        final productList = _extractProductList(response);
        if (_isUnsuccessfulResponse(response) || productList == null) {
          return Result.failure(_loadFailureMessage);
        }

        final page = <Product>[];
        for (final productData in productList) {
          if (productData is! Map) {
            skippedRows = true;
            continue;
          }
          try {
            final product = _parseProduct(productData);
            if (product.id.trim().isEmpty) {
              skippedRows = true;
              continue;
            }
            page.add(product);
          } catch (_) {
            skippedRows = true;
          }
        }

        products.addAll(page);
        final meta = response['meta'];
        if (meta == null) break; // Older responses contain a single page.
        if (meta is! Map || meta['hasMore'] is! bool) return Result.failure(_loadFailureMessage);
        final next = meta['nextCursor'];
        if (meta['hasMore'] == false) {
          if (next != null) return Result.failure(_loadFailureMessage);
          break;
        }
        if (next is! String || next.trim().isEmpty || !seenCursors.add(next)) {
          return Result.failure(_loadFailureMessage);
        }
        onConfirmedPage?.call(_visibleLikedProducts(page));
        cursor = next;
      } while (true);

      deletedListings?.reconcilePublic(products, visibilityRead);
      final visible = _visibleLikedProducts(products);
      return skippedRows ? PartialLikedProducts(visible) : Result.success(visible);
    } catch (_) {
      return Result.failure(_loadFailureMessage);
    }
  }

  List<Product> _visibleLikedProducts(Iterable<Product> products) {
    final seen = <String>{};
    return [
      for (final product in products)
        if (blockedUsers?.contains(product.userId) != true &&
            !product.hiddenFromPublic(deletedListings) &&
            seen.add(product.id))
          product,
    ];
  }

  Future<Result<ProductLikeUpdate>> _setProductLiked(
    String productId, {
    required bool liked,
  }) async {
    if (_isGuest) return Result.failure('Please log in to save likes.');
    final validationError = _validateProductId(productId);
    if (validationError != null) {
      return Result.failure(validationError);
    }

    final failureMessage = liked
        ? 'Unable to save this liked item. Please try again.'
        : 'Unable to remove this liked item. Please try again.';

    try {
      final result = await _apiService.post<dynamic>(
        ApiEndpoints.productLike(productId),
        data: {'like': liked},
      );
      if (!result.isSuccess) {
        return Result.failure(result.error ?? failureMessage);
      }

      final response = result.value;
      if (response is! Map || response['success'] != true) {
        return Result.failure(failureMessage);
      }

      final responseData = response['data'];
      if (responseData is! Map || responseData['liked'] != liked) {
        return Result.failure(failureMessage);
      }

      final likes = _parseLikeCount(responseData['likes']);
      if (likes == null) {
        return Result.failure(failureMessage);
      }

      return Result.success(ProductLikeUpdate(liked: liked, likes: likes));
    } catch (_) {
      return Result.failure(failureMessage);
    }
  }

  Future<Result<CharityLikeUpdate>> _setCharityLiked(
    String charityId, {
    required bool liked,
  }) async {
    if (_isGuest) return Result.failure('Please log in to save likes.');
    final validationError = _validateCharityId(charityId);
    if (validationError != null) {
      return Result.failure(validationError);
    }

    final failureMessage = liked
        ? 'Unable to save this liked charity. Please try again.'
        : 'Unable to remove this liked charity. Please try again.';

    try {
      final result = await _apiService.post<dynamic>(
        ApiEndpoints.charityLike(charityId),
        data: {'like': liked},
      );
      if (!result.isSuccess) {
        return Result.failure(result.error ?? failureMessage);
      }

      final response = result.value;
      if (response is! Map || response['success'] != true) {
        return Result.failure(failureMessage);
      }

      final responseData = response['data'];
      if (responseData is! Map || responseData['liked'] != liked) {
        return Result.failure(failureMessage);
      }

      final likes = _parseLikeCount(responseData['likes']);
      if (likes == null) {
        return Result.failure(failureMessage);
      }

      Charity? parsedCharity;
      try {
        parsedCharity = Charity.fromJson(
          Map<String, dynamic>.from(responseData),
        );
      } catch (_) {
        parsedCharity = null;
      }

      return Result.success(
        CharityLikeUpdate(liked: liked, likes: likes, charity: parsedCharity),
      );
    } catch (_) {
      return Result.failure(failureMessage);
    }
  }

  List<Charity> _parseCharityList(List<dynamic> charityList) {
    final charities = <Charity>[];
    final seenCharityIds = <String>{};

    for (final charityData in charityList) {
      if (charityData is! Map) {
        continue;
      }

      try {
        final charity = Charity.fromJson(
          Map<String, dynamic>.from(charityData),
        );
        if (charity.id.trim().isNotEmpty && seenCharityIds.add(charity.id)) {
          charities.add(charity);
        }
      } catch (_) {
        continue;
      }
    }

    return charities;
  }

  List<dynamic>? _extractCharityList(dynamic response) {
    if (response is List) {
      return response;
    }
    if (response is! Map) {
      return null;
    }

    final data = response['data'];
    if (data is List) {
      return data;
    }
    if (data is Map && data['charities'] is List) {
      return data['charities'] as List<dynamic>;
    }
    if (response['charities'] is List) {
      return response['charities'] as List<dynamic>;
    }

    return null;
  }

  String? _validateCharityId(String charityId) {
    if (charityId.trim().isEmpty || charityId.contains('/')) {
      return 'Invalid charity ID.';
    }

    return null;
  }

  int? _parseLikeCount(dynamic value) {
    final likes = switch (value) {
      int() => value,
      String() => int.tryParse(value),
      _ => null,
    };

    return likes != null && likes >= 0 ? likes : null;
  }

  bool _isUnsuccessfulResponse(dynamic response) {
    return response is Map && response['success'] == false;
  }

  Product _parseProduct(Map<dynamic, dynamic> productData) {
    final json = Map<String, dynamic>.from(productData);
    // The API permits listings without a description.
    json['description'] ??= '';
    return Product.fromJson(json);
  }

  List<dynamic>? _extractProductList(dynamic response) {
    if (response is! Map) {
      return null;
    }

    final data = response['data'];
    if (data is! Map) {
      return null;
    }

    final products = data['products'];
    return products is List ? products : null;
  }

  String? _validateProductId(String productId) {
    if (productId.trim().isEmpty || productId.contains('/')) {
      return 'Invalid product ID.';
    }

    return null;
  }
}
