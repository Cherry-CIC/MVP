import 'dart:async';

import 'package:cherry_mvp/core/config/app_images.dart';
import 'package:cherry_mvp/core/models/product.dart';
import 'package:cherry_mvp/core/services/network/api_endpoints.dart';
import 'package:cherry_mvp/core/services/network/api_service.dart';
import 'package:cherry_mvp/core/utils/result.dart';
import 'package:cherry_mvp/core/router/nav_provider.dart';
import 'package:cherry_mvp/features/products/blocked_users.dart';
import 'package:cherry_mvp/features/products/deleted_listings.dart';
import 'package:cherry_mvp/features/products/product_repository.dart';
import 'package:cherry_mvp/features/products/product_viewmodel.dart';
import 'package:flutter_test/flutter_test.dart';

class _RecordingApiService implements ApiService {
  _RecordingApiService({
    this.getValue,
    this.getPages,
    this.onGet,
    this.getError,
    this.getException,
    this.postValue,
    this.postError,
  });

  final dynamic getValue;
  final List<dynamic>? getPages;
  final void Function(Map<String, dynamic>?)? onGet;
  int pageIndex = 0;
  final String? getError;
  final Object? getException;
  final dynamic postValue;
  final String? postError;

  String? lastGetEndpoint;
  Map<String, dynamic>? lastQueryParameters;
  String? lastPostEndpoint;
  dynamic lastPostData;
  int postCount = 0;

  @override
  Future<Result<T>> get<T>(
    String endpoint, {
    Map<String, dynamic>? queryParameters,
  }) async {
    lastGetEndpoint = endpoint;
    lastQueryParameters = queryParameters;
    if (getException != null) {
      throw getException!;
    }
    if (getError != null) {
      return Result.failure(getError);
    }
    onGet?.call(queryParameters);
    final value = getPages == null ? getValue : getPages![pageIndex++];
    return Result.success((await value) as T);
  }

