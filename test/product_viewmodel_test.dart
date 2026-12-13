import 'dart:async';

import 'package:cherry_mvp/core/config/app_images.dart';
import 'package:cherry_mvp/core/models/product.dart';
import 'package:cherry_mvp/core/router/nav_provider.dart';
import 'package:cherry_mvp/core/utils/result.dart';
import 'package:cherry_mvp/features/products/product_repository.dart';
import 'package:cherry_mvp/features/products/product_viewmodel.dart';
import 'package:cherry_mvp/features/products/safety_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/unexpected_api_service.dart';

class _LikeUpdateRepository extends ProductRepository {
  _LikeUpdateRepository({
    required this.likeUpdate,
    required this.unlikeUpdate,
    this.likedProductsResult,
    this.likedProductsCompleters = const [],
  }) : super(const UnexpectedApiService());

  final ProductLikeUpdate likeUpdate;
  final ProductLikeUpdate unlikeUpdate;
  final Result<List<Product>>? likedProductsResult;
  final List<Completer<Result<List<Product>>>> likedProductsCompleters;
  int fetchLikedProductsCount = 0;

  @override
  Future<Result<List<Product>>> fetchLikedProducts({LikedProductsPageListener? onConfirmedPage}) async {
    fetchLikedProductsCount++;
    if (fetchLikedProductsCount <= likedProductsCompleters.length) {
      return likedProductsCompleters[fetchLikedProductsCount - 1].future;
    }
    return likedProductsResult ?? Result.success(const <Product>[]);
  }

  @override
  Future<Result<ProductLikeUpdate>> likeProduct(Product product) async {
    return Result.success(likeUpdate);
  }

  @override
  Future<Result<ProductLikeUpdate>> unlikeProduct(String productId) async {
    return Result.success(unlikeUpdate);
  }
}

class _SafetyRepositoryStub extends SafetyRepository {
  _SafetyRepositoryStub({required this.blockCompleters}) : super(const UnexpectedApiService());

  final List<Completer<Result<void>>> blockCompleters;
  int blockCalls = 0;

  @override
  Future<Result<void>> blockUser(String userId) {
    blockCalls += 1;
    return blockCompleters[blockCalls - 1].future;
  }
}

