import 'package:cherry_mvp/features/liked_items/liked_items_view_model.dart';
import 'dart:async';

import 'package:cherry_mvp/core/config/app_images.dart';
import 'package:cherry_mvp/core/config/feature_flags.dart';
import 'package:cherry_mvp/core/config/app_strings.dart';
import 'package:cherry_mvp/features/welcome/widgets/auth_gate.dart';
import 'package:cherry_mvp/core/models/category.dart';
import 'package:cherry_mvp/core/models/product.dart';
import 'package:cherry_mvp/core/router/nav_provider.dart';
import 'package:cherry_mvp/core/router/nav_routes.dart';
import 'package:cherry_mvp/core/services/network/api_service.dart';
import 'package:cherry_mvp/core/utils/result.dart';
import 'package:cherry_mvp/features/auth/auth_view_model.dart';
import 'package:cherry_mvp/features/categories/category_repository.dart';
import 'package:cherry_mvp/features/categories/category_view_model.dart';
import 'package:cherry_mvp/features/charity_page/charity_model.dart';
import 'package:cherry_mvp/features/charity_page/charity_repository.dart';
import 'package:cherry_mvp/features/charity_page/charity_viewmodel.dart';
import 'package:cherry_mvp/features/discover/discover_page.dart';
import 'package:cherry_mvp/features/discover/discover_repository.dart';
import 'package:cherry_mvp/features/discover/discover_viewmodel.dart';
import 'package:cherry_mvp/features/donation/donation_page.dart';
import 'package:cherry_mvp/features/donation/donation_repository.dart';
import 'package:cherry_mvp/features/donation/donation_view_model.dart';
import 'package:cherry_mvp/features/home/home_page.dart';
import 'package:cherry_mvp/features/home/home_repository.dart';
import 'package:cherry_mvp/features/home/home_viewmodel.dart';
import 'package:cherry_mvp/features/home/widgets/bottom_nav_bar.dart';
import 'package:cherry_mvp/features/home/widgets/discover_button.dart';
import 'package:cherry_mvp/features/home/widgets/home_screen.dart';
import 'package:cherry_mvp/features/login/login_repository.dart';
import 'package:cherry_mvp/features/login/login_viewmodel.dart';
import 'package:cherry_mvp/features/notifications/notifications_repository.dart';
import 'package:cherry_mvp/features/notifications/notifications_view_model.dart';
import 'package:cherry_mvp/features/orders/models/order_summary.dart';
import 'package:cherry_mvp/features/orders/orders_repository.dart';
import 'package:cherry_mvp/features/orders/widgets/delivery_reminder_host.dart';
import 'package:cherry_mvp/features/orders/widgets/delivery_timer_bubble.dart';
import 'package:cherry_mvp/features/search/widgets/search.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cherry_mvp/features/orders/orders_view_model.dart';
import 'package:cherry_mvp/features/products/product_repository.dart';
import 'package:cherry_mvp/features/products/product_viewmodel.dart';
import 'package:cherry_mvp/features/profile/profile_page.dart';
import 'package:cherry_mvp/features/profile/models/seller_listing.dart';
import 'package:cherry_mvp/features/profile/profile_listings_repository.dart';
import 'package:cherry_mvp/features/profile/profile_listings_view_model.dart';
import 'package:cherry_mvp/features/profile/public_user_profile.dart';
import 'package:cherry_mvp/features/profile/public_user_profile_repository.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:provider/provider.dart';

class _HomeRepositoryStub implements IHomeRepository {
  _HomeRepositoryStub([this.productsForCategory]);

  final List<Product> Function(String? categoryId)? productsForCategory;
  Completer<Result<ProductPage>>? pendingFetch;

  @override
  Future<Result<ProductPage>> fetchProducts({
    int limit = 20,
    String? cursor,
    String? search,
    String? categoryId,
  }) async {
    final pending = pendingFetch;
    if (pending != null) {
      pendingFetch = null;
      return pending.future;
    }
    return Result.success(
      ProductPage(
        products: productsForCategory?.call(categoryId) ?? const <Product>[],
        limit: 20,
        nextCursor: null,
        hasMore: false,
      ),
    );
  }
}

class _NotificationsStub extends Fake implements INotificationsRepository {
  @override
  Future<Result<NotificationPageResult>> fetchNotifications({String? cursor}) async =>
      Result.success(const NotificationPageResult(notifications: [], nextCursor: null, hasMore: false));

  @override
  Future<Result<int>> fetchUnreadCount() async => Result.success(0);
}

class _OrdersRepositoryStub extends Fake implements IOrdersRepository {
  final List<OrderSummary> orders;
  int failReminderFetches;
  _OrdersRepositoryStub([this.orders = const [], this.failReminderFetches = 0]);

  @override
  Future<Result<dynamic>> confirmOrderReceived(String orderId) async {
    return Result.success(null);
  }

  @override
  Future<Result<List<OrderSummary>>> fetchOrders({bool deliveryRemindersOnly = false}) async {
    if (deliveryRemindersOnly && failReminderFetches > 0) {
      failReminderFetches--;
      return Result.failure('Temporary error');
    }
    return Result.success(orders);
  }

