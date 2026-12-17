import 'dart:async';

import 'package:cherry_mvp/core/config/app_images.dart';
import 'package:cherry_mvp/core/models/product.dart';
import 'package:cherry_mvp/core/utils/utils.dart';
import 'package:cherry_mvp/features/home/home_repository.dart';
import 'package:cherry_mvp/features/home/home_viewmodel.dart';
import 'package:flutter_test/flutter_test.dart';

class _HomeRepositoryStub implements IHomeRepository {
  const _HomeRepositoryStub(this.page);

  final ProductPage page;

  @override
  Future<Result<ProductPage>> fetchProducts({
    int limit = 20,
    String? cursor,
    String? search,
    String? categoryId,
  }) async {
    return Result.success(page);
  }
}

/// Answers each fetch from a queue and records the cursor and category of every call.
class _ScriptedHomeRepository implements IHomeRepository {
  _ScriptedHomeRepository(this.responses);

  final List<Result<ProductPage>> responses;
  final calls = <({String? cursor, String? categoryId})>[];

  @override
  Future<Result<ProductPage>> fetchProducts({
    int limit = 20,
    String? cursor,
    String? search,
    String? categoryId,
  }) async {
    calls.add((cursor: cursor, categoryId: categoryId));
    if (responses.isEmpty) {
      throw StateError('No scripted response left');
    }
    return responses.removeAt(0);
  }
}

/// Each fetch waits until the test completes its [Completer], to control the order of responses.
class _ControlledHomeRepository implements IHomeRepository {
  final pending = <Completer<Result<ProductPage>>>[];

  @override
  Future<Result<ProductPage>> fetchProducts({
    int limit = 20,
    String? cursor,
    String? search,
    String? categoryId,
  }) {
    final completer = Completer<Result<ProductPage>>();
    pending.add(completer);
    return completer.future;
  }
}

/// Returns [firstPage] once, then throws, like an unexpected crash in the request.
class _ThrowingAfterFirstPageRepository implements IHomeRepository {
  _ThrowingAfterFirstPageRepository(this.firstPage);

  final Result<ProductPage> firstPage;
  var _calls = 0;

  @override
  Future<Result<ProductPage>> fetchProducts({
    int limit = 20,
    String? cursor,
    String? search,
    String? categoryId,
  }) async {
    if (_calls++ == 0) return firstPage;
    throw StateError('request crashed');
  }
}

Result<ProductPage> _pageOf(List<String> ids, {String? nextCursor}) {
  return Result.success(
    ProductPage(
      products: [for (final id in ids) _productWithId(id)],
      limit: 20,
      nextCursor: nextCursor,
      hasMore: nextCursor != null,
    ),
  );
}

Result<ProductPage> _feedExpired(int statusCode) {
  return Result.failure(
    'Feed expired',
    statusCode: statusCode,
    errorCode: HomeRepository.recommendedFeedExpiredCode,
  );
}

List<String> _ids(HomeViewModel viewModel) => [for (final product in viewModel.products) product.id];