void main() {
  test(
    'keeps API like counts consistent across like, refresh and unlike',
    () async {
      final repository = _LikeUpdateRepository(
        likeUpdate: const ProductLikeUpdate(liked: true, likes: 1),
        unlikeUpdate: const ProductLikeUpdate(liked: false, likes: 0),
      );
      final viewModel = ProductViewModel(
        productRepository: repository,
        navigator: NavigationProvider(),
      );
      final originalHomeProduct = _product(likes: 0);

      expect(viewModel.getLikesCount(originalHomeProduct), 0);

      final olderFeed = viewModel.beginProductCountRefresh();
      final liked = await viewModel.setProductLiked(originalHomeProduct, true);

      olderFeed([originalHomeProduct]);
      expect(liked.value, isTrue);
      expect(viewModel.isProductLiked(originalHomeProduct.id), isTrue);
      expect(viewModel.getLikesCount(originalHomeProduct), 1);

      final likedApiProduct = _product(likes: 2);
      viewModel.cacheLikedProducts([likedApiProduct]);

      expect(viewModel.getLikesCount(likedApiProduct), 2);
      expect(viewModel.getLikesCount(originalHomeProduct), 2);

      final refreshedHomeProduct = _product(likes: 1);
      viewModel.beginProductCountRefresh()([refreshedHomeProduct]);

      expect(viewModel.getLikesCount(refreshedHomeProduct), 1);

      final unliked = await viewModel.setProductLiked(
        refreshedHomeProduct,
        false,
      );

      expect(unliked.value, isFalse);
      expect(viewModel.isProductLiked(refreshedHomeProduct.id), isFalse);
      expect(viewModel.getLikesCount(refreshedHomeProduct), 0);

      final unlikedApiProduct = _product(likes: 0);
      viewModel.beginProductCountRefresh()([unlikedApiProduct]);

      expect(viewModel.getLikesCount(unlikedApiProduct), 0);
    },
  );

  test('cold Home keeps the newer feed count when an older liked-items read finishes', () async {
    final pendingLikes = Completer<Result<List<Product>>>();
    final model = ProductViewModel(
      productRepository: _LikeUpdateRepository(
        likeUpdate: const ProductLikeUpdate(liked: true, likes: 1),
        unlikeUpdate: const ProductLikeUpdate(liked: false, likes: 0),
        likedProductsCompleters: [pendingLikes],
      ),
      navigator: NavigationProvider(),
    );
    addTearDown(model.dispose);
    final hydration = model.hydrateLikedProducts();
    final feedProduct = _product(likes: 4);
    model.beginProductCountRefresh()([feedProduct]);
    pendingLikes.complete(Result.success([_product(likes: 3)]));
    expect((await hydration).isSuccess, isTrue);
    expect(model.isProductLiked(feedProduct.id), isTrue);
    expect(model.getLikesCount(feedProduct), 4);
  });

  test('uses an idempotent API count without adding another like', () async {
    final product = _product(likes: 1);
    final viewModel = ProductViewModel(
      productRepository: _LikeUpdateRepository(
        likeUpdate: const ProductLikeUpdate(liked: true, likes: 1),
        unlikeUpdate: const ProductLikeUpdate(liked: false, likes: 0),
      ),
      navigator: NavigationProvider(),
    );

    await viewModel.setProductLiked(product, true);

    expect(viewModel.getLikesCount(product), 1);
  });

  test('shares concurrent liked-state hydration requests', () async {
    final repository = _LikeUpdateRepository(
      likeUpdate: const ProductLikeUpdate(liked: true, likes: 1),
      unlikeUpdate: const ProductLikeUpdate(liked: false, likes: 0),
    );
    final viewModel = ProductViewModel(
      productRepository: repository,
      navigator: NavigationProvider(),
    );

    final firstHydration = viewModel.hydrateLikedProducts();
    final secondHydration = viewModel.hydrateLikedProducts();
    await Future.wait([firstHydration, secondHydration]);

    expect(identical(firstHydration, secondHydration), isTrue);
    expect(repository.fetchLikedProductsCount, 1);
  });

  test('restores liked state from the API after a fresh start', () async {
    final product = _product(likes: 1);
    final viewModel = ProductViewModel(
      productRepository: _LikeUpdateRepository(
        likeUpdate: const ProductLikeUpdate(liked: true, likes: 1),
        unlikeUpdate: const ProductLikeUpdate(liked: false, likes: 0),
        likedProductsResult: Result.success([product]),
      ),
      navigator: NavigationProvider(),
    );

    expect(viewModel.isProductLiked(product.id), isFalse);

    final result = await viewModel.hydrateLikedProducts();

    expect(result.isSuccess, isTrue);
    expect(viewModel.isProductLiked(product.id), isTrue);
    expect(viewModel.getLikesCount(product), 1);
  });

  test('keeps overlapping hydration results within their account', () async {
    var currentUserId = 'account-a';
    final accountAHydration = Completer<Result<List<Product>>>();
    final accountBHydration = Completer<Result<List<Product>>>();
    final repository = _LikeUpdateRepository(
      likeUpdate: const ProductLikeUpdate(liked: true, likes: 1),
      unlikeUpdate: const ProductLikeUpdate(liked: false, likes: 0),
      likedProductsCompleters: [accountAHydration, accountBHydration],
    );
    final viewModel = ProductViewModel(
      productRepository: repository,
      navigator: NavigationProvider(),
      currentUserIdProvider: () => currentUserId,
    );

    final firstHydration = viewModel.hydrateLikedProducts();
    currentUserId = 'account-b';
    viewModel.clearUserState();
    final secondHydration = viewModel.hydrateLikedProducts();

    expect(identical(firstHydration, secondHydration), isFalse);
    expect(repository.fetchLikedProductsCount, 2);

    accountAHydration.complete(
      Result.success([_product(id: 'account-a-product', likes: 1)]),
    );
    final firstResult = await firstHydration;

    expect(firstResult.isSuccess, isFalse);
    expect(viewModel.isProductLiked('account-a-product'), isFalse);

    final sharedSecondHydration = viewModel.hydrateLikedProducts();
    expect(identical(secondHydration, sharedSecondHydration), isTrue);
    expect(repository.fetchLikedProductsCount, 2);

    accountBHydration.complete(
      Result.success([_product(id: 'account-b-product', likes: 1)]),
    );
    final secondResult = await secondHydration;

    expect(secondResult.isSuccess, isTrue);
    expect(viewModel.isProductLiked('account-a-product'), isFalse);
    expect(viewModel.isProductLiked('account-b-product'), isTrue);
  });

  test('coalesces notifications for lazily detected account changes', () async {
    var currentUserId = 'account-a';
    final viewModel = ProductViewModel(
      productRepository: _LikeUpdateRepository(
        likeUpdate: const ProductLikeUpdate(liked: true, likes: 1),
        unlikeUpdate: const ProductLikeUpdate(liked: false, likes: 0),
      ),
      navigator: NavigationProvider(),
      currentUserIdProvider: () => currentUserId,
    );
    viewModel.isProductLiked('liked-product');
    var notificationCount = 0;
    viewModel.addListener(() => notificationCount++);

    currentUserId = 'account-b';
    viewModel.isProductLiked('liked-product');
    currentUserId = 'account-c';
    viewModel.cachedLikedProducts;

    expect(notificationCount, 0);
    await Future<void>.microtask(() {});
    expect(notificationCount, 1);
  });

  test('explicit clearing cancels a pending account-change notification', () async {
    var currentUserId = 'account-a';
    final viewModel = ProductViewModel(
      productRepository: _LikeUpdateRepository(
        likeUpdate: const ProductLikeUpdate(liked: true, likes: 1),
        unlikeUpdate: const ProductLikeUpdate(liked: false, likes: 0),
      ),
      navigator: NavigationProvider(),
      currentUserIdProvider: () => currentUserId,
    );
    viewModel.isProductLiked('liked-product');
    var notificationCount = 0;
    viewModel.addListener(() => notificationCount++);

    currentUserId = 'account-b';
    viewModel.isProductLiked('liked-product');
    viewModel.clearUserState();

    expect(notificationCount, 1);
    await Future<void>.microtask(() {});
    expect(notificationCount, 1);
  });

  test('skips a pending account-change notification after disposal', () async {
    var currentUserId = 'account-a';
    final viewModel = ProductViewModel(
      productRepository: _LikeUpdateRepository(
        likeUpdate: const ProductLikeUpdate(liked: true, likes: 1),
        unlikeUpdate: const ProductLikeUpdate(liked: false, likes: 0),
      ),
      navigator: NavigationProvider(),
      currentUserIdProvider: () => currentUserId,
    );
    viewModel.isProductLiked('liked-product');
    var notificationCount = 0;
    viewModel.addListener(() => notificationCount++);

    currentUserId = 'account-b';
    viewModel.isProductLiked('liked-product');
    viewModel.dispose();

    await Future<void>.microtask(() {});
    expect(notificationCount, 0);
  });

  test('failed refresh preserves the current account’s confirmed heart and count', () async {
    final product = _product(likes: 1);
    final viewModel = ProductViewModel(
      productRepository: _LikeUpdateRepository(
        likeUpdate: const ProductLikeUpdate(liked: true, likes: 1),
        unlikeUpdate: const ProductLikeUpdate(liked: false, likes: 0),
        likedProductsResult: Result.failure('Load failed'),
      ),
      navigator: NavigationProvider(),
    )..cacheLikedProducts([product]);

    final result = await viewModel.hydrateLikedProducts();

    expect(result.isSuccess, isFalse);
    expect(viewModel.isProductLiked(product.id), isTrue);
    expect(viewModel.cachedLikedProducts, [product]);
    expect(viewModel.getLikesCount(product), 1);
  });

  test('old safety requests do not clear newer account pending actions', () async {
    var currentUserId = 'account-a';
    final firstBlock = Completer<Result<void>>();
    final secondBlock = Completer<Result<void>>();
    final safetyRepository = _SafetyRepositoryStub(
      blockCompleters: [firstBlock, secondBlock],
    );
    final viewModel = ProductViewModel(
      productRepository: _LikeUpdateRepository(
        likeUpdate: const ProductLikeUpdate(liked: true, likes: 1),
        unlikeUpdate: const ProductLikeUpdate(liked: false, likes: 0),
      ),
      safetyRepository: safetyRepository,
      navigator: NavigationProvider(),
      currentUserIdProvider: () => currentUserId,
    );

    final accountAAction = viewModel.blockSeller('seller-1');
    currentUserId = 'account-b';
    viewModel.clearUserState();
    final accountBAction = viewModel.blockSeller('seller-1');

    firstBlock.complete(Result.success(null));
    await accountAAction;

    final duplicateResult = await viewModel.blockSeller('seller-1');
    expect(duplicateResult.isSuccess, isFalse);
    expect(safetyRepository.blockCalls, 2);

    secondBlock.complete(Result.success(null));
    await accountBAction;
  });
}

Product _product({String id = 'liked-product', required int likes}) {
  return Product(
    id: id,
    name: 'Liked item',
    description: 'A liked test product',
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
