import 'dart:async';

import 'package:cherry_mvp/core/models/product.dart';
import 'package:cherry_mvp/core/router/nav_provider.dart';
import 'package:cherry_mvp/core/utils/result.dart';
import 'package:cherry_mvp/core/utils/status.dart';
import 'package:cherry_mvp/features/home/home_repository.dart';
import 'package:cherry_mvp/features/home/home_viewmodel.dart';
import 'package:cherry_mvp/features/liked_items/liked_items_view_model.dart';
import 'package:cherry_mvp/features/products/deleted_listings.dart';
import 'package:cherry_mvp/features/products/product_repository.dart';
import 'package:cherry_mvp/features/products/product_viewmodel.dart';
import 'package:cherry_mvp/features/profile/models/seller_listing.dart';
import 'package:cherry_mvp/features/profile/profile_listings_repository.dart';
import 'package:cherry_mvp/features/profile/profile_listings_view_model.dart';
import 'package:cherry_mvp/features/profile/public_user_profile_repository.dart';
import 'package:cherry_mvp/features/profile/public_user_profile_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/public_profile_fixtures.dart';
import 'support/unexpected_api_service.dart';

class _HomeRepository implements IHomeRepository {
  final responses = <Future<Result<ProductPage>>>[];

  @override
  Future<Result<ProductPage>> fetchProducts({
    int limit = 20,
    String? cursor,
    String? search,
    String? categoryId,
  }) => responses.removeAt(0);
}

class _ListingsRepository implements IProfileListingsRepository {
  final responses = <Future<Result<ProfileListingsPage>>>[];
  var requests = 0;

  @override
  Future<Result<ProfileListingsPage>> fetchListings({int limit = 20, String? cursor}) {
    requests++;
    return responses.removeAt(0);
  }
}

class _ProductRepository extends ProductRepository {
  _ProductRepository() : super(const UnexpectedApiService());

  final responses = <Future<Result<List<Product>>>>[];
  final likeResponse = Completer<Result<ProductLikeUpdate>>();
  final unlikeResponse = Completer<Result<ProductLikeUpdate>>();

  @override
  Future<Result<List<Product>>> fetchLikedProducts({LikedProductsPageListener? onConfirmedPage}) => responses.removeAt(0);

  @override
  Future<Result<ProductLikeUpdate>> likeProduct(Product product) => likeResponse.future;

  @override
  Future<Result<ProductLikeUpdate>> unlikeProduct(String productId) => unlikeResponse.future;
}

ProductPage _homePage(List<String> ids, {bool hasMore = false}) => ProductPage(
  products: ids.map(publicProfileProduct).toList(),
  limit: 20,
  nextCursor: hasMore ? 'next' : null,
  hasMore: hasMore,
);

ProfileListingsPage _listingsPage(List<String> ids, {bool hasMore = false}) => ProfileListingsPage(
  listings: ids.map((id) => SellerListing(id: id, name: id, imageUrls: const [], price: 7)).toList(),
  limit: 20,
  nextCursor: hasMore ? 'next' : null,
  hasMore: hasMore,
);