void main() {
  test(
    'reconciles local counts when Home receives authoritative products',
    () async {
      final product = _product(likes: 1);
      final reconciledProducts = <Product>[];
      final viewModel = HomeViewModel(
        homeRepository: _HomeRepositoryStub(
          ProductPage(
            products: [product],
            limit: 20,
            nextCursor: null,
            hasMore: false,
          ),
        ),
        beginProductLoad: () => reconciledProducts.addAll,
      );

      await viewModel.fetchProducts();

      expect(reconciledProducts, [product]);
    },
  );

  group('Home feed paging', () {
    test('first load shows the products and keeps the next cursor', () async {
      final repository = _ScriptedHomeRepository([
        _pageOf(['a', 'b'], nextCursor: 'recommended:2'),
      ]);
      final viewModel = HomeViewModel(homeRepository: repository);

      await viewModel.fetchProducts();

      expect(repository.calls, [(cursor: null, categoryId: null)]);
      expect(_ids(viewModel), ['a', 'b']);
      expect(viewModel.status.type, StatusType.success);
      expect(viewModel.nextCursor, 'recommended:2');
      expect(viewModel.hasMore, isTrue);
    });

    test('pagination appends the next page in order without duplicates', () async {
      final repository = _ScriptedHomeRepository([
        _pageOf(['a', 'b'], nextCursor: 'recommended:2'),
        _pageOf(['b', 'c', 'd'], nextCursor: 'recommended:3'),
        _pageOf(['e']),
      ]);
      final viewModel = HomeViewModel(homeRepository: repository);

      await viewModel.fetchProducts();
      await viewModel.loadMoreProducts();
      await viewModel.loadMoreProducts();
      await viewModel.loadMoreProducts();

      expect(repository.calls.map((call) => call.cursor), [null, 'recommended:2', 'recommended:3']);
      expect(_ids(viewModel), ['a', 'b', 'c', 'd', 'e']);
      expect(viewModel.hasMore, isFalse);
      expect(viewModel.nextCursor, isNull);
    });

    test('refresh starts a new feed from page one and replaces the cards', () async {
      final repository = _ScriptedHomeRepository([
        _pageOf(['a'], nextCursor: 'recommended:old-2'),
        _pageOf(['x', 'y'], nextCursor: 'recommended:new-2'),
      ]);
      final viewModel = HomeViewModel(homeRepository: repository);

      await viewModel.fetchProducts();
      await viewModel.refreshProducts();

      expect(repository.calls.last.cursor, isNull);
      expect(_ids(viewModel), ['x', 'y']);
      expect(viewModel.nextCursor, 'recommended:new-2');
      expect(viewModel.isRefreshing, isFalse);
    });

    test('a failed refresh keeps the cards and can still load more of the current feed', () async {
      final repository = _ScriptedHomeRepository([
        _pageOf(['a'], nextCursor: 'recommended:2'),
        Result.failure('offline'),
        _pageOf(['b']),
      ]);
      final viewModel = HomeViewModel(homeRepository: repository);

      await viewModel.fetchProducts();
      await viewModel.refreshProducts();

      expect(_ids(viewModel), ['a']);
      expect(viewModel.status.type, StatusType.success);
      expect(viewModel.nextCursor, 'recommended:2');
      expect(viewModel.hasMore, isTrue);

      await viewModel.loadMoreProducts();

      expect(repository.calls.last.cursor, 'recommended:2');
      expect(_ids(viewModel), ['a', 'b']);
    });

    test('an empty feed is a success with nothing more to load', () async {
      final viewModel = HomeViewModel(homeRepository: _ScriptedHomeRepository([_pageOf([])]));

      await viewModel.fetchProducts();

      expect(viewModel.status.type, StatusType.success);
      expect(viewModel.products, isEmpty);
      expect(viewModel.hasMore, isFalse);
    });

    test('a failed first load shows the error state', () async {
      final viewModel = HomeViewModel(
        homeRepository: _ScriptedHomeRepository([Result.failure('Server error', statusCode: 500)]),
      );

      await viewModel.fetchProducts();

      expect(viewModel.status.type, StatusType.failure);
      expect(viewModel.products, isEmpty);
    });

    test('a failed later page keeps the cards and the cursor for a retry', () async {
      final repository = _ScriptedHomeRepository([
        _pageOf(['a'], nextCursor: 'recommended:2'),
        Result.failure('Server error', statusCode: 500),
      ]);
      final viewModel = HomeViewModel(homeRepository: repository);

      await viewModel.fetchProducts();
      await viewModel.loadMoreProducts();

      expect(_ids(viewModel), ['a']);
      expect(viewModel.homeLoadMoreError, isNotNull);
      expect(viewModel.nextCursor, 'recommended:2');
      expect(viewModel.hasMore, isTrue);
    });

    for (final statusCode in [410, 400, 404]) {
      test('an expired or invalid feed ($statusCode) restarts from page one', () async {
        final repository = _ScriptedHomeRepository([
          _pageOf(['a'], nextCursor: 'recommended:old-2'),
          _feedExpired(statusCode),
          _pageOf(['x', 'a'], nextCursor: 'recommended:new-2'),
        ]);
        final viewModel = HomeViewModel(homeRepository: repository);

        await viewModel.fetchProducts();
        await viewModel.loadMoreProducts();

        expect(repository.calls.map((call) => call.cursor), [null, 'recommended:old-2', null]);
        expect(_ids(viewModel), ['x', 'a']);
        expect(viewModel.status.type, StatusType.success);
        expect(viewModel.nextCursor, 'recommended:new-2');
        expect(viewModel.isLoadingMore, isFalse);
        expect(viewModel.homeLoadMoreError, isNull);
      });
    }

    test('a feed that expires again within a minute stops paging instead of looping', () async {
      final repository = _ScriptedHomeRepository([
        _pageOf(['a'], nextCursor: 'recommended:1-2'),
        _feedExpired(410),
        _pageOf(['b'], nextCursor: 'recommended:2-2'),
        _feedExpired(410),
      ]);
      final viewModel = HomeViewModel(homeRepository: repository);

      await viewModel.fetchProducts();
      await viewModel.loadMoreProducts();
      await viewModel.loadMoreProducts();
      await viewModel.loadMoreProducts();

      expect(repository.calls, hasLength(4));
      expect(_ids(viewModel), ['b']);
      expect(viewModel.hasMore, isFalse);
      expect(viewModel.nextCursor, isNull);
      expect(viewModel.isLoadingMore, isFalse);
    });

    test('pull-to-refresh still works after paging stopped', () async {
      final repository = _ScriptedHomeRepository([
        _pageOf(['a'], nextCursor: 'recommended:1-2'),
        _feedExpired(410),
        _pageOf(['b'], nextCursor: 'recommended:2-2'),
        _feedExpired(410),
        _pageOf(['c'], nextCursor: 'recommended:3-2'),
      ]);
      final viewModel = HomeViewModel(homeRepository: repository);

      await viewModel.fetchProducts();
      await viewModel.loadMoreProducts();
      await viewModel.loadMoreProducts();
      await viewModel.refreshProducts();

      expect(_ids(viewModel), ['c']);
      expect(viewModel.hasMore, isTrue);
    });

    test('an account change resets the restart guard', () async {
      final repository = _ScriptedHomeRepository([
        _pageOf(['a'], nextCursor: 'recommended:1-2'),
        _feedExpired(410),
        _pageOf(['b'], nextCursor: 'recommended:2-2'),
        _pageOf(['c'], nextCursor: 'recommended:3-2'),
        _feedExpired(410),
        _pageOf(['d']),
      ]);
      final viewModel = HomeViewModel(homeRepository: repository);

      await viewModel.fetchProducts();
      await viewModel.loadMoreProducts();
      viewModel.clearForAccountChange();
      await viewModel.fetchProducts();
      await viewModel.loadMoreProducts();

      expect(repository.calls, hasLength(6));
      expect(_ids(viewModel), ['d']);
    });

    test('a restart that fails keeps the cards and stops paging straight away', () async {
      final repository = _ScriptedHomeRepository([
        _pageOf(['a'], nextCursor: 'recommended:1-2'),
        _feedExpired(410),
        Result.failure('offline'),
      ]);
      final viewModel = HomeViewModel(homeRepository: repository);

      await viewModel.fetchProducts();
      await viewModel.loadMoreProducts();

      expect(_ids(viewModel), ['a']);
      expect(viewModel.status.type, StatusType.success);
      expect(viewModel.isRefreshing, isFalse);
      expect(viewModel.hasMore, isFalse);
      expect(viewModel.nextCursor, isNull);

      await viewModel.loadMoreProducts();

      expect(repository.calls, hasLength(3));
    });

    test('a refresh that throws keeps the cards and the current feed position', () async {
      final repository = _ThrowingAfterFirstPageRepository(_pageOf(['a'], nextCursor: 'recommended:2'));
      final viewModel = HomeViewModel(homeRepository: repository);

      await viewModel.fetchProducts();
      await viewModel.refreshProducts();

      expect(_ids(viewModel), ['a']);
      expect(viewModel.status.type, StatusType.success);
      expect(viewModel.nextCursor, 'recommended:2');
      expect(viewModel.hasMore, isTrue);
    });

    test('overlapping refreshes that fail keep the place in the current feed', () async {
      final repository = _ControlledHomeRepository();
      final viewModel = HomeViewModel(homeRepository: repository);

      final firstLoad = viewModel.fetchProducts();
      repository.pending.removeAt(0).complete(_pageOf(['a'], nextCursor: 'recommended:2'));
      await firstLoad;

      // A pull-to-refresh starts, then a background refresh overlaps it and fails.
      final pullToRefresh = viewModel.refreshProducts();
      final backgroundRefresh = viewModel.refreshProducts();
      repository.pending.removeAt(1).complete(Result.failure('offline'));
      await backgroundRefresh;
      repository.pending.removeAt(0).complete(Result.failure('offline'));
      await pullToRefresh;

      expect(_ids(viewModel), ['a']);
      expect(viewModel.status.type, StatusType.success);
      expect(viewModel.nextCursor, 'recommended:2');
      expect(viewModel.hasMore, isTrue);
    });

    test('a successful refresh after a failed one keeps the new feed position', () async {
      final repository = _ScriptedHomeRepository([
        _pageOf(['a'], nextCursor: 'recommended:old-2'),
        Result.failure('offline'),
        _pageOf(['x'], nextCursor: 'recommended:new-2'),
        Result.failure('offline'),
      ]);
      final viewModel = HomeViewModel(homeRepository: repository);

      await viewModel.fetchProducts();
      await viewModel.refreshProducts();
      await viewModel.refreshProducts();
      await viewModel.refreshProducts();

      expect(_ids(viewModel), ['x']);
      expect(viewModel.nextCursor, 'recommended:new-2');
      expect(viewModel.hasMore, isTrue);
    });

    test('a normal failure without the expired code does not restart', () async {
      final repository = _ScriptedHomeRepository([
        _pageOf(['a'], nextCursor: 'c-2'),
        Result.failure('Bad request', statusCode: 400),
      ]);
      final viewModel = HomeViewModel(homeRepository: repository);

      await viewModel.fetchProducts();
      await viewModel.loadMoreProducts();

      expect(repository.calls, hasLength(2));
      expect(_ids(viewModel), ['a']);
      expect(viewModel.homeLoadMoreError, isNotNull);
    });
  });
}

Product _productWithId(String id) {
  return Product(
    id: id,
    name: 'Item $id',
    description: 'A home test product',
    quality: 'GOOD',
    productImages: const [AppImages.product1],
    donation: 7,
    price: 7,
    securityFee: 1,
    likes: 0,
    number: 1,
    size: 'M',
    postageSizeId: 'small',
  );
}

Product _product({required int likes}) {
  return Product(
    id: 'home-product',
    name: 'Home item',
    description: 'A home test product',
    quality: 'GOOD',
    productImages: const [AppImages.product1],
    donation: 7,
    price: 7,
    securityFee: 1,
    likes: likes,
    number: 1,
    size: 'M',
    postageSizeId: 'small',
  );
}
