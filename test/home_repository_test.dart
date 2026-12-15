import 'package:cherry_mvp/core/services/network/api_service.dart';
import 'package:cherry_mvp/core/utils/result.dart';
import 'package:cherry_mvp/features/home/home_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeApiService implements ApiService {
  _FakeApiService(this.response);

  final dynamic response;
  Map<String, dynamic>? lastQueryParameters;

  @override
  Future<Result<T>> get<T>(
    String endpoint, {
    Map<String, dynamic>? queryParameters,
  }) async {
    lastQueryParameters = queryParameters;
    return Result.success(response as T);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Answers each endpoint from its own queue and records every call.
class _ScriptedApiService implements ApiService {
  _ScriptedApiService(this.responses);

  final Map<String, List<Result<dynamic>>> responses;
  final calls = <({String endpoint, Map<String, dynamic>? queryParameters})>[];

  List<String> get endpoints => [for (final call in calls) call.endpoint];

  @override
  Future<Result<T>> get<T>(
    String endpoint, {
    Map<String, dynamic>? queryParameters,
  }) async {
    calls.add((endpoint: endpoint, queryParameters: queryParameters));
    final queue = responses[endpoint];
    if (queue == null || queue.isEmpty) {
      throw StateError('No scripted response for $endpoint');
    }
    final response = queue.removeAt(0);
    if (!response.isSuccess) {
      return Result.failure(response.error, statusCode: response.statusCode, errorCode: response.errorCode);
    }
    return Result.success(response.value as T, statusCode: response.statusCode);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FailingApiService implements ApiService {
  const _FailingApiService();

  @override
  Future<Result<T>> get<T>(
    String endpoint, {
    Map<String, dynamic>? queryParameters,
  }) async {
    return Result.failure('technical failure');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('HomeRepository', () {
    test('parses products from top-level list responses', () async {
      final repository = HomeRepository(
        _FakeApiService([_productJson(id: 'product-1')]),
      );

      final result = await repository.fetchProducts();

      expect(result.isSuccess, isTrue);
      expect(result.value!.products, hasLength(1));
      expect(result.value!.products.single.id, 'product-1');
      expect(result.value!.hasMore, isFalse);
    });

    test('parses products from the standard wrapped data list', () async {
      final repository = HomeRepository(
        _FakeApiService({
          'success': true,
          'message': 'Products fetched successfully',
          'data': [_productJson(id: 'product-2')],
        }),
      );

      final result = await repository.fetchProducts();

      expect(result.isSuccess, isTrue);
      expect(result.value!.products, hasLength(1));
      expect(result.value!.products.single.id, 'product-2');
    });

    test('parses products from direct products responses', () async {
      final repository = HomeRepository(
        _FakeApiService({
          'products': [_productJson(id: 'product-3')],
        }),
      );

      final result = await repository.fetchProducts();

      expect(result.isSuccess, isTrue);
      expect(result.value!.products, hasLength(1));
      expect(result.value!.products.single.id, 'product-3');
    });

    test('parses products and pagination meta from nested data.products responses', () async {
      final apiService = _FakeApiService({
        'success': true,
        'message': 'Products with details fetched successfully',
        'data': {
          'products': [_productJson(id: 'product-4')],
        },
        'meta': {
          'limit': 20,
          'nextCursor': 'cursor-2',
          'hasMore': true,
        },
      });
      final repository = HomeRepository(
        apiService,
      );

      final result = await repository.fetchProducts(
        limit: 20,
        cursor: 'cursor-1',
        search: ' jumper ',
        categoryId: ' women ',
      );

      expect(result.isSuccess, isTrue);
      expect(result.value!.products, hasLength(1));
      expect(result.value!.products.single.id, 'product-4');
      expect(result.value!.limit, 20);
      expect(result.value!.nextCursor, 'cursor-2');
      expect(result.value!.hasMore, isTrue);
      expect(apiService.lastQueryParameters, {
        'limit': 20,
        'cursor': 'cursor-1',
        'search': 'jumper',
        'categoryId': 'women',
      });
    });

    test('returns failure for unsuccessful response envelopes', () async {
      final repository = HomeRepository(
        _FakeApiService({
          'success': false,
          'message': 'Unauthorized',
        }),
      );

      final result = await repository.fetchProducts();

      expect(result.isSuccess, isFalse);
      expect(result.error, isNotEmpty);
    });

    test('returns failure for unexpected response structures', () async {
      final repository = HomeRepository(
        _FakeApiService({
          'message': 'Unexpected response without products',
        }),
      );

      final result = await repository.fetchProducts();

      expect(result.isSuccess, isFalse);
      expect(result.error, isNotEmpty);
    });

    test('returns failure when the API service fails', () async {
      final repository = HomeRepository(const _FailingApiService());

      final result = await repository.fetchProducts();

      expect(result.isSuccess, isFalse);
      expect(result.error, 'technical failure');
    });

    test('omits empty cursor and search query parameters', () async {
      final apiService = _FakeApiService({
        'success': true,
        'data': {
          'products': [_productJson(id: 'product-5')],
        },
      });
      final repository = HomeRepository(apiService);

      await repository.fetchProducts(limit: 10, cursor: '', search: '   ', categoryId: '   ');

      expect(apiService.lastQueryParameters, {'limit': 10});
    });

    test('excludes products owned by the signed-in seller', () async {
      final repository = HomeRepository(
        _FakeApiService([
          _productJson(id: 'own-product', userId: 'seller-1'),
          _productJson(id: 'other-product', userId: 'seller-2'),
        ]),
        currentUserIdProvider: () => 'seller-1',
      );

      final result = await repository.fetchProducts();

      expect(
        result.value!.products.map((product) => product.id),
        ['other-product'],
      );
    });
  });

  group('HomeRepository feed choice', () {
    const recommended = '/api/products/recommended';
    const withDetails = '/api/products/with-details';
    const public = '/api/products/public';

    HomeRepository repositoryFor(
      _ScriptedApiService api, {
      String? userId = 'user-1',
      bool guestBrowsingEnabled = true,
    }) {
      return HomeRepository(
        api,
        currentUserIdProvider: () => userId,
        guestBrowsingEnabled: guestBrowsingEnabled,
      );
    }

    test('signed-in Home loads the recommended feed and labels its next cursor', () async {
      final api = _ScriptedApiService({
        recommended: [Result.success(_page(['r1', 'r2'], nextCursor: 'feed-page-2', hasMore: true))],
      });

      final result = await repositoryFor(api).fetchProducts(limit: 20);

      expect(api.endpoints, [recommended]);
      expect(api.calls.single.queryParameters, {'limit': 20});
      expect(result.value!.products.map((product) => product.id), ['r1', 'r2']);
      expect(result.value!.nextCursor, 'recommended:feed-page-2');
      expect(result.value!.hasMore, isTrue);
    });

    test('a labelled cursor loads the next recommended page with the original cursor', () async {
      final api = _ScriptedApiService({
        recommended: [Result.success(_page(['r3'], nextCursor: 'feed-page-3', hasMore: true))],
      });

      final result = await repositoryFor(api).fetchProducts(limit: 20, cursor: 'recommended:feed-page-2');

      expect(api.endpoints, [recommended]);
      expect(api.calls.single.queryParameters, {'limit': 20, 'cursor': 'feed-page-2'});
      expect(result.value!.nextCursor, 'recommended:feed-page-3');
    });

    test('the last recommended page has no cursor to label', () async {
      final api = _ScriptedApiService({
        recommended: [Result.success(_page(['r4']))],
      });

      final result = await repositoryFor(api).fetchProducts(cursor: 'recommended:feed-page-4');

      expect(result.value!.nextCursor, isNull);
      expect(result.value!.hasMore, isFalse);
    });

    test('guests use the public feed and never call the recommended feed', () async {
      final api = _ScriptedApiService({
        public: [Result.success(_page(['p1'], nextCursor: 'public-2', hasMore: true))],
      });

      final result = await repositoryFor(api, userId: null).fetchProducts();

      expect(api.endpoints, [public]);
      expect(result.value!.nextCursor, 'public-2');
    });

    test('a guest with a recommended cursor gets a restart error without any request', () async {
      final api = _ScriptedApiService({});

      final result = await repositoryFor(api, userId: null).fetchProducts(cursor: 'recommended:feed-page-2');

      expect(api.calls, isEmpty);
      expect(result.isSuccess, isFalse);
      expect(result.errorCode, HomeRepository.recommendedFeedExpiredCode);
    });

    test('guests without guest browsing keep the old catalogue endpoint', () async {
      final api = _ScriptedApiService({
        withDetails: [Result.success(_page(['c1']))],
      });

      await repositoryFor(api, userId: null, guestBrowsingEnabled: false).fetchProducts();

      expect(api.endpoints, [withDetails]);
    });

    test('a category on Home uses the catalogue, because the recommended feed ignores categories', () async {
      final api = _ScriptedApiService({
        withDetails: [Result.success(_page(['c1'], nextCursor: 'c-2', hasMore: true))],
      });

      final result = await repositoryFor(api).fetchProducts(limit: 20, categoryId: ' women ');

      expect(api.endpoints, [withDetails]);
      expect(api.calls.single.queryParameters, {'limit': 20, 'categoryId': 'women'});
      expect(result.value!.nextCursor, 'c-2');
    });

    test('search uses the catalogue', () async {
      final api = _ScriptedApiService({
        withDetails: [Result.success(_page(['c1']))],
      });

      await repositoryFor(api).fetchProducts(limit: 20, search: ' jumper ');

      expect(api.endpoints, [withDetails]);
      expect(api.calls.single.queryParameters, {'limit': 20, 'search': 'jumper'});
    });

    test('a recommended cursor with a category is refused without any request', () async {
      final api = _ScriptedApiService({});

      final result = await repositoryFor(api).fetchProducts(cursor: 'recommended:feed-page-2', categoryId: 'women');

      expect(api.calls, isEmpty);
      expect(result.errorCode, HomeRepository.recommendedFeedExpiredCode);
    });

    for (final statusCode in [500, 503, 403, 404]) {
      test('a $statusCode on the first recommended page falls back to the catalogue', () async {
        final api = _ScriptedApiService({
          recommended: [Result.failure('server error', statusCode: statusCode)],
          withDetails: [Result.success(_page(['c1'], nextCursor: 'c-2', hasMore: true))],
        });

        final result = await repositoryFor(api).fetchProducts(limit: 20);

        expect(api.endpoints, [recommended, withDetails]);
        expect(api.calls.last.queryParameters, {'limit': 20});
        expect(result.value!.products.single.id, 'c1');
        expect(result.value!.nextCursor, 'c-2');
      });
    }

    test('an unexpected recommended response falls back to the catalogue', () async {
      final api = _ScriptedApiService({
        recommended: [Result.success({'message': 'no products here'})],
        withDetails: [Result.success(_page(['c1']))],
      });

      final result = await repositoryFor(api).fetchProducts();

      expect(api.endpoints, [recommended, withDetails]);
      expect(result.isSuccess, isTrue);
    });

    test('an empty recommended feed falls back to the catalogue', () async {
      final api = _ScriptedApiService({
        recommended: [Result.success(_page([]))],
        withDetails: [Result.success(_page(['c1']))],
      });

      final result = await repositoryFor(api).fetchProducts();

      expect(api.endpoints, [recommended, withDetails]);
      expect(result.value!.products.single.id, 'c1');
    });

    test('an empty catalogue after the fallback is a normal empty result', () async {
      final api = _ScriptedApiService({
        recommended: [Result.success(_page([]))],
        withDetails: [Result.success(_page([]))],
      });

      final result = await repositoryFor(api).fetchProducts();

      expect(result.isSuccess, isTrue);
      expect(result.value!.products, isEmpty);
      expect(result.value!.hasMore, isFalse);
    });

    test('a failed fallback returns the catalogue error', () async {
      final api = _ScriptedApiService({
        recommended: [Result.failure('server error', statusCode: 500)],
        withDetails: [Result.failure('catalogue down', statusCode: 502)],
      });

      final result = await repositoryFor(api).fetchProducts();

      expect(result.isSuccess, isFalse);
      expect(result.error, 'catalogue down');
      expect(result.statusCode, 502);
    });

    test('no fallback when signed out (401), because the catalogue needs sign-in too', () async {
      final api = _ScriptedApiService({
        recommended: [Result.failure('unauthorised', statusCode: 401)],
      });

      final result = await repositoryFor(api).fetchProducts();

      expect(api.endpoints, [recommended]);
      expect(result.statusCode, 401);
    });

    test('no fallback when the server was not reached (timeout or offline)', () async {
      final api = _ScriptedApiService({
        recommended: [Result.failure('timed out')],
      });

      final result = await repositoryFor(api).fetchProducts();

      expect(api.endpoints, [recommended]);
      expect(result.isSuccess, isFalse);
      expect(result.error, 'timed out');
    });

    for (final statusCode in [400, 404, 410]) {
      test('a $statusCode on a later recommended page asks Home to restart', () async {
        final api = _ScriptedApiService({
          recommended: [Result.failure('Feed expired', statusCode: statusCode)],
        });

        final result = await repositoryFor(api).fetchProducts(cursor: 'recommended:feed-page-2');

        expect(api.endpoints, [recommended]);
        expect(result.isSuccess, isFalse);
        expect(result.statusCode, statusCode);
        expect(result.errorCode, HomeRepository.recommendedFeedExpiredCode);
      });
    }

    test('a server error on a later recommended page is a normal error, not a restart', () async {
      final api = _ScriptedApiService({
        recommended: [Result.failure('server error', statusCode: 500)],
      });

      final result = await repositoryFor(api).fetchProducts(cursor: 'recommended:feed-page-2');

      expect(result.isSuccess, isFalse);
      expect(result.statusCode, 500);
      expect(result.errorCode, isNull);
    });

    test('catalogue errors keep their status code', () async {
      final api = _ScriptedApiService({
        withDetails: [Result.failure('bad cursor', statusCode: 400, errorCode: 'invalid_cursor')],
      });

      final result = await repositoryFor(api).fetchProducts(cursor: 'c-2', categoryId: 'women');

      expect(result.statusCode, 400);
      expect(result.errorCode, 'invalid_cursor');
    });
  });
}

Map<String, dynamic> _page(
  List<String> ids, {
  String? nextCursor,
  bool hasMore = false,
}) {
  return {
    'success': true,
    'data': {
      'products': [for (final id in ids) _productJson(id: id, userId: 'seller-$id')],
    },
    'meta': {'limit': 20, 'nextCursor': nextCursor, 'hasMore': hasMore},
  };
}

Map<String, dynamic> _productJson({
  required String id,
  String? userId,
}) {
  return {
    'id': id,
    'userId': ?userId,
    'name': 'Jumper',
    'description': 'Blue jumper',
    'quality': 'GOOD',
    'product_images': ['https://example.com/jumper.jpg'],
    'donation': 20,
    'price': 20,
    'securityFee': 2,
    'likes': 0,
    'number': 1,
    'size': 'Medium',
    'postageSize': 'postage-medium',
    'categoryId': 'category-1',
    'charityId': 'charity-1',
    'createdAt': '2026-07-15T00:00:00.000Z',
    'updatedAt': '2026-07-15T00:00:00.000Z',
  };
}