  @override
  Future<Result<dynamic>> submitOrderDispute(
    String orderId, {
    required String reason,
    String? message,
  }) async {
    return Result.success(null);
  }
}

class _ProfileListingsRepositoryStub implements IProfileListingsRepository {
  List<SellerListing> listings = [];
  int fetchCount = 0;

  @override
  Future<Result<ProfileListingsPage>> fetchListings({
    int limit = 20,
    String? cursor,
  }) async {
    fetchCount++;
    return Result.success(
      ProfileListingsPage(
        listings: List.of(listings),
        limit: 20,
        nextCursor: null,
        hasMore: false,
      ),
    );
  }
}

class _CategoryRepositoryStub implements ICategoryRepository {
  _CategoryRepositoryStub([this.categories = const []]);

  final List<Category> categories;

  @override
  Future<Result<List<Category>>> fetchCategories() async => Result.success(categories);
}

class _CharityRepositoryStub implements ICharityRepository {
  @override
  Future<Result<List<Charity>>> fetchCharities() async => Result.success([]);
}

class _DonationRepositoryStub extends Fake implements IDonationRepository {}

class _ProductRepositoryStub extends ProductRepository {
  _ProductRepositoryStub() : super(_ApiServiceMock());

  int otherLikes = 0;
  bool liked = false;
  bool reject = false;
  Completer<Result<List<Product>>>? pendingRead;

  @override
  Future<Result<ProductLikeUpdate>> likeProduct(Product product) async {
    if (reject) return Result.failure('Test save failed');
    liked = true;
    return Result.success(ProductLikeUpdate(liked: true, likes: otherLikes + 1));
  }

  @override
  Future<Result<ProductLikeUpdate>> unlikeProduct(String id) async {
    if (reject) return Result.failure('Test save failed');
    liked = false;
    return Result.success(ProductLikeUpdate(liked: false, likes: otherLikes));
  }

  @override
  Future<Result<List<Product>>> fetchLikedProducts({LikedProductsPageListener? onConfirmedPage}) async {
    if (pendingRead != null) return pendingRead!.future;
    return Result.success(
      liked
          ? [
              Product.fromJson({..._firstProduct.toJson(), 'likes': otherLikes + 1}),
            ]
          : [],
    );
  }
}

class _NavigationObserver extends NavigatorObserver {
  final List<Route<dynamic>> pushedRoutes = [];
  final List<Route<dynamic>> poppedRoutes = [];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pushedRoutes.add(route);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    poppedRoutes.add(route);
  }
}

class _ApiServiceMock extends Mock implements ApiService {}

class _FirebaseAuthMock extends Mock implements FirebaseAuth {
  @override
  Stream<User?> userChanges() => Stream.value(currentUser);
}

class _UserFake extends Fake implements User {
  @override
  String get uid => 'test-user';

  @override
  String? get email => 'test@example.com';

  @override
  String? get displayName => 'Test User';

  @override
  String? get photoURL => null;

  @override
  String? get phoneNumber => null;
}

class _UserDocumentSnapshotFake extends Fake
    implements DocumentSnapshot<Map<String, dynamic>> {
  @override
  bool get exists => false;

  @override
  Map<String, dynamic>? data() => null;
}

class _UserDocumentReferenceFake extends Fake
    implements DocumentReference<Map<String, dynamic>> {
  @override
  Future<DocumentSnapshot<Map<String, dynamic>>> get([
    GetOptions? options,
  ]) async => _UserDocumentSnapshotFake();
}

class _UsersCollectionFake extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  final _UserDocumentReferenceFake document = _UserDocumentReferenceFake();

  @override
  DocumentReference<Map<String, dynamic>> doc([String? path]) => document;
}

class _FirebaseFirestoreFake extends Fake implements FirebaseFirestore {
  final _UsersCollectionFake users = _UsersCollectionFake();

  @override
  CollectionReference<Map<String, dynamic>> collection(String path) => users;
}

class _LoginRepositoryMock extends Mock implements LoginRepository {}

class _PublicProfileRepositoryStub implements IPublicUserProfileRepository {
  @override
  Future<Result<PublicUser>> fetchUser(String userId) async {
    return Result.success(PublicUser(id: userId, username: 'Shelly'));
  }

  @override
  Future<Result<PublicUserProfilePage>> fetchProfile(
    String userId, {
    int limit = 20,
    String? cursor,
  }) async {
    return Result.success(
      PublicUserProfilePage(
        user: PublicUser(id: userId, username: 'Shelly'),
        products: const [],
        nextCursor: null,
        hasMore: false,
      ),
    );
  }
}