  @override
  Future<Result<T>> post<T>(String endpoint, {dynamic data}) async {
    postCount += 1;
    lastPostEndpoint = endpoint;
    lastPostData = data;
    if (postError != null) {
      return Result.failure(postError);
    }
    return Result.success(postValue as T);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('ProductRepository.fetchProduct', () {
    test('only fresh public details can undo a local hide', () async {
      final listings = DeletedListings();
      addTearDown(listings.dispose);
      final pending = Completer<dynamic>();
      final active = {
        'success': true,
        'data': {..._productJson(id: 'coat'), 'status': 'active'},
      };
      final api = _RecordingApiService(getPages: [pending.future, active]);
      final repository = ProductRepository(api, deletedListings: listings);
      final read = repository.fetchPublicProduct('coat');
      listings.setUnlisted('coat', true);
      pending.complete(active);
      expect((await read).value!.hiddenFromPublic(listings), isTrue);
      expect((await repository.fetchPublicProduct('coat')).value!.hiddenFromPublic(listings), isFalse);
      listings.add('coat');
      expect((await repository.fetchPublicProduct('coat')).statusCode, 404);
      expect(api.pageIndex, 2);
    });

    test(
      'loads the requested listing with its owner and full details',
      () async {
        final categoryJson = {
          'id': 'category-1',
          'name': 'Tops',
          'imageUrl': 'https://example.com/category.jpg',
          'createdAt': '2026-09-01T00:00:00.000Z',
          'updatedAt': '2026-09-02T00:00:00.000Z',
        };
        final charityJson = {
          'id': 'charity-1',
          'name': 'Test charity',
          'imageUrl': 'https://example.com/charity.jpg',
          'description': 'The chosen charity',
          'website': 'https://example.com/charity',
          'likes': 0,
          'createdAt': '2026-09-01T00:00:00.000Z',
          'updatedAt': '2026-09-02T00:00:00.000Z',
        };
        final apiService = _RecordingApiService(
          getValue: {
            'success': true,
            'data': {
              ..._productJson(id: 'requested-product'),
              'user_id': 'listing-owner',
              'category': categoryJson,
              'charity': charityJson,
              'createdAt': '2026-09-01T00:00:00.000Z',
              'updatedAt': '2026-09-02T00:00:00.000Z',
            },
          },
        );
        final repository = ProductRepository(apiService);

        final result = await repository.fetchProduct('requested-product');

        expect(result.isSuccess, isTrue);
        final product = result.value!;
        expect(product.id, 'requested-product');
        expect(product.userId, 'listing-owner');
        expect(product.name, 'Liked item');
        expect(product.description, 'A liked test product');
        expect(product.quality, 'GOOD');
        expect(product.productImages, ['https://example.com/liked-item.jpg']);
        expect(product.donation, 7);
        expect(product.price, 7);
        expect(product.securityFee, 1);
        expect(product.likes, 1);
        expect(product.number, 1);
        expect(product.size, 'M');
        expect(product.postageSizeId, 'small');
        expect(product.categoryId, 'category-1');
        expect(product.charityId, 'charity-1');
        expect(product.category!.toJson(), categoryJson);
        expect(product.charity!.toJson(), charityJson);
        expect(product.createdAt, '2026-09-01T00:00:00.000Z');
        expect(product.updatedAt, '2026-09-02T00:00:00.000Z');
        expect(
          apiService.lastGetEndpoint,
          ApiEndpoints.productWithDetailsById('requested-product'),
        );
        expect(apiService.lastQueryParameters, isNull);
      },
    );

    test('loads a listing when its optional description is absent', () async {
      final json = _productJson(id: 'requested-product')..remove('description');
      final repository = ProductRepository(
        _RecordingApiService(getValue: {'success': true, 'data': json}),
      );

      final result = await repository.fetchProduct('requested-product');

      expect(result.isSuccess, isTrue);
      expect(result.value!.id, 'requested-product');
      expect(result.value!.description, isEmpty);
    });

    for (final ownerField in ['userId', 'user_id']) {
      for (final ownerId in [null, '', ' \t\n ']) {
        test('rejects unusable $ownerField ${ownerId == null ? "null" : '"$ownerId"'}', () async {
          final json = _productJson(id: 'requested-product')..remove('user_id');
          json[ownerField] = ownerId;
          final repository = ProductRepository(
            _RecordingApiService(getValue: {'success': true, 'data': json}),
          );

          final result = await repository.fetchProduct('requested-product');

          expect(result.isSuccess, isFalse);
          expect(result.value, isNull);
        });
      }

      test('accepts a valid $ownerField', () async {
        final json = _productJson(id: 'requested-product')..remove('user_id');
        json[ownerField] = 'seller-1';
        final repository = ProductRepository(
          _RecordingApiService(getValue: {'success': true, 'data': json}),
        );

        final result = await repository.fetchProduct('requested-product');

        expect(result.isSuccess, isTrue);
        expect(result.value!.userId, 'seller-1');
      });
    }

    test('rejects a listing with no seller ID field', () async {
      final json = _productJson(id: 'requested-product')..remove('user_id');
      final repository = ProductRepository(
        _RecordingApiService(getValue: {'success': true, 'data': json}),
      );

      final result = await repository.fetchProduct('requested-product');

      expect(result.isSuccess, isFalse);
      expect(result.value, isNull);
    });

    for (final productId in ['', '   ', 'invalid/id']) {
      test('does not request an invalid listing ID "$productId"', () async {
        final apiService = _RecordingApiService();
        final repository = ProductRepository(apiService);

        final result = await repository.fetchProduct(productId);

        expect(result.isSuccess, isFalse);
        expect(result.error, 'Invalid product ID.');
        expect(apiService.lastGetEndpoint, isNull);
      });
    }

    test('propagates API service failures', () async {
      final repository = ProductRepository(
        _RecordingApiService(getError: 'Network unavailable'),
      );

      final result = await repository.fetchProduct('requested-product');

      expect(result.isSuccess, isFalse);
      expect(result.error, 'Network unavailable');
    });

    test('returns a safe failure when the API service throws', () async {
      final repository = ProductRepository(
        _RecordingApiService(getException: StateError('Request failed')),
      );

      final result = await repository.fetchProduct('requested-product');

      expect(result.isSuccess, isFalse);
      expect(result.error, 'We couldn’t load this listing.');
    });

    final invalidResponses = <String, dynamic>{
      'failed response': {'success': false},
      'missing success confirmation': {
        'data': _productJson(id: 'requested-product'),
      },
      'missing response': null,
      'non-map response': 'invalid',
      'missing product': {'success': true},
      'non-map product': {'success': true, 'data': <dynamic>[]},
      'malformed product': {
        'success': true,
        'data': {'id': 'requested-product'},
      },
      'non-text description': {
        'success': true,
        'data': {..._productJson(id: 'requested-product'), 'description': 123},
      },
      'different listing': {
        'success': true,
        'data': _productJson(id: 'different-product'),
      },
    };

    for (final response in invalidResponses.entries) {
      test('rejects a ${response.key}', () async {
        final repository = ProductRepository(
          _RecordingApiService(getValue: response.value),
        );

        final result = await repository.fetchProduct('requested-product');

        expect(result.isSuccess, isFalse);
        expect(result.value, isNull);
        expect(result.error, 'We couldn’t load this listing.');
      });
    }
  });

  group('ProductRepository.fetchLikedProducts', () {
    test('only a valid fresh liked-items response can clear a hide', () async {
      final listings = DeletedListings();
      addTearDown(listings.dispose);
      final page = {
        'data': {
          'products': [
            {..._productJson(id: 'coat'), 'status': 'active'},
          ],
        },
      };
      final api = _RecordingApiService(
        getPages: [
          {
            ...page,
            'meta': {'hasMore': true, 'nextCursor': ''},
          },
          page,
        ],
      );
      final repository = ProductRepository(api, deletedListings: listings);
      listings.setUnlisted('coat', true);
      expect((await repository.fetchLikedProducts()).isSuccess, isFalse);
      expect(listings.hiddenFromPublic('coat'), isTrue);
      expect((await repository.fetchLikedProducts()).value!.single.id, 'coat');
      expect(listings.hiddenFromPublic('coat'), isFalse);
    });

    test('uses the authenticated liked-products endpoint and parses products', () async {
      final apiService = _RecordingApiService(
        getValue: {
          'success': true,
          'data': {
            'products': [_productJson(id: 'liked-product')],
          },
          'meta': {
            'limit': 50,
            'nextCursor': null,
            'hasMore': false,
          },
        },
      );
      final repository = ProductRepository(apiService);

      final result = await repository.fetchLikedProducts();

      expect(result.isSuccess, isTrue);
      expect(result.value, hasLength(1));
      expect(result.value!.single.id, 'liked-product');
      expect(apiService.lastGetEndpoint, ApiEndpoints.likedProducts);
      expect(apiService.lastQueryParameters, {'limit': 50});
    });

    test('keeps liked listings with missing or null descriptions', () async {
      final api = _RecordingApiService(
        getValue: {
          'data': {
            'products': [
              _productJson(id: 'missing')..remove('description'),
              {..._productJson(id: 'null'), 'description': null},
              _productJson(id: 'described'),
            ],
          },
        },
      );

      final result = await ProductRepository(api).fetchLikedProducts();

      expect(result.isSuccess, isTrue);
      expect(result.value!.map((p) => p.id), ['missing', 'null', 'described']);
      expect(result.value!.map((p) => p.description), ['', '', 'A liked test product']);
    });

    test('returns an empty list for an empty API product list', () async {
      final repository = ProductRepository(
        _RecordingApiService(
          getValue: {
            'success': true,
            'data': {'products': <dynamic>[]},
          },
        ),
      );

      final result = await repository.fetchLikedProducts();

      expect(result.isSuccess, isTrue);
      expect(result.value, isEmpty);
    });

    test('rejects an incomplete liked-products response', () async {
      final repository = ProductRepository(
        _RecordingApiService(
          getValue: {
            'success': true,
            'data': <String, dynamic>{},
          },
        ),
      );

      final result = await repository.fetchLikedProducts();

      expect(result.isSuccess, isFalse);
    });

    test('loads later pages before reporting the complete set of liked listings', () async {
      final api = _RecordingApiService(getPages: [
        {
          'data': {'products': [_productJson(id: 'first')]},
          'meta': {'hasMore': true, 'nextCursor': 'next'},
        },
        {'data': {'products': [_productJson(id: 'older')]}},
      ]);
      final result = await ProductRepository(api).fetchLikedProducts();
      expect(result.value!.map((p) => p.id), ['first', 'older']);
      expect(api.lastQueryParameters, {'limit': 50, 'cursor': 'next'});
    });

    test('Home retains confirmed hearts after page two fails and can retry a complete read', () async {
      final firstPage = {
        'data': {'products': [_productJson(id: 'confirmed')]},
        'meta': {'hasMore': true, 'nextCursor': 'second'},
      };
      final secondRequested = Completer<void>();
      final secondPage = Completer<dynamic>();
      final api = _RecordingApiService(
        getPages: [firstPage, secondPage.future, {'data': {'products': [_productJson(id: 'retry')]}}],
        onGet: (query) {
          if (query?['cursor'] == 'second') secondRequested.complete();
        },
      );
      final model = ProductViewModel(productRepository: ProductRepository(api), navigator: NavigationProvider());
      addTearDown(model.dispose);
      final read = model.hydrateLikedProducts();
      await secondRequested.future;
      expect(model.isProductLiked('confirmed'), isTrue);
      secondPage.complete({'success': false});
      expect((await read).isSuccess, isFalse);
      expect(model.isProductLiked('confirmed'), isTrue);
      expect((await model.hydrateLikedProducts()).isSuccess, isTrue);
      expect(model.isProductLiked('retry'), isTrue);
      expect(model.isProductLiked('confirmed'), isFalse);
    });

    test('partial results from the previous account never restore its likes', () async {
      var buyer = 'first-buyer';
      final firstPage = Completer<dynamic>();
      final secondRequested = Completer<void>();
      final secondPage = Completer<dynamic>();
      final api = _RecordingApiService(
        getPages: [firstPage.future, secondPage.future],
        onGet: (query) {
          if (query?['cursor'] == 'second') secondRequested.complete();
        },
      );
      final model = ProductViewModel(
        productRepository: ProductRepository(api),
        navigator: NavigationProvider(),
        currentUserIdProvider: () => buyer,
      );
      addTearDown(model.dispose);
      final read = model.hydrateLikedProducts();
      buyer = 'second-buyer';
      firstPage.complete({
        'data': {'products': [_productJson(id: 'private-like')]},
        'meta': {'hasMore': true, 'nextCursor': 'second'},
      });
      await secondRequested.future;
      expect(model.isProductLiked('private-like'), isFalse);
      secondPage.complete({'data': {'products': []}});
      expect((await read).isSuccess, isFalse);
      expect(model.isProductLiked('private-like'), isFalse);
    });

    test('contradictory terminal metadata cannot clear confirmed hearts', () async {
      final api = _RecordingApiService(getPages: [
        {'data': {'products': [_productJson(id: 'known')]}},
        {
          'data': {'products': []},
          'meta': {'hasMore': false, 'nextCursor': 'another-page'},
        },
      ]);
      final model = ProductViewModel(productRepository: ProductRepository(api), navigator: NavigationProvider());
      addTearDown(model.dispose);
      expect((await model.hydrateLikedProducts()).isSuccess, isTrue);
      expect((await model.hydrateLikedProducts()).isSuccess, isFalse);
      expect(model.isProductLiked('known'), isTrue);
    });

    test('partial and complete results use the block list at the time they are published', () async {
      var blockedIds = {'seller-a'};
      final blocked = BlockedUsers(fetchBlockedUsers: () async => Result.success(blockedIds));
      addTearDown(blocked.dispose);
      final secondRequested = Completer<void>();
      final secondPage = Completer<dynamic>();
      final api = _RecordingApiService(
        getPages: [
          {
            'data': {'products': [
              {..._productJson(id: 'a'), 'user_id': 'seller-a'},
              {..._productJson(id: 'b'), 'user_id': 'seller-b'},
            ]},
            'meta': {'hasMore': true, 'nextCursor': 'second'},
          },
          secondPage.future,
        ],
        onGet: (query) {
          if (query?['cursor'] == 'second') secondRequested.complete();
        },
      );
      final partialIds = <String>[];
      final read = ProductRepository(api, blockedUsers: blocked).fetchLikedProducts(
        onConfirmedPage: (page) => partialIds.addAll(page.map((product) => product.id)),
      );
      await secondRequested.future;
      expect(partialIds, ['b']);
      blockedIds = {'seller-b'};
      await blocked.ensureHydrated(forceRefresh: true);
      secondPage.complete({'data': {'products': []}});
      expect((await read).value!.map((product) => product.id), ['a']);
    });

    test('rejects a repeated cursor without publishing partial liked state', () async {
      final api = _RecordingApiService(getValue: {
        'data': {'products': [_productJson(id: 'first')]},
        'meta': {'hasMore': true, 'nextCursor': 'repeated'},
      });
      final result = await ProductRepository(api).fetchLikedProducts();
      expect(result.isSuccess, isFalse);
      expect(result.value, isNull);
    });

    test('a malformed liked row preserves confirmed hearts until a complete refresh', () async {
      final api = _RecordingApiService(getPages: [
        {'data': {'products': [_productJson(id: 'known')]}},
        {'data': {'products': [
          {'id': 'known'},
          _productJson(id: 'other'),
        ]}},
        {'data': {'products': []}},
      ]);
      final model = ProductViewModel(productRepository: ProductRepository(api), navigator: NavigationProvider());
      addTearDown(model.dispose);
      await model.hydrateLikedProducts();
      await model.hydrateLikedProducts();
      expect(model.isProductLiked('known'), isTrue);
      expect(model.isProductLiked('other'), isTrue);
      await model.hydrateLikedProducts();
      expect(model.cachedLikedProducts, isEmpty);
    });

    test('skips malformed and duplicate products without failing the page', () async {
      final repository = ProductRepository(
        _RecordingApiService(
          getValue: {
            'success': true,
            'data': {
              'products': [
                _productJson(id: 'valid-product'),
                const {'id': 'malformed-product'},
                _productJson(id: 'valid-product'),
                'not-a-product',
              ],
            },
          },
        ),
      );

      final result = await repository.fetchLikedProducts();

      expect(result.isSuccess, isTrue);
      expect(result.value, hasLength(1));
      expect(result.value!.single.id, 'valid-product');
    });

    test('propagates API service failures', () async {
      final repository = ProductRepository(
        _RecordingApiService(getError: 'Network unavailable'),
      );

      final result = await repository.fetchLikedProducts();

      expect(result.isSuccess, isFalse);
      expect(result.error, 'Network unavailable');
    });

    test('rejects unsuccessful API response envelopes', () async {
      final repository = ProductRepository(
        _RecordingApiService(
          getValue: const {
            'success': false,
            'message': 'Unable to fetch liked products',
          },
        ),
      );

      final result = await repository.fetchLikedProducts();

      expect(result.isSuccess, isFalse);
      expect(result.error, isNotEmpty);
    });
  });

  group('ProductRepository like updates', () {
    test('likes a product through the API', () async {
      final apiService = _RecordingApiService(
        postValue: const {
          'success': true,
          'data': {'liked': true, 'likes': 2},
        },
      );
      final repository = ProductRepository(apiService);

      final result = await repository.likeProduct(_product());

      expect(result.isSuccess, isTrue);
      expect(
        apiService.lastPostEndpoint,
        ApiEndpoints.productLike('liked-product'),
      );
      expect(apiService.lastPostData, {'like': true});
      expect(result.value!.liked, isTrue);
      expect(result.value!.likes, 2);
    });

    test('unlikes a product through the same API endpoint', () async {
      final apiService = _RecordingApiService(
        postValue: const {
          'success': true,
          'data': {'liked': false, 'likes': 0},
        },
      );
      final repository = ProductRepository(apiService);

      final result = await repository.unlikeProduct('liked-product');

      expect(result.isSuccess, isTrue);
      expect(
        apiService.lastPostEndpoint,
        ApiEndpoints.productLike('liked-product'),
      );
      expect(apiService.lastPostData, {'like': false});
      expect(result.value!.liked, isFalse);
      expect(result.value!.likes, 0);
    });

    test('does not call the API for an invalid product ID', () async {
      final apiService = _RecordingApiService();
      final repository = ProductRepository(apiService);

      final result = await repository.unlikeProduct('invalid/id');

      expect(result.isSuccess, isFalse);
      expect(result.error, 'Invalid product ID.');
      expect(apiService.postCount, 0);
    });

    test('propagates API service failures', () async {
      final repository = ProductRepository(
        _RecordingApiService(postError: 'Request failed'),
      );

      final result = await repository.likeProduct(_product());

      expect(result.isSuccess, isFalse);
      expect(result.error, 'Request failed');
    });

    test('rejects a response that does not confirm the requested state', () async {
      final repository = ProductRepository(
        _RecordingApiService(
          postValue: const {
            'success': true,
            'data': {'liked': false, 'likes': 0},
          },
        ),
      );

      final result = await repository.likeProduct(_product());

      expect(result.isSuccess, isFalse);
      expect(result.error, isNotEmpty);
    });

    test('rejects a response without an authoritative like count', () async {
      final repository = ProductRepository(
        _RecordingApiService(
          postValue: const {
            'success': true,
            'data': {'liked': true},
          },
        ),
      );

      final result = await repository.likeProduct(_product());

      expect(result.isSuccess, isFalse);
      expect(result.error, isNotEmpty);
    });
  });
}

Product _product() {
  return Product(
    id: 'liked-product',
    name: 'Liked item',
    description: 'A liked test product',
    quality: 'GOOD',
    productImages: const [AppImages.product1],
    donation: 7,
    price: 7,
    securityFee: 1,
    likes: 1,
    number: 1,
    size: 'M',
    postageSizeId: 'small',
  );
}

Map<String, dynamic> _productJson({required String id}) {
  return {
    'id': id,
    'user_id': 'listing-owner',
    'name': 'Liked item',
    'description': 'A liked test product',
    'quality': 'GOOD',
    'product_images': ['https://example.com/liked-item.jpg'],
    'donation': 7,
    'price': 7,
    'securityFee': 1,
    'likes': 1,
    'number': 1,
    'size': 'M',
    'postageSize': 'small',
    'categoryId': 'category-1',
    'charityId': 'charity-1',
  };
}