void main() {
  late DeletedListings deletedListings;

  setUp(() {
    deletedListings = DeletedListings();
  });

  tearDown(() => deletedListings.dispose());

  test('only a fresh active response can clear a hide, and never a deletion', () async {
    final stale = Completer<Result<ProductPage>>();
    final active = Product.fromJson({...publicProfileProduct('coat').toJson(), 'status': 'active'});
    final page = ProductPage(products: [active], limit: 20, nextCursor: null, hasMore: false);
    final repository = _HomeRepository()
      ..responses.addAll([
        stale.future,
        Future.value(Result.success(_homePage(['coat']))),
        Future.value(Result.success(page)),
        Future.value(Result.success(page)),
      ]);
    final home = HomeViewModel(homeRepository: repository, deletedListings: deletedListings);
    addTearDown(home.dispose);
    final loading = home.fetchProducts();
    deletedListings.setUnlisted('coat', true);
    stale.complete(Result.success(page));
    await loading;
    expect(home.products, isEmpty);
    home.clearForAccountChange();
    await home.fetchProducts();
    expect(home.products, isEmpty, reason: 'Missing status cannot prove restoration');
    await home.refreshProducts();
    expect(home.products, [active]);
    expect(deletedListings.hiddenFromPublic('coat'), isFalse);
    deletedListings.add('coat');
    await home.refreshProducts();
    expect(home.products, isEmpty);
    expect(deletedListings.contains('coat'), isTrue);
  });

  test('a complete liked-items refresh keeps the hidden heart but clears genuine omissions', () async {
    final coat = publicProfileProduct('coat');
    final latePage = Completer<Result<List<Product>>>();
    final repository = _ProductRepository()
      ..responses.addAll([
        Future.value(Result.success([coat, publicProfileProduct('removed')])),
        latePage.future,
        Future.value(Result.success([])),
      ]);
    final products = ProductViewModel(
      productRepository: repository,
      navigator: NavigationProvider(),
      deletedListings: deletedListings,
    );
    final likes = LikedItemsViewModel(
      productRepository: repository,
      productViewModel: products,
      deletedListings: deletedListings,
    );
    addTearDown(products.dispose);
    addTearDown(likes.dispose);
    await likes.loadLikedProducts();
    final loading = likes.loadLikedProducts();
    deletedListings.setUnlisted('coat', true);
    expect(likes.products.map((p) => p.id), ['removed']);
    latePage.complete(Result.success([]));
    await loading;
    expect(likes.products, isEmpty);
    expect(products.cachedLikedProducts, isEmpty);
    expect(products.isProductLiked('removed'), isFalse);
    expect(products.isProductLiked('coat'), isTrue);
    final restoring = deletedListings.beginRead();
    final refreshing = likes.loadLikedProducts();
    deletedListings.setUnlisted('coat', false, read: restoring);
    await refreshing;
    expect(likes.products, [coat]);
    expect(products.isProductLiked('coat'), isTrue);
    repository.responses.add(Future.value(Result.success([])));
    await products.hydrateLikedProducts();
    expect(products.isProductLiked('coat'), isFalse);
  });

  test('a response requested while hidden cannot erase a heart after restoration', () async {
    final coat = publicProfileProduct('coat');
    final pending = Completer<Result<List<Product>>>();
    final repository = _ProductRepository()..responses.add(pending.future);
    final products = ProductViewModel(
      productRepository: repository,
      navigator: NavigationProvider(),
      deletedListings: deletedListings,
    )..cacheLikedProducts([coat]);
    addTearDown(products.dispose);
    deletedListings.setUnlisted('coat', true);
    final loading = products.hydrateLikedProducts();
    deletedListings.setUnlisted('coat', false);
    pending.complete(Result.success([]));
    await loading;
    expect(products.isProductLiked('coat'), isTrue);
    expect(products.cachedLikedProducts, [coat]);
  });

  testWidgets('hide filters stale home, search, likes and public profile results until restored', (tester) async {
    final cards = [publicProfileProduct('coat'), publicProfileProduct('other')];
    final stale = Completer<Result<ProductPage>>();
    final homeRepo = _HomeRepository()
      ..responses.addAll([
        Future.value(Result.success(_homePage(['coat', 'other']))),
        stale.future,
        Future.value(Result.success(_homePage(['coat', 'other']))),
      ]);
    final home = HomeViewModel(homeRepository: homeRepo, deletedListings: deletedListings);
    final public = PublicUserProfileViewModel(
      userId: 'seller',
      repository: FakePublicProfileRepository((_, _) => Result.success(publicProfilePage(products: cards))),
      deletedListings: deletedListings,
    );
    final repository = _ProductRepository()..responses.add(Future.value(Result.success(cards)));
    final products = ProductViewModel(
      productRepository: repository,
      navigator: NavigationProvider(),
      deletedListings: deletedListings,
    );
    final likes = LikedItemsViewModel(
      productRepository: repository,
      productViewModel: products,
      deletedListings: deletedListings,
    );
    addTearDown(home.dispose);
    addTearDown(public.dispose);
    addTearDown(products.dispose);
    addTearDown(likes.dispose);
    await Future.wait([home.fetchProducts(), public.loadProfile(), likes.loadLikedProducts()]);
    home.updateSearchText('coat');
    await tester.pump(HomeViewModel.searchDebounceDuration);
    deletedListings.setUnlisted('coat', true);
    stale.complete(Result.success(_homePage(['coat', 'other'])));
    await tester.pump();
    for (final list in [
      home.products,
      home.searchProducts,
      public.products,
      likes.products,
      products.cachedLikedProducts,
    ]) {
      expect(list.map((p) => p.id), ['other']);
    }
    expect(deletedListings.contains('coat'), isFalse);
    expect(products.isProductLiked('coat'), isTrue);
    deletedListings.setUnlisted('coat', false);
    await Future.wait([home.refreshProducts(), public.loadProfile()]);
    for (final list in [home.products, public.products, likes.products, products.cachedLikedProducts]) {
      expect(list.map((p) => p.id), ['coat', 'other']);
    }
    deletedListings.add('coat');
    deletedListings.setUnlisted('coat', false);
    expect(deletedListings.hiddenFromPublic('coat'), isTrue);
  });

  test('an older response cannot undo a newer profile or detail visibility check', () async {
    const coat = SellerListing(
      id: 'coat',
      userId: 'seller',
      name: 'Coat',
      imageUrls: [],
      price: 7,
      status: 'active',
      number: 1,
    );
    const page = ProfileListingsPage(listings: [coat], limit: 20, nextCursor: null, hasMore: false);
    final pending = Completer<Result<ProfileListingsPage>>();
    final repository = _ListingsRepository()..responses.addAll([Future.value(Result.success(page)), pending.future]);
    final profile = ProfileListingsViewModel(
      repository: repository,
      deletedListings: deletedListings,
      currentUserIdProvider: () => 'seller',
    );
    addTearDown(profile.dispose);

    final oldDetails = deletedListings.beginRead();
    await profile.loadInitialListings();
    deletedListings.setUnlisted('coat', true, read: oldDetails);
    expect(profile.listings.single.isHidden, isFalse);

    final refresh = profile.refreshListings();
    deletedListings.setUnlisted('coat', true, read: deletedListings.beginRead());
    expect(profile.listings.single.isHidden, isTrue);
    pending.complete(Result.success(page));
    await refresh;
    expect(profile.listings.single.isHidden, isTrue);
    expect(repository.requests, 2);
  });

  test('seller visibility keeps later pages and supersedes a stale refresh', () async {
    const coat = SellerListing(
      id: 'coat', name: 'Coat', imageUrls: [], price: 7, userId: 'seller', status: 'active', number: 1,
    );
    const page = ProfileListingsPage(listings: [coat], limit: 20, nextCursor: null, hasMore: false);
    final stale = Completer<Result<ProfileListingsPage>>();
    final repository = _ListingsRepository()
      ..responses.addAll([
        Future.value(Result.success(_listingsPage(['first'], hasMore: true))),
        Future.value(Result.success(page)),
        stale.future,
        Future.value(Result.failure('Refresh failed')),
      ]);
    final model = ProfileListingsViewModel(
      repository: repository,
      deletedListings: deletedListings,
      currentUserIdProvider: () => 'seller',
    );
    addTearDown(model.dispose);
    await model.loadInitialListings();
    await model.loadMoreListings();
    await model.applyListingVisibility('coat', hidden: true);
    expect(model.listings.map((p) => p.id), ['first', 'coat']);
    expect(model.listings.last.isHidden, isTrue);
    expect(repository.requests, 2);
    await model.applyListingVisibility('coat', hidden: false);
    final oldRequest = model.refreshListings();
    deletedListings.setUnlisted('coat', true);
    await model.applyListingVisibility('coat', hidden: true);
    stale.complete(Result.success(page));
    await oldRequest;
    expect(model.listings.last.isHidden, isTrue);
    expect(deletedListings.hiddenFromPublic('coat'), isTrue);
    expect(model.hasRefreshError, isTrue);
  });

  testWidgets('home and search first pages filter deletion completed during their requests', (tester) async {
    final homeResponse = Completer<Result<ProductPage>>();
    final searchResponse = Completer<Result<ProductPage>>();
    final repository = _HomeRepository()..responses.addAll([homeResponse.future, searchResponse.future]);
    final reconciled = <String>[];
    final model = HomeViewModel(
      homeRepository: repository,
      deletedListings: deletedListings,
      beginProductLoad: () => (products) => reconciled.addAll(products.map((product) => product.id)),
    );
    addTearDown(model.dispose);
    final loading = model.fetchProducts();
    model.updateSearchText('coat');
    await tester.pump(HomeViewModel.searchDebounceDuration);

    deletedListings.add('removed');
    homeResponse.complete(Result.success(_homePage(['removed', 'home'])));
    searchResponse.complete(Result.success(_homePage(['removed', 'search'])));
    await loading;
    await tester.pump();

    expect(model.products.map((product) => product.id), ['home']);
    expect(model.searchProducts.map((product) => product.id), ['search']);
    expect(reconciled, ['home', 'search']);
  });

  testWidgets('deletion removes loaded feed and search cards and filters late pagination', (tester) async {
    final homeResponse = Completer<Result<ProductPage>>();
    final searchResponse = Completer<Result<ProductPage>>();
    final repository = _HomeRepository()
      ..responses.addAll([
        Future.value(Result.success(_homePage(['removed', 'keep'], hasMore: true))),
        Future.value(Result.success(_homePage(['removed', 'keep'], hasMore: true))),
        homeResponse.future,
        searchResponse.future,
      ]);
    final model = HomeViewModel(homeRepository: repository, deletedListings: deletedListings);
    addTearDown(model.dispose);
    await model.fetchProducts();
    model.updateSearchText('coat');
    await tester.pump(HomeViewModel.searchDebounceDuration);
    final loadingHome = model.loadMoreProducts();
    final loadingSearch = model.loadMoreSearchProducts();

    deletedListings.add('removed');
    expect(model.products.map((product) => product.id), ['keep']);
    expect(model.searchProducts.map((product) => product.id), ['keep']);
    homeResponse.complete(Result.success(_homePage(['removed', 'new-home'])));
    searchResponse.complete(Result.success(_homePage(['removed', 'new-search'])));
    await Future.wait([loadingHome, loadingSearch]);
    expect(model.products.map((product) => product.id), ['keep', 'new-home']);
    expect(model.searchProducts.map((product) => product.id), ['keep', 'new-search']);
  });

  test('profile first-page response cannot restore a confirmed deletion', () async {
    final response = Completer<Result<ProfileListingsPage>>();
    final repository = _ListingsRepository()..responses.add(response.future);
    final model = ProfileListingsViewModel(repository: repository, deletedListings: deletedListings);
    addTearDown(model.dispose);
    final loading = model.loadInitialListings();
    deletedListings.add('removed');
    response.complete(Result.success(_listingsPage(['removed', 'keep'])));
    await loading;
    expect(model.listings.map((listing) => listing.id), ['keep']);
  });

  for (final throwsError in [false, true]) {
    test('profile preserves deletion and exposes refresh failure, thrown: $throwsError', () async {
      final pagination = Completer<Result<ProfileListingsPage>>();
      final refreshResponse = Completer<Result<ProfileListingsPage>>();
      final repository = _ListingsRepository()
        ..responses.addAll([
          Future.value(Result.success(_listingsPage(['removed', 'keep'], hasMore: true))),
          pagination.future,
          refreshResponse.future,
          Future.value(Result.success(_listingsPage(['removed', 'keep']))),
        ]);
      final model = ProfileListingsViewModel(repository: repository, deletedListings: deletedListings);
      addTearDown(model.dispose);
      await model.loadInitialListings();
      final loadingMore = model.loadMoreListings();
      deletedListings.add('removed');
      pagination.complete(Result.success(_listingsPage(['removed', 'new'])));
      await loadingMore;
      expect(model.listings.map((listing) => listing.id), ['keep', 'new']);

      final refreshing = model.refreshListings();
      if (throwsError) {
        refreshResponse.completeError(StateError('network failed'));
      } else {
        refreshResponse.complete(Result.failure('network failed'));
      }
      await refreshing;
      expect(model.listings.map((listing) => listing.id), ['keep', 'new']);
      expect(model.hasRefreshError, isTrue);
      expect(model.status.type, StatusType.success);
      await model.refreshListings();
      expect(model.hasRefreshError, isFalse);
      expect(model.listings.map((listing) => listing.id), ['keep']);
    });
  }

  test('profile rejects a response after the account changes without an auth notification', () async {
    var accountId = 'account-a';
    final response = Completer<Result<ProfileListingsPage>>();
    final repository = _ListingsRepository()..responses.add(response.future);
    final model = ProfileListingsViewModel(
      repository: repository,
      deletedListings: deletedListings,
      currentUserIdProvider: () => accountId,
    );
    addTearDown(model.dispose);
    final loading = model.loadInitialListings();
    accountId = 'account-b';
    response.complete(Result.success(_listingsPage(['account-a-listing'])));
    await loading;
    expect(model.accountOwnerId, 'account-b');
    expect(model.listings, isEmpty);
    expect(model.status.type, StatusType.uninitialized);
  });

  test('profile auth notifications invalidate an old request even after switching back', () async {
    String? accountId = 'account-a';
    final response = Completer<Result<ProfileListingsPage>>();
    final repository = _ListingsRepository()
      ..responses.addAll([
        Future.value(Result.success(_listingsPage(['removed'], hasMore: true))),
        response.future,
        Future.value(Result.success(_listingsPage(['removed', 'new']))),
      ]);
    final model = ProfileListingsViewModel(
      repository: repository,
      deletedListings: deletedListings,
      currentUserIdProvider: () => accountId,
    );
    addTearDown(model.dispose);
    await model.loadInitialListings();
    final loading = model.loadMoreListings();
    accountId = null;
    model.updateCurrentAccount();
    await model.loadInitialListings();
    expect(repository.requests, 2);
    expect(model.listings, isEmpty);
    deletedListings.add('removed');
    accountId = 'account-a';
    model.updateCurrentAccount();
    await model.loadInitialListings();
    response.complete(Result.success(_listingsPage(['stale'])));
    await loading;
    expect(model.accountOwnerId, 'account-a');
    expect(model.listings.map((listing) => listing.id), ['new']);
  });

  test('selected details, liked state and cached counts stay removed after stale updates', () async {
    final repository = _ProductRepository();
    final product = publicProfileProduct('removed');
    final model = ProductViewModel(
      productRepository: repository,
      navigator: NavigationProvider(),
      deletedListings: deletedListings,
    );
    addTearDown(model.dispose);
    model.setProduct(product);
    model.cacheLikedProducts([product]);
    final like = model.setProductLiked(product, true);
    expect(model.isLikeUpdatePending(product.id), isTrue);
    deletedListings.add(product.id);
    expect(model.product, isNull);
    expect(model.cachedLikedProducts, isEmpty);
    expect(model.isProductLiked(product.id), isFalse);
    expect(model.isLikeUpdatePending(product.id), isFalse);

    repository.likeResponse.complete(Result.success(const ProductLikeUpdate(liked: true, likes: 5)));
    expect((await like).isSuccess, isFalse);
    model.setProduct(product);
    model.applyListingUpdate(product);
    model.cacheLikedProducts([product]);
    model.setCachedLikeState(product.id, true);
    model.clearUserState();
    model.setProduct(product);
    expect(model.product, isNull);
    expect(model.cachedLikedProducts, isEmpty);
    expect(model.getLikesCount(product), 0);
    expect(model.isProductLiked(product.id), isFalse);
  });

  test('liked-items hydration and an open liked list filter late deleted products', () async {
    final hydrationResponse = Completer<Result<List<Product>>>();
    final likedResponse = Completer<Result<List<Product>>>();
    final repository = _ProductRepository()..responses.addAll([hydrationResponse.future, likedResponse.future]);
    final productModel = ProductViewModel(
      productRepository: repository,
      navigator: NavigationProvider(),
      deletedListings: deletedListings,
    );
    final likedModel = LikedItemsViewModel(
      productRepository: repository,
      productViewModel: productModel,
      deletedListings: deletedListings,
    );
    addTearDown(likedModel.dispose);
    addTearDown(productModel.dispose);
    final hydrating = productModel.hydrateLikedProducts();
    final loading = likedModel.loadLikedProducts();
    deletedListings.add('removed');
    final products = [publicProfileProduct('removed'), publicProfileProduct('keep')];
    hydrationResponse.complete(Result.success(products));
    likedResponse.complete(Result.success(products));
    await Future.wait([hydrating, loading]);
    expect(likedModel.products.map((product) => product.id), ['keep']);
    expect(productModel.cachedLikedProducts.map((product) => product.id), ['keep']);
    deletedListings.add('keep');
    expect(likedModel.products, isEmpty);
    expect(likedModel.status, LikedItemsStatus.empty);
    expect(productModel.cachedLikedProducts, isEmpty);
  });

  test('deletion during an unlike request cannot remove a different liked item', () async {
    final products = [publicProfileProduct('first'), publicProfileProduct('unlike'), publicProfileProduct('keep')];
    final repository = _ProductRepository()..responses.add(Future.value(Result.success(products)));
    final productModel = ProductViewModel(
      productRepository: repository,
      navigator: NavigationProvider(),
      deletedListings: deletedListings,
    );
    final likedModel = LikedItemsViewModel(
      productRepository: repository,
      productViewModel: productModel,
      deletedListings: deletedListings,
    );
    addTearDown(likedModel.dispose);
    addTearDown(productModel.dispose);
    await likedModel.loadLikedProducts();
    final unliking = likedModel.unlikeProduct(products[1]);
    deletedListings.add('first');
    repository.unlikeResponse.complete(Result.success(const ProductLikeUpdate(liked: false, likes: 0)));
    expect(await unliking, isTrue);
    expect(likedModel.products.map((product) => product.id), ['keep']);
  });

  for (final pagination in [false, true]) {
    test('public profile filters deletion during ${pagination ? 'pagination' : 'first page'}', () async {
      final response = Completer<Result<PublicUserProfilePage>>();
      final repository = FakePublicProfileRepository(
        (_, cursor) => pagination && cursor == null
            ? Result.success(publicProfilePage(products: [publicProfileProduct('removed')], cursor: 'next'))
            : response.future,
      );
      final model = PublicUserProfileViewModel(
        userId: 'seller',
        repository: repository,
        deletedListings: deletedListings,
      );
      addTearDown(model.dispose);
      late Future<void> loading;
      if (pagination) {
        await model.loadProfile();
        loading = model.loadMore();
      } else {
        loading = model.loadProfile();
      }
      deletedListings.add('removed');
      expect(model.products, isEmpty);
      response.complete(
        Result.success(publicProfilePage(products: [publicProfileProduct('removed'), publicProfileProduct('keep')])),
      );
      await loading;
      expect(model.products.map((product) => product.id), ['keep']);
      expect(model.status, PublicProfileStatus.ready);
    });
  }

  test('disposed feed, profile and liked views ignore late reads and deletion events', () async {
    final homeResponse = Completer<Result<ProductPage>>();
    final profileResponse = Completer<Result<ProfileListingsPage>>();
    final likedResponse = Completer<Result<List<Product>>>();
    final productRepository = _ProductRepository()..responses.add(likedResponse.future);
    final productModel = ProductViewModel(
      productRepository: productRepository,
      navigator: NavigationProvider(),
      deletedListings: deletedListings,
    );
    final homeModel = HomeViewModel(
      homeRepository: _HomeRepository()..responses.add(homeResponse.future),
      deletedListings: deletedListings,
    );
    final profileModel = ProfileListingsViewModel(
      repository: _ListingsRepository()..responses.add(profileResponse.future),
      deletedListings: deletedListings,
    );
    final likedModel = LikedItemsViewModel(
      productRepository: productRepository,
      productViewModel: productModel,
      deletedListings: deletedListings,
    );
    final loading = [homeModel.fetchProducts(), profileModel.loadInitialListings(), likedModel.loadLikedProducts()];
    homeModel.dispose();
    profileModel.dispose();
    likedModel.dispose();
    productModel.dispose();
    deletedListings.add('removed');
    homeResponse.complete(Result.success(_homePage(['removed'])));
    profileResponse.complete(Result.success(_listingsPage(['removed'])));
    likedResponse.complete(Result.success([publicProfileProduct('removed')]));
    await Future.wait(loading);
    expect(homeModel.products, isEmpty);
    expect(profileModel.listings, isEmpty);
    expect(likedModel.products, isEmpty);
  });
}