Future<NavigationProvider> _pumpHomePage(
  WidgetTester tester, {
  _HomeRepositoryStub? homeRepository,
  _ProductRepositoryStub? likeRepository,
  _ProfileListingsRepositoryStub? listingsRepository,
  NavigatorObserver? observer,
  _OrdersRepositoryStub? ordersRepository,
  List<Category> categories = const [],
  List<Product> Function(String? categoryId)? productsForCategory,
  bool authenticated = true,
  bool startAtGate = false,
}) async {
  final navigator = NavigationProvider();
  final orders = ordersRepository ?? _OrdersRepositoryStub();
  final firebaseAuth = _FirebaseAuthMock();
  final user = _UserFake();
  when(firebaseAuth.currentUser).thenReturn(authenticated ? user : null);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<NavigationProvider>.value(value: navigator),
        Provider<FirebaseAuth>.value(value: firebaseAuth),
        ChangeNotifierProvider(create: (_) => LoginViewModel(loginRepository: _LoginRepositoryMock(), navigator: navigator)),
        Provider<IPublicUserProfileRepository>(
          create: (_) => _PublicProfileRepositoryStub(),
        ),
        Provider<IOrdersRepository>.value(value: orders),
        ChangeNotifierProvider(create: (_) => NotificationsViewModel(repository: _NotificationsStub())),
        ChangeNotifierProvider(create: (_) => SearchController()),
        Provider<ProductRepository>(create: (_) => likeRepository ?? _ProductRepositoryStub()),
        ChangeNotifierProvider(
          create: (context) => ProductViewModel(
            productRepository: context.read<ProductRepository>(),
            currentUserIdProvider: likeRepository == null ? null : () => 'buyer',
            navigator: navigator,
          ),
        ),
        ChangeNotifierProvider(
          create: (context) => HomeViewModel(
            homeRepository: homeRepository ?? _HomeRepositoryStub(productsForCategory),
            beginProductLoad: context.read<ProductViewModel>().beginProductCountRefresh,
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => DiscoverViewModel(discoverRepository: DiscoverRepository()),
        ),
        ChangeNotifierProvider(
          create: (_) => OrdersViewModel(repository: orders),
        ),
        ChangeNotifierProvider(
          create: (_) => ProfileListingsViewModel(
            repository: listingsRepository ?? _ProfileListingsRepositoryStub(),
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => DonationViewModel(
            donationRepository: _DonationRepositoryStub(),
            navigator: navigator,
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => CategoryViewModel(
            categoryRepository: _CategoryRepositoryStub(categories),
            navigator: navigator,
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => CharityViewModel(
            charityRepository: _CharityRepositoryStub(),
            navigator: navigator,
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => AuthViewModel(
            loginRepository: _LoginRepositoryMock(),
            navigator: navigator,
            firebaseAuth: firebaseAuth,
            firestore: _FirebaseFirestoreFake(),
            apiService: _ApiServiceMock(),
          ),
        ),
      ],
      child: MaterialApp(
        navigatorKey: navigator.navigatorKey,
        navigatorObservers: [?observer],
        routes: {AppRoutes.login: (_) => const Scaffold(body: Text('Login'))},
        onGenerateRoute: AppRoutes.generateRoute,
        home: startAtGate
            ? const AuthGate()
            : ordersRepository == null
            ? const HomePage()
            : DeliveryReminderHost(
                userId: 'buyer',
                builder: (_, timer) => HomePage(deliveryTimer: timer),
              ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return navigator;
}

Future<void> _openOrders(WidgetTester tester) async {
  await tester.tap(find.text('Profile'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Orders'));
  await tester.pumpAndSettle();
}

void main() {
  group('listing hearts', () {
    Product currentFirst(_ProductRepositoryStub repo, {int? likes}) =>
        Product.fromJson({
          ..._firstProduct.toJson(),
          'likes': likes ?? (repo.otherLikes + (repo.liked ? 1 : 0)),
        });

    Future<_HomeRepositoryStub> setup(
      WidgetTester t,
      _ProductRepositoryStub repo, {
      List<Product> Function(String?)? feed,
    }) async {
      SharedPreferences.setMockInitialValues({});
      t.view.physicalSize = const Size(430, 932);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final homeRepo = _HomeRepositoryStub(
        feed ?? (_) => [currentFirst(repo), _selectedProduct],
      );
      await _pumpHomePage(
        t,
        homeRepository: homeRepo,
        likeRepository: repo,
      );
      return homeRepo;
    }

    Finder heart(Product p) => find.byKey(ValueKey('product-like-${p.id}'));
    void check(Product p, bool filled, int count) {
      expect(find.descendant(of: heart(p), matching: find.text('$count')), findsOneWidget);
      expect(
        find.descendant(of: heart(p), matching: filled ? find.byType(Image) : find.byIcon(Icons.favorite_outline)),
        findsOneWidget,
      );
    }

    testWidgets('same grid position shows correct heart after Profile and reordered Home feed', (t) async {
      final repo = _ProductRepositoryStub();
      bool reversed = false;
      await setup(
        t,
        repo,
        feed: (_) => reversed ? [_selectedProduct, currentFirst(repo)] : [currentFirst(repo), _selectedProduct],
      );
      final pos = t.getTopLeft(heart(_firstProduct));
      check(_firstProduct, false, 0);
      check(_selectedProduct, false, 3);
      await t.tap(heart(_firstProduct));
      await t.pumpAndSettle();
      check(_firstProduct, true, 1);
      check(_selectedProduct, false, 3);
      final home = t.element(heart(_firstProduct)).read<HomeViewModel>();
      await t.tap(find.text('Profile'));
      await t.pumpAndSettle();
      expect(find.byType(ProfilePage), findsOneWidget);
      reversed = true;
      await home.refreshProducts();
      await t.tap(find.text('Home'));
      await t.pumpAndSettle();
      expect(t.getTopLeft(heart(_selectedProduct)), pos);
      check(_firstProduct, true, 1);
      check(_selectedProduct, false, 3);
      await t.tap(heart(_firstProduct));
      await t.pumpAndSettle();
      check(_firstProduct, false, 0);
    });
    testWidgets('rejected like on Home keeps the count and shows retry feedback', (t) async {
      final repo = _ProductRepositoryStub()..reject = true;
      await setup(t, repo);
      await t.tap(heart(_firstProduct));
      await t.pumpAndSettle();
      check(_firstProduct, false, 0);
      expect(find.text('Couldn’t update your like. Please try again.'), findsOneWidget);
      expect(find.text('Test save failed'), findsNothing);
    });
    testWidgets('an older Liked Items read preserves the confirmed Home count', (t) async {
      final repo = _ProductRepositoryStub();
      await setup(t, repo);
      final vm = t.element(heart(_firstProduct)).read<ProductViewModel>();
      final liked = LikedItemsViewModel(productRepository: repo, productViewModel: vm);
      addTearDown(liked.dispose);
      repo.pendingRead = Completer();
      final read = liked.loadLikedProducts();
      await t.tap(heart(_firstProduct));
      await t.pumpAndSettle();
      check(_firstProduct, true, 1);
      repo.pendingRead!.complete(Result.success([]));
      await read;
      await t.pumpAndSettle();
      check(_firstProduct, true, 1);
    });
    testWidgets('an older Liked Items response cannot restore a removed heart', (t) async {
      final repo = _ProductRepositoryStub()..liked = true;
      await setup(t, repo);
      check(_firstProduct, true, 1);
      final vm = t.element(heart(_firstProduct)).read<ProductViewModel>();
      final liked = LikedItemsViewModel(productRepository: repo, productViewModel: vm);
      addTearDown(liked.dispose);
      repo.pendingRead = Completer();
      final read = liked.loadLikedProducts();
      await t.tap(heart(_firstProduct));
      await t.pumpAndSettle();
      check(_firstProduct, false, 0);
      repo.pendingRead!.complete(
        Result.success([
          Product.fromJson({..._firstProduct.toJson(), 'likes': 1}),
        ]),
      );
      await read;
      await t.pumpAndSettle();
      expect(repo.liked, false);
      check(_firstProduct, false, 0);
    });
    testWidgets('Home restore failure after returning from Profile preserves a saved heart', (t) async {
      final repo = _ProductRepositoryStub()
        ..liked = true
        ..otherLikes = 2;
      await setup(t, repo);
      check(_firstProduct, true, 3);
      await t.tap(find.text('Profile'));
      await t.pumpAndSettle();
      repo.pendingRead = Completer();
      await t.tap(find.text('Home'));
      await t.pumpAndSettle();
      repo.pendingRead!.complete(Result.failure('Test refresh failed'));
      await t.pumpAndSettle();
      expect(repo.liked, true);
      check(_firstProduct, true, 3);
      repo.reject = true;
      await t.tap(heart(_firstProduct));
      await t.pumpAndSettle();
      check(_firstProduct, true, 3);
      expect(find.text('Couldn’t update your like. Please try again.'), findsOneWidget);
      repo.reject = false;
      await t.tap(heart(_firstProduct));
      await t.pumpAndSettle();
      check(_firstProduct, false, 2);
    });
    testWidgets('an older Home feed response cannot overwrite a like or unlike confirmed while loading', (t) async {
      final repo = _ProductRepositoryStub()..otherLikes = 2;
      final homeRepo = await setup(t, repo);
      check(_firstProduct, false, 2);

      final home = t.element(heart(_firstProduct)).read<HomeViewModel>();
      final staleBeforeLike = Completer<Result<ProductPage>>();
      homeRepo.pendingFetch = staleBeforeLike;
      final refreshBeforeLike = home.refreshProducts();

      await t.tap(heart(_firstProduct));
      await t.pumpAndSettle();
      check(_firstProduct, true, 3);

      staleBeforeLike.complete(
        Result.success(
          ProductPage(
            products: [currentFirst(repo, likes: 2), _selectedProduct],
            limit: 20,
            nextCursor: null,
            hasMore: false,
          ),
        ),
      );
      await refreshBeforeLike;
      await t.pumpAndSettle();
      check(_firstProduct, true, 3);

      final staleBeforeUnlike = Completer<Result<ProductPage>>();
      homeRepo.pendingFetch = staleBeforeUnlike;
      final refreshBeforeUnlike = home.refreshProducts();

      await t.tap(heart(_firstProduct));
      await t.pumpAndSettle();
      check(_firstProduct, false, 2);

      staleBeforeUnlike.complete(
        Result.success(
          ProductPage(
            products: [currentFirst(repo, likes: 3), _selectedProduct],
            limit: 20,
            nextCursor: null,
            hasMore: false,
          ),
        ),
      );
      await refreshBeforeUnlike;
      await t.pumpAndSettle();
      check(_firstProduct, false, 2);

      await t.tap(heart(_firstProduct));
      await t.pumpAndSettle();
      check(_firstProduct, true, 3);

      repo.otherLikes = 4;
      await home.refreshProducts();
      await t.pumpAndSettle();
      check(_firstProduct, true, 5);
    });
  });

  testWidgets('signed-out visitors can browse and skip welcome on their next visit', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await _pumpHomePage(tester, authenticated: false, startAtGate: true);
    expect(find.text(AppStrings.browseAsGuest), findsOneWidget);
    await tester.tap(find.text(AppStrings.browseAsGuest));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await _pumpHomePage(tester, authenticated: false, startAtGate: true);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text(AppStrings.browseAsGuest), findsNothing);
  });

  testWidgets('guests can cancel protected tabs and return to their previous tab', (tester) async {
    final nav = await _pumpHomePage(tester, authenticated: false);
    for (final tab in ['Give', 'Inbox', 'Profile']) {
      await tester.tap(find.text(tab));
      await tester.pumpAndSettle();
      expect(find.text('Login'), findsOneWidget);
      nav.goBack();
      await tester.pumpAndSettle();
      expect(tester.widget<BottomNavigationBar>(find.byType(BottomNavigationBar)).currentIndex, CherryNavIndices.home);
    }
    await tester.tap(find.text('Discover'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(PageView), const Offset(-550, 0));
    await tester.pumpAndSettle();
    expect(find.text('Login'), findsOneWidget);
    nav.goBack();
    await tester.pumpAndSettle();
    expect(find.byType(DiscoverPage), findsOneWidget);
    expect(tester.widget<BottomNavigationBar>(find.byType(BottomNavigationBar)).currentIndex, CherryNavIndices.discover);
  });

  testWidgets('the Discover charity heart asks guests to sign in', (tester) async {
    await _pumpHomePage(tester, authenticated: false);
    await tester.tap(find.text('Discover'));
    await tester.pumpAndSettle();
    final like = find.byKey(const ValueKey('discover-charity-like-WaterAid'));
    await tester.ensureVisible(like);
    await tester.pumpAndSettle();
    await tester.tap(like);
    await tester.pumpAndSettle();
    expect(find.text('Login'), findsOneWidget);
  });

  testWidgets('timer sits above Home navigation and clears after confirming in My Orders', (tester) async {
    SharedPreferences.setMockInitialValues({
      'deliveryReminder.buyer': ['a'],
    });
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final order = OrderSummary.tryFromOrderJson({
      'id': 'a',
      'productName': 'Winter coat',
      'deliveryState': 'awaiting_confirmation',
      'shipment': {
        'id': 's-a',
        'status': 'delivered',
        'deliveredAt': DateTime.now().toUtc().subtract(const Duration(hours: 40)).toIso8601String(),
      },
    })!;
    await _pumpHomePage(tester, ordersRepository: _OrdersRepositoryStub([order]));
    final timer = find.byType(DeliveryTimerBubble);
    final bar = find.byType(BottomNavigationBar);
    expect(tester.getBottomRight(timer).dy, lessThan(tester.getTopLeft(bar).dy));
    expect(tester.getCenter(timer).dx, greaterThan(tester.getCenter(bar).dx));
    await _openOrders(tester);
    expect(timer, findsNothing);
    await tester.tap(find.text('Review & confirm'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yes, all good'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(timer, findsNothing);
  });

  testWidgets('retries a failed delivery reminder fetch when returning to Home', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final order = OrderSummary.tryFromOrderJson({
      'id': 'retry-1',
      'productName': 'Rain jacket',
      'deliveryState': 'awaiting_confirmation',
      'shipment': {
        'id': 's-retry',
        'status': 'delivered',
        'deliveredAt': DateTime.now().toUtc().subtract(const Duration(hours: 1)).toIso8601String(),
      },
    })!;
    await _pumpHomePage(tester, ordersRepository: _OrdersRepositoryStub([order], 1));
    expect(find.text('Your item has been delivered'), findsNothing);

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('Your item has been delivered'), findsOneWidget);
  });

  testWidgets('resuming while on Profile keeps delivery reminder pending until returning to Home', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final repo = _OrdersRepositoryStub([]);
    await _pumpHomePage(tester, ordersRepository: repo);

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    final deliveredOrder = OrderSummary.tryFromOrderJson({
      'id': 'resume-1',
      'productName': 'Wool jumper',
      'deliveryState': 'awaiting_confirmation',
      'shipment': {
        'id': 's-resume',
        'status': 'delivered',
        'deliveredAt': DateTime.now().toUtc().subtract(const Duration(hours: 1)).toIso8601String(),
      },
    })!;
    repo.orders.add(deliveredOrder);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('Your item has been delivered'), findsNothing);

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('Your item has been delivered'), findsOneWidget);
  });

  testWidgets('footer lists Home, Discover, Give, Inbox, Profile in that order', (tester) async {
    await _pumpHomePage(tester);

    final labels = ['Home', 'Discover', 'Give', 'Inbox', 'Profile'];
    final positions = [for (final label in labels) tester.getTopLeft(find.text(label)).dx];
    expect(positions, orderedEquals([...positions]..sort()));
    expect(CherryNavIndices.give, 2);
    expect(CherryNavIndices.inbox, 3);
    expect(find.byIcon(Icons.public_rounded), findsOneWidget);

    await tester.tap(find.text('Inbox'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<BottomNavigationBar>(find.byType(BottomNavigationBar)).currentIndex,
      CherryNavIndices.inbox,
    );
  });

  testWidgets('Discover footer tab shows the Discover page and returns to Home', (tester) async {
    await _pumpHomePage(tester);
    expect(find.byType(DiscoverPage), findsNothing);

    await tester.tap(find.text('Discover'));
    await tester.pumpAndSettle();

    expect(tester.widget<BottomNavigationBar>(find.byType(BottomNavigationBar)).currentIndex, 1);
    expect(find.byType(DiscoverPage), findsOneWidget);
    expect(find.byType(BackButton), findsNothing);
    expect(find.text('Popular'), findsOneWidget);
    expect(find.text('Categories'), findsOneWidget);

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(tester.widget<BottomNavigationBar>(find.byType(BottomNavigationBar)).currentIndex, 0);
  });

  if (FeatureFlags.listingCategories) {
    testWidgets('leaving Discover clears shared search but retains the book genre list', (tester) async {
      final books = Category(
        id: 'books',
        name: 'Books',
        imageUrl: '',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
      await _pumpHomePage(tester, categories: [books]);
      final home = tester.element(find.byType(HomeScreen)).read<HomeViewModel>();
      for (final label in ['Discover', 'Categories', 'Books', 'Fiction', 'Science fiction']) {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
      }
      expect(find.byType(SearchPage), findsOneWidget);
      expect(home.hasActiveSearch, isTrue);
      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      expect(home.hasActiveSearch, isFalse);
      await tester.tap(find.text('Discover'));
      await tester.pumpAndSettle();
      expect(find.text('View all Fiction'), findsOneWidget);
    });
  }

  testWidgets('Explore Charities banner on Home switches to the Discover tab', (tester) async {
    final navigator = await _pumpHomePage(tester);

    await tester.tap(find.byType(DiscoverButton));
    await tester.pumpAndSettle();

    expect(tester.widget<BottomNavigationBar>(find.byType(BottomNavigationBar)).currentIndex, 1);
    expect(find.byType(DiscoverPage), findsOneWidget);
    expect(navigator.navigatorKey.currentState!.canPop(), isFalse);
  });

  testWidgets('tapping Discover from Liked Items pops back to HomePage with Discover selected', (tester) async {
    final navigator = await _pumpHomePage(tester);

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Liked'));
    await tester.pumpAndSettle();
    expect(navigator.navigatorKey.currentState!.canPop(), isTrue);

    await tester.tap(find.text('Discover'));
    await tester.pumpAndSettle();

    expect(navigator.navigatorKey.currentState!.canPop(), isFalse);
    expect(tester.widget<BottomNavigationBar>(find.byType(BottomNavigationBar)).currentIndex, 1);
    expect(find.byType(DiscoverPage), findsOneWidget);
    expect(find.byType(BackButton), findsNothing);
  });

  testWidgets('tapping Discover from Liked Items on standalone ProfilePage navigates to Discover route', (
    tester,
  ) async {
    final navigator = await _pumpHomePage(tester);
    navigator.navigateTo(AppRoutes.myListings);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Liked'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discover'));
    await tester.pumpAndSettle();

    expect(find.byType(DiscoverPage), findsOneWidget);
    expect(find.byType(BackButton), findsOneWidget);
  });

  testWidgets('swiping between Home and Discover keeps the footer in step', (tester) async {
    await _pumpHomePage(tester);

    await tester.drag(find.byType(PageView), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(tester.widget<BottomNavigationBar>(find.byType(BottomNavigationBar)).currentIndex, 1);

    await tester.drag(find.byType(PageView), const Offset(500, 0));
    await tester.pumpAndSettle();
    expect(tester.widget<BottomNavigationBar>(find.byType(BottomNavigationBar)).currentIndex, 0);
  });

  testWidgets('successful Give result selects existing Profile and shows the new listing', (tester) async {
    final repository = _ProfileListingsRepositoryStub();
    final observer = _NavigationObserver();
    final navigator = await _pumpHomePage(tester, listingsRepository: repository, observer: observer);
    final originalHome = tester.state(find.byType(HomePage));

    await tester.tap(find.text('Give'));
    await tester.pumpAndSettle();
    expect(find.byType(DonationPage), findsOneWidget);

    repository.listings = [
      const SellerListing(id: 'new-listing', name: 'New listing', imageUrls: [], price: 12.5),
    ];
    // The submission flow returns true only after posting successfully.
    navigator.goBack(true);
    await tester.pumpAndSettle();

    expect(tester.widget<BottomNavigationBar>(find.byType(BottomNavigationBar)).currentIndex, CherryNavIndices.profile);
    expect(find.byKey(const ValueKey('new-listing')), findsOneWidget);
    expect(tester.state(find.byType(HomePage)), same(originalHome));
    expect(find.byType(DonationPage), findsNothing);
    expect(observer.pushedRoutes, hasLength(2));
    expect(observer.poppedRoutes, hasLength(1));
    expect(navigator.navigatorKey.currentState!.canPop(), isFalse);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(DonationPage), findsNothing);
  });

  testWidgets('successful Give result refreshes listings when Profile is already selected', (tester) async {
    final repository = _ProfileListingsRepositoryStub()
      ..listings = [
        const SellerListing(id: 'old-listing', name: 'Old listing', imageUrls: [], price: 8),
      ];
    final navigator = await _pumpHomePage(tester, listingsRepository: repository);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    final previousFetchCount = repository.fetchCount;
    final originalProfile = tester.state(find.byType(ProfilePage));

    await tester.tap(find.text('Give'));
    await tester.pumpAndSettle();
    repository.listings = [
      const SellerListing(id: 'new-listing', name: 'New listing', imageUrls: [], price: 12.5),
      ...repository.listings,
    ];
    navigator.goBack(true);
    await tester.pumpAndSettle();

    expect(repository.fetchCount, previousFetchCount + 1);
    expect(tester.state(find.byType(ProfilePage)), same(originalProfile));
    expect(find.byKey(const ValueKey('new-listing')), findsOneWidget);
    expect(find.byKey(const ValueKey('old-listing')), findsOneWidget);
    expect(navigator.navigatorKey.currentState!.canPop(), isFalse);
  });

  for (final result in [null, false]) {
    testWidgets('unsuccessful Give result $result keeps Home selected', (tester) async {
      final repository = _ProfileListingsRepositoryStub();
      final navigator = await _pumpHomePage(tester, listingsRepository: repository);
      final previousFetchCount = repository.fetchCount;

      await tester.tap(find.text('Give'));
      await tester.pumpAndSettle();
      navigator.goBack(result);
      await tester.pumpAndSettle();

      expect(tester.widget<BottomNavigationBar>(find.byType(BottomNavigationBar)).currentIndex, 0);
      expect(repository.fetchCount, previousFetchCount);
      expect(find.byType(DonationPage), findsNothing);
      expect(navigator.navigatorKey.currentState!.canPop(), isFalse);
    });
  }

  testWidgets('Profile empty-state listing action refreshes after a successful named upload', (tester) async {
    final repository = _ProfileListingsRepositoryStub();
    final navigator = await _pumpHomePage(tester, listingsRepository: repository);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    final originalProfile = tester.state(find.byType(ProfilePage));
    final previousFetchCount = repository.fetchCount;

    await tester.ensureVisible(find.text('List an item'));
    await tester.tap(find.text('List an item'));
    await tester.pumpAndSettle();
    expect(find.byType(DonationPage), findsOneWidget);

    repository.listings = [
      const SellerListing(id: 'new-listing', name: 'New listing', imageUrls: [], price: 12.5),
    ];
    navigator.goBack(true);
    await tester.pumpAndSettle();

    expect(repository.fetchCount, previousFetchCount + 1);
    expect(tester.state(find.byType(ProfilePage)), same(originalProfile));
    expect(find.byKey(const ValueKey('new-listing')), findsOneWidget);
    expect(find.text('You have not listed anything yet.'), findsNothing);
    expect(navigator.navigatorKey.currentState!.canPop(), isFalse);
  });

  testWidgets('My Orders retains one bottom bar with Profile selected', (
    tester,
  ) async {
    await _pumpHomePage(tester);
    await _openOrders(tester);

    expect(find.text('My Orders'), findsOneWidget);
    expect(find.byType(BottomNavigationBar), findsOneWidget);
    expect(
      tester.widget<BottomNavigationBar>(find.byType(BottomNavigationBar)).currentIndex,
      CherryNavIndices.profile,
    );
  });

  testWidgets('visual and system back return My Orders to Profile', (
    tester,
  ) async {
    await _pumpHomePage(tester);
    await _openOrders(tester);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    expect(find.text('My Orders'), findsNothing);
    expect(find.text('Profile'), findsWidgets);

    await tester.tap(find.text('Orders'));
    await tester.pumpAndSettle();
    expect(find.text('My Orders'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('My Orders'), findsNothing);
    expect(find.text('Profile'), findsWidgets);
  });

  testWidgets('leaving or re-tapping Profile resets My Orders', (tester) async {
    await _pumpHomePage(tester);
    await _openOrders(tester);

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('My Orders'), findsNothing);

    await tester.tap(find.text('Orders'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();

    expect(find.text('My Orders'), findsNothing);
    expect(find.text('Orders'), findsOneWidget);
  });

  testWidgets('Profile remains mounted while My Orders is visible', (
    tester,
  ) async {
    await _pumpHomePage(tester);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();

    final profileFinder = find.byType(ProfilePage, skipOffstage: false);
    final originalState = tester.state(profileFinder);

    await tester.tap(find.text('Orders'));
    await tester.pumpAndSettle();

    expect(find.text('My Orders'), findsOneWidget);
    expect(tester.state(profileFinder), same(originalState));
  });

  testWidgets('swiping away from Profile resets My Orders', (tester) async {
    await _pumpHomePage(tester);
    await _openOrders(tester);

    await tester.drag(find.byType(PageView), const Offset(500, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();

    expect(find.text('My Orders'), findsNothing);
    expect(find.text('Orders'), findsOneWidget);
  });

  testWidgets('tapping Home in the footer scrolls back to top and resets active Home category to All', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final women = Category(
      id: 'women',
      name: 'Women',
      imageUrl: '',
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );
    final products = List.generate(
      12,
      (index) => Product(
        id: 'item-$index',
        name: 'Item $index',
        description: '',
        quality: 'GOOD',
        productImages: const [AppImages.product1],
        donation: 6,
        price: 7,
        securityFee: 1,
        likes: 0,
        number: index,
        size: 'M',
        postageSizeId: 'small',
      ),
    );

    await _pumpHomePage(
      tester,
      categories: [women],
      productsForCategory: (_) => products,
    );

    final homeContext = tester.element(find.byType(HomeScreen));
    final homeViewModel = homeContext.read<HomeViewModel>();

    // Filter by Women and scroll far down so the floating header hides.
    await tester.tap(find.text('Women'));
    await tester.pumpAndSettle();
    expect(homeViewModel.homeCategory?.id, 'women');

    final homeScrollFinder = find.descendant(
      of: find.byType(HomeScreen),
      matching: find.byType(CustomScrollView),
    );
    await tester.drag(homeScrollFinder, const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.byType(Search), findsNothing);
    final scrollableState = tester.state<ScrollableState>(
      find.descendant(of: homeScrollFinder, matching: find.byType(Scrollable)).first,
    );
    expect(scrollableState.position.pixels, greaterThan(0));

    // Tapping Home in the footer resets both scroll position and category filter.
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();

    expect(homeViewModel.homeCategory, isNull);
    expect(scrollableState.position.pixels, 0);
    expect(find.byType(Search), findsOneWidget);
    expect(find.byType(DiscoverButton), findsOneWidget);

    // Also verify tapping Home from Discover resets an active Home category.
    await tester.tap(find.text('Women'));
    await tester.pumpAndSettle();
    expect(homeViewModel.homeCategory?.id, 'women');

    await tester.tap(find.text('Discover'));
    await tester.pumpAndSettle();
    expect(find.byType(DiscoverPage), findsOneWidget);

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(homeViewModel.homeCategory, isNull);
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets(
    'PublicUserProfile footer navigates back to HomePage tabs and opens Give flow',
    (tester) async {
      final navigator = await _pumpHomePage(tester);
      expect(find.byType(HomeScreen), findsOneWidget);

      // Push an intermediate route + PublicUserProfile, then tap Discover in footer.
      navigator.navigatorKey.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Product Detail Route')),
        ),
      );
      await tester.pumpAndSettle();
      unawaited(navigator.openPublicUserProfile('seller-1'));
      await tester.pumpAndSettle();
      expect(find.byType(PublicUserProfile), findsOneWidget);
      expect(find.text('Shelly'), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.byType(CherryBottomNavBar),
          matching: find.text('Discover'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(PublicUserProfile), findsNothing);
      expect(find.text('Product Detail Route'), findsNothing);
      expect(find.byType(DiscoverPage), findsOneWidget);

      // Open PublicUserProfile again, then tap Profile in footer -> user's own ProfilePage.
      unawaited(navigator.openPublicUserProfile('seller-1'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(CherryBottomNavBar),
          matching: find.text('Profile'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(PublicUserProfile), findsNothing);
      expect(find.byType(ProfilePage), findsOneWidget);

      // Open PublicUserProfile again, tap Give -> opens DonationPage; closing keeps PublicUserProfile, then tap Home -> HomeScreen.
      unawaited(navigator.openPublicUserProfile('seller-1'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(CherryBottomNavBar),
          matching: find.text('Give'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(DonationPage), findsOneWidget);

      navigator.goBack(false);
      await tester.pumpAndSettle();
      expect(find.byType(PublicUserProfile), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.byType(CherryBottomNavBar),
          matching: find.text('Home'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(PublicUserProfile), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
    },
  );
}

const _firstProduct = Product(
  id: 'home-first-product',
  userId: 'seller-1',
  name: 'Green shirt',
  description: 'A green shirt from the first seller',
  quality: 'Good',
  productImages: [AppImages.product1],
  donation: 10,
  price: 11,
  securityFee: 1,
  likes: 0,
  number: 1,
  size: 'M',
  postageSizeId: 'small',
);

const _selectedProduct = Product(
  id: 'home-selected-product',
  userId: 'seller-2',
  name: 'Blue jumper',
  description: 'A blue jumper from the selected seller',
  quality: 'Very good',
  productImages: [AppImages.product2],
  donation: 20,
  price: 22,
  securityFee: 2,
  likes: 3,
  number: 1,
  size: 'L',
  postageSizeId: 'small',
);
