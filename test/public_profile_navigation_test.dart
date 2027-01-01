import 'dart:async';

import 'package:cherry_mvp/core/config/app_images.dart';
import 'package:cherry_mvp/core/config/app_strings.dart';
import 'package:cherry_mvp/core/models/product.dart';
import 'package:cherry_mvp/core/models/user_section.dart';
import 'package:cherry_mvp/core/router/nav_provider.dart';
import 'package:cherry_mvp/core/router/nav_routes.dart';
import 'package:cherry_mvp/core/services/network/api_endpoints.dart';
import 'package:cherry_mvp/core/services/network/api_service.dart';
import 'package:cherry_mvp/core/utils/result.dart';
import 'package:cherry_mvp/features/checkout/checkout_repository.dart';
import 'package:cherry_mvp/features/checkout/checkout_view_model.dart';
import 'package:cherry_mvp/features/donation/donation_repository.dart';
import 'package:cherry_mvp/features/charity_page/charity_model.dart';
import 'package:cherry_mvp/features/products/product_repository.dart';
import 'package:cherry_mvp/features/products/product_viewmodel.dart';
import 'package:cherry_mvp/features/products/widgets/product_charity_card.dart';
import 'package:cherry_mvp/features/products/widgets/seller_information.dart';
import 'package:cherry_mvp/features/profile/widgets/seller_listing_card.dart';
import 'package:cherry_mvp/features/profile/public_user_profile.dart';
import 'package:cherry_mvp/features/profile/public_user_profile_repository.dart';
import 'package:cherry_mvp/features/shared_widgets/bottom_cta.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/unexpected_api_service.dart';
import 'support/test_firebase_auth.dart';

class _RecordingNavigationProvider extends NavigationProvider {
  final calls = <({String route, Object? arguments})>[];

  @override
  Future<dynamic> navigateTo(String routeName, {Object? arguments}) async {
    calls.add((route: routeName, arguments: arguments));
  }
}

class _CheckoutRepositoryStub implements ICheckoutRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _DonationRepositoryStub implements IDonationRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _PublicProfileRepository implements IPublicUserProfileRepository {
  _PublicProfileRepository({this.products = const []});

  final List<Product> products;
  final calls = <({String userId, int limit, String? cursor})>[];
  bool fail = false;

  @override
  Future<Result<PublicUser>> fetchUser(String userId) async {
    calls.add((userId: userId, limit: 0, cursor: null));
    if (fail) return Result.failure('Unavailable');
    return Result.success(PublicUser(id: userId, username: 'Seller $userId'));
  }

  @override
  Future<Result<PublicUserProfilePage>> fetchProfile(
    String userId, {
    int limit = 20,
    String? cursor,
  }) async {
    calls.add((userId: userId, limit: limit, cursor: cursor));
    if (fail) return Result.failure('Unavailable');
    return Result.success(
      PublicUserProfilePage(
        user: PublicUser(id: userId, username: 'Seller $userId'),
        products: products,
        nextCursor: null,
        hasMore: false,
      ),
    );
  }
}

Product _product({
  String id = 'first-listing',
  int likes = 0,
  String name = 'First jumper',
  String? userId = 'seller-1',
  String? charityId,
  Charity? charity,
}) => Product(
  id: id,
  userId: userId,
  name: name,
  description: '$name description',
  quality: 'Good',
  productImages: const [AppImages.product1],
  donation: 20,
  price: 20,
  securityFee: 2,
  likes: likes,
  number: 1,
  size: 'M',
  postageSizeId: 'small',
  charityId: charityId ?? charity?.id,
  charity: charity,
);

class _StubProductDetailsApiService extends UnexpectedApiService {
  _StubProductDetailsApiService(this._onGet);

  final Future<Result<dynamic>> Function(String endpoint) _onGet;
  final requestedEndpoints = <String>[];

  @override
  Future<Result<T>> get<T>(
    String endpoint, {
    Map<String, dynamic>? queryParameters,
  }) async {
    requestedEndpoints.add(endpoint);
    final result = await _onGet(endpoint);
    if (!result.isSuccess) {
      return Result.failure(
        result.error,
        statusCode: result.statusCode,
        errorCode: result.errorCode,
      );
    }
    return Result.success(result.value as T, statusCode: result.statusCode);
  }
}

Future<({NavigationProvider navigator, ProductViewModel products, CheckoutViewModel checkout})> _pumpApp(
  WidgetTester tester, {
  required _PublicProfileRepository repository,
  ApiService apiService = const UnexpectedApiService(),
  TestFirebaseAuth? session,
  Widget home = const Scaffold(body: Text('Home')),
}) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final navigator = NavigationProvider();
  final auth = session ?? TestFirebaseAuth();
  final products = ProductViewModel(
    currentUserIdProvider: () => auth.currentUser?.uid,
    productRepository: ProductRepository(apiService, firebaseAuth: auth, guestBrowsingEnabled: true),
    navigator: navigator,
  );
  final checkout = CheckoutViewModel(
    donationRepository: _DonationRepositoryStub(),
    checkoutRepository: _CheckoutRepositoryStub(),
    navigator: navigator,
  );
  addTearDown(products.dispose);
  addTearDown(checkout.dispose);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<NavigationProvider>.value(value: navigator),
        Provider<IPublicUserProfileRepository>.value(value: repository),
        Provider<FirebaseAuth>.value(value: auth),
        ChangeNotifierProvider<ProductViewModel>.value(value: products),
        ChangeNotifierProvider<CheckoutViewModel>.value(value: checkout),
      ],
      child: MaterialApp(
        navigatorKey: navigator.navigatorKey,
        onGenerateRoute: (settings) => settings.name == AppRoutes.checkout
            ? MaterialPageRoute(builder: (_) => const Scaffold(body: Text('Checkout destination')))
            : AppRoutes.generateRoute(settings),
        home: home,
      ),
    ),
  );
  return (navigator: navigator, products: products, checkout: checkout);
}

void main() {
  testWidgets('opening a complete cached card checks availability even with charity details', (tester) async {
    final card = _product(
      charity: Charity(
        id: 'mind',
        name: 'Mind',
        imageUrl: AppImages.mind,
        createdAt: DateTime(2025),
        updatedAt: DateTime(2025),
      ),
    );
    final response = Completer<Result<dynamic>>();
    final api = _StubProductDetailsApiService((_) => response.future);
    final app = await _pumpApp(tester, repository: _PublicProfileRepository(), apiService: api);
    app.products.goToProductPage(card);
    await tester.pumpAndSettle();
    expect(api.requestedEndpoints, [ApiEndpoints.productWithDetailsById(card.id)]);
    expect(tester.widget<BottomCta>(find.byType(BottomCta)).enabled, isFalse);

    response.complete(Result.failure('Unavailable', statusCode: 404));
    await tester.pumpAndSettle();
    expect(find.text('This listing is no longer available.'), findsOneWidget);
    expect(find.text(AppStrings.productPageBuyNow), findsNothing);
    expect(app.checkout.basketItems, isEmpty);
  });

  testWidgets('a listing hidden after opening cannot replace the basket or enter checkout', (tester) async {
    final card = _product();
    final existing = _product(id: 'other');
    final api = _StubProductDetailsApiService((endpoint) async {
      if (endpoint == ApiEndpoints.productWithDetailsById(card.id)) {
        return Result.success({
          'success': true,
          'data': {...card.toJson(), 'status': 'active'},
        });
      }
      return Result.failure('Unavailable', statusCode: 404);
    });
    final app = await _pumpApp(tester, repository: _PublicProfileRepository(), apiService: api);
    app.checkout.addItem(existing);
    app.navigator.navigateTo(AppRoutes.product, arguments: {'productId': card.id});
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.productPageBuyNow));
    await tester.pumpAndSettle();
    expect(api.requestedEndpoints, [
      ApiEndpoints.productWithDetailsById(card.id),
      ApiEndpoints.publicProductWithDetailsById(card.id),
    ]);
    expect(find.text('This listing is no longer available.'), findsOneWidget);
    expect(find.text('Checkout destination'), findsNothing);
    expect(app.checkout.basketItems, [existing]);
  });

  testWidgets('a failed check preserves the basket and a single retry uses the fresh listing', (tester) async {
    final card = _product();
    final existing = _product(id: 'other');
    final pending = Completer<Result<dynamic>>();
    final initial = {
      'success': true,
      'data': {...card.toJson(), 'status': 'active'},
    };
    var checks = 0;
    final api = _StubProductDetailsApiService((endpoint) async {
      if (endpoint == ApiEndpoints.productWithDetailsById(card.id)) return Result.success(initial);
      checks++;
      if (checks == 1) return Result.failure('PRIVATE', statusCode: 503);
      return pending.future;
    });
    final app = await _pumpApp(tester, repository: _PublicProfileRepository(), apiService: api);
    app.checkout.addItem(existing);
    app.products.goToProductPage(card);
    await tester.pumpAndSettle();
    final buy = find.text(AppStrings.productPageBuyNow);
    await tester.tap(buy);
    await tester.pumpAndSettle();
    expect(find.textContaining('We couldn’t check this listing'), findsOneWidget);
    expect(find.textContaining('PRIVATE'), findsNothing);
    expect(app.checkout.basketItems, [existing]);

    await tester.tap(buy);
    await tester.tap(buy);
    await tester.pump();
    expect(checks, 2);
    expect(tester.widget<BottomCta>(find.byType(BottomCta)).loading, isTrue);
    expect(app.checkout.basketItems, [existing]);
    pending.complete(
      Result.success({
        'success': true,
        'data': {...card.toJson(), 'status': 'active', 'price': 15},
      }),
    );
    await tester.pumpAndSettle();
    expect(app.checkout.basketItems.single.price, 15);
    expect(find.text('Checkout destination'), findsOneWidget);
  });

  for (final leavePage in [true, false]) {
    testWidgets('a late checkout check is ignored after ${leavePage ? "leaving" : "switching accounts"}', (
      tester,
    ) async {
      final auth = TestFirebaseAuth();
      final card = _product();
      final active = {
        'success': true,
        'data': {...card.toJson(), 'status': 'active'},
      };
      final pending = Completer<Result<dynamic>>();
      final api = _StubProductDetailsApiService((endpoint) async {
        if (endpoint == ApiEndpoints.publicProductWithDetailsById(card.id)) return pending.future;
        return Result.success(active);
      });
      final app = await _pumpApp(tester, repository: _PublicProfileRepository(), apiService: api, session: auth);
      app.products.goToProductPage(card);
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppStrings.productPageBuyNow));
      await tester.pump();
      expect(api.requestedEndpoints.last, ApiEndpoints.publicProductWithDetailsById(card.id));
      if (leavePage) {
        app.navigator.goBack();
      } else {
        auth.currentUser = TestUser('other-buyer');
      }
      pending.complete(Result.success(active));
      await tester.pumpAndSettle();
      expect(app.checkout.basketItems, isEmpty);
      expect(find.text('Checkout destination'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('guest details cannot be bought until the new account reloads them', (tester) async {
    final auth = TestFirebaseAuth(null);
    final product = _product();
    final reload = Completer<Result<dynamic>>();
    final api = _StubProductDetailsApiService((endpoint) async {
      if (endpoint == ApiEndpoints.publicProductWithDetailsById(product.id)) {
        return Result.success({'success': true, 'data': product.toJson()});
      }
      return reload.future;
    });
    final app = await _pumpApp(tester, repository: _PublicProfileRepository(), session: auth, apiService: api);
    app.navigator.navigateTo(AppRoutes.product, arguments: {'productId': product.id});
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.productPageBuyNow), findsOneWidget);
    auth.currentUser = TestUser('buyer-1');
    app.products.clearUserState();
    await tester.pump();
    expect(api.requestedEndpoints.last, ApiEndpoints.productWithDetailsById(product.id));
    expect(find.text(AppStrings.productPageBuyNow), findsNothing);
    reload.complete(Result.failure('Unable to check blocked sellers'));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.productPageLoadFailed), findsOneWidget);
    expect(find.text(AppStrings.productPageBuyNow), findsNothing);
  });


  test('shared profile navigation trims the user ID', () async {
    final navigator = _RecordingNavigationProvider();
    await navigator.openPublicUserProfile('  seller-1  ');
    expect(navigator.calls, [
      (route: AppRoutes.publicUserProfile, arguments: 'seller-1'),
    ]);
  });

  test('shared profile navigation ignores missing and malformed IDs', () async {
    final navigator = _RecordingNavigationProvider();
    for (final userId in [
      null,
      '',
      '  ',
      'seller/other',
      '.',
      '..',
      'deleted_user',
      r'seller\other',
      'bad\nidentity',
    ]) {
      await navigator.openPublicUserProfile(userId);
    }
    expect(navigator.calls, isEmpty);
  });

  test('listing navigation passes its own product as a route argument', () {
    final navigator = _RecordingNavigationProvider();
    final products = ProductViewModel(
      productRepository: ProductRepository(const UnexpectedApiService()),
      navigator: navigator,
    );
    addTearDown(products.dispose);
    final product = _product();
    products.goToProductPage(product);
    expect(navigator.calls.single.route, AppRoutes.product);
    expect(navigator.calls.single.arguments, same(product));
  });

  for (final useAvatar in [false, true]) {
    testWidgets(
      'seller ${useAvatar ? 'avatar' : 'name'} opens that seller’s profile',
      (tester) async {
        final repository = _PublicProfileRepository();
        final app = await _pumpApp(tester, repository: repository);
        app.products.goToProductPage(_product());
        await tester.pumpAndSettle();

        final target = useAvatar
            ? find.descendant(
                of: find.byType(SellerInformation),
                matching: find.byType(CircleAvatar),
              )
            : find.text('Seller seller-1');
        await tester.tap(target);
        await tester.pumpAndSettle();

        expect(
          tester.widget<PublicUserProfile>(find.byType(PublicUserProfile)).userId,
          'seller-1',
        );
        expect(repository.calls.last.userId, 'seller-1');
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('invalid product seller IDs disable the identity link', (tester) async {
    for (final userId in [null, '', '  ', 'seller/other']) {
      final repository = _PublicProfileRepository();
      final app = await _pumpApp(tester, repository: repository);
      app.products.goToProductPage(_product(userId: userId));
      await tester.pumpAndSettle();

      expect(
        tester.widget<SellerInformation>(find.byType(SellerInformation)).onViewProfile,
        isNull,
      );
      await tester.tap(find.text('User'));
      await tester.pumpAndSettle();
      expect(find.byType(PublicUserProfile), findsNothing);
      expect(repository.calls, isEmpty);
    }
  });

  testWidgets('malformed public-profile routes do not fetch a user', (tester) async {
    final repository = _PublicProfileRepository();
    final app = await _pumpApp(tester, repository: repository);
    for (final argument in [
      null,
      '',
      'seller/other',
      42,
      {'userId': 'seller-1'},
    ]) {
      app.navigator.navigateTo(AppRoutes.publicUserProfile, arguments: argument);
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.publicProfileUnavailable), findsOneWidget);
      expect(find.byType(PublicUserProfile), findsNothing);
      app.navigator.goBack();
      await tester.pumpAndSettle();
    }
    expect(repository.calls, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('failed public seller lookup keeps a usable generic profile link', (tester) async {
    final repository = _PublicProfileRepository()..fail = true;
    final app = await _pumpApp(tester, repository: repository);
    app.products.goToProductPage(_product());
    await tester.pumpAndSettle();

    expect(find.text('User'), findsOneWidget);
    await tester.tap(find.text('User'));
    await tester.pumpAndSettle();
    expect(find.byType(PublicUserProfile), findsOneWidget);
    expect(repository.calls.last.userId, 'seller-1');
  });

  testWidgets('nested listing navigation preserves the original detail and seller', (tester) async {
    final firstProduct = _product();
    final secondProduct = _product(id: 'second-listing', name: 'Second coat', likes: 4);
    final repository = _PublicProfileRepository(products: [secondProduct]);
    final api = _StubProductDetailsApiService((endpoint) async {
      final product = endpoint.contains(secondProduct.id) ? secondProduct : firstProduct;
      return Result.success({
        'success': true,
        'data': {...product.toJson(), 'status': 'active'},
      });
    });
    final app = await _pumpApp(tester, repository: repository, apiService: api);
    final homeProduct = _product(id: secondProduct.id, likes: 3);
    app.products.beginProductCountRefresh()([homeProduct]);
    app.products.goToProductPage(firstProduct);
    await tester.pumpAndSettle();
    expect(find.text('First jumper'), findsOneWidget);

    await tester.tap(find.text('Seller seller-1'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(SellerListingCard));
    await tester.pumpAndSettle();
    expect(find.text('Second coat'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(app.products.getLikesCount(homeProduct), 4);

    app.navigator.goBack();
    await tester.pumpAndSettle();
    expect(find.byType(PublicUserProfile), findsOneWidget);
    app.navigator.goBack();
    await tester.pumpAndSettle();

    expect(find.text('First jumper'), findsOneWidget);
    expect(find.text('Second coat'), findsNothing);
    expect(find.text('Seller seller-1'), findsOneWidget);
    expect(app.products.product, same(secondProduct));
    expect(
      repository.calls.where((call) => call.limit == 0),
      hasLength(2),
      reason: 'Each detail route should fetch its identity only once.',
    );

    // The sticky buy button must purchase this route's listing after returning,
    // even though the shared viewmodel still points at the second listing.
    expect(find.byType(BottomCta), findsOneWidget);
    final buyButton = find.widgetWithText(FilledButton, AppStrings.productPageBuyNow);
    expect(buyButton, findsOneWidget);
    await tester.tap(buyButton);
    await tester.pumpAndSettle();
    expect(api.requestedEndpoints.last, ApiEndpoints.publicProductWithDetailsById(firstProduct.id));
    expect(app.checkout.basketItems.single.id, firstProduct.id);
    expect(find.text('Checkout destination'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('seller identity has a labelled 48px target separate from charity', (tester) async {
    final semantics = tester.ensureSemantics();
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              SellerInformation(
                user: UserInformation(
                  username: 'Alex',
                  location: '',
                  reviewsCount: 0,
                  followersCount: 0,
                  followingCount: 0,
                  rating: 0,
                  awards: 0,
                  hasBuyerDiscounts: false,
                ),
                onViewProfile: () => taps += 1,
              ),
              ProductCharityCard(
                charity: Charity(
                  id: 'charity-1',
                  name: 'Samaritans',
                  imageUrl: AppImages.mind,
                  description: 'Charity description',
                  createdAt: DateTime(2025),
                  updatedAt: DateTime(2025),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final target = find.byKey(const ValueKey('seller-public-profile'));
    expect(tester.getSize(target).height, greaterThanOrEqualTo(48));
    expect(tester.getSize(target).width, greaterThanOrEqualTo(48));
    expect(find.bySemanticsLabel('View Alex’s public profile'), findsOneWidget);
    semantics.dispose();
    await tester.tap(find.byKey(const ValueKey('product-charity-details')));
    await tester.pumpAndSettle();
    expect(taps, 0);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Alex'));
    expect(taps, 1);
  });

  testWidgets(
    'selecting a listing from PublicUserProfile hydrates missing charity details without blocking initial render',
    (tester) async {
      final homeCharity = Charity(
        id: 'mind',
        name: 'Mind',
        imageUrl: AppImages.mind,
        description: 'Mental health support.',
        createdAt: DateTime(2025),
        updatedAt: DateTime(2025),
      );
      final firstProduct = _product(charity: homeCharity);
      // Public profile summary includes charityId without joined charity object.
      final profileSummaryProduct = _product(
        id: 'second-listing',
        name: 'White Zara skirt',
        charityId: 'samaritans',
      );
      final detailsCompleter = Completer<Result<dynamic>>();
      final apiService = _StubProductDetailsApiService((endpoint) {
        if (endpoint == ApiEndpoints.productWithDetailsById(firstProduct.id)) {
          return Future.value(
            Result.success({
              'success': true,
              'data': {...firstProduct.toJson(), 'charity': homeCharity.toJson()},
            }),
          );
        }
        expect(endpoint, ApiEndpoints.productWithDetailsById('second-listing'));
        return detailsCompleter.future;
      });
      final repository = _PublicProfileRepository(products: [profileSummaryProduct]);
      final app = await _pumpApp(
        tester,
        repository: repository,
        apiService: apiService,
      );

      app.products.cacheLikedProducts([profileSummaryProduct]);
      app.products.goToProductPage(firstProduct);
      await tester.pumpAndSettle();
      expect(find.text('First jumper'), findsOneWidget);
      expect(find.text('Mind'), findsOneWidget);

      await tester.tap(find.text('Seller seller-1'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(SellerListingCard));
      await tester.pumpAndSettle();

      // Summary details render immediately while /with-details is still in flight.
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('White Zara skirt'), findsOneWidget);
      expect(find.text('White Zara skirt description'), findsOneWidget);
      expect(find.byType(ProductCharityCard), findsNothing);
      expect(apiService.requestedEndpoints, [
        ApiEndpoints.productWithDetailsById(firstProduct.id),
        ApiEndpoints.productWithDetailsById('second-listing'),
      ]);

      detailsCompleter.complete(
        Result.success({
          'success': true,
          'data': {
            'id': 'second-listing',
            'userId': 'seller-1',
            'name': 'White Zara skirt',
            'description': 'White Zara skirt description',
            'quality': 'Good',
            'product_images': [AppImages.product1],
            'donation': 10,
            'price': 10,
            'securityFee': 1,
            'likes': 1,
            'number': 1,
            'size': 'M',
            'postageSize': 'small',
            'charityId': 'samaritans',
            'status': 'active',
            'charity': {
              'id': 'samaritans',
              'name': 'Samaritans',
              'imageUrl': AppImages.mind,
              'description': 'Listening and supporting people around the clock.',
              'createdAt': '2025-01-01T00:00:00.000Z',
              'updatedAt': '2025-01-01T00:00:00.000Z',
            },
          },
        }, statusCode: 200),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ProductCharityCard), findsOneWidget);
      expect(find.text(AppStrings.productPageDonatingTo), findsOneWidget);
      expect(find.text('Samaritans'), findsOneWidget);
      expect(find.text(AppStrings.productPageCharityLearnMore), findsOneWidget);
      expect(app.products.getLikesCount(profileSummaryProduct), 1);
      expect(app.products.isProductLiked(profileSummaryProduct.id), isTrue);
      expect(apiService.requestedEndpoints, hasLength(2));

      // Navigating back preserves the original product and its charity card.
      app.navigator.goBack();
      await tester.pumpAndSettle();
      app.navigator.goBack();
      await tester.pumpAndSettle();

      expect(find.text('First jumper'), findsOneWidget);
      expect(find.text('Mind'), findsOneWidget);
      expect(find.text('Samaritans'), findsNothing);
    },
  );

  testWidgets(
    'failed background charity hydration keeps rendering summary listing without retrying in a loop',
    (tester) async {
      final profileSummaryProduct = _product(
        id: 'second-listing',
        name: 'White Zara skirt',
        charityId: 'samaritans',
      );
      final apiService = _StubProductDetailsApiService(
        (_) async => Result.failure('Server error', statusCode: 500),
      );
      final repository = _PublicProfileRepository(products: [profileSummaryProduct]);
      final app = await _pumpApp(
        tester,
        repository: repository,
        apiService: apiService,
      );

      app.products.goToProductPage(profileSummaryProduct);
      await tester.pumpAndSettle();

      expect(find.text('White Zara skirt'), findsOneWidget);
      expect(find.text(AppStrings.productPageLoadFailed), findsNothing);
      expect(find.byType(ProductCharityCard), findsNothing);
      expect(apiService.requestedEndpoints, [
        ApiEndpoints.productWithDetailsById('second-listing'),
      ]);
    },
  );

  testWidgets(
    'background hydration marks summary listing unavailable on LISTING_NOT_FOUND',
    (tester) async {
      final profileSummaryProduct = _product(
        id: 'deleted-listing',
        name: 'Removed skirt',
        charityId: 'samaritans',
      );
      final apiService = _StubProductDetailsApiService(
        (_) async => Result.failure(
          'Not found',
          statusCode: 404,
          errorCode: 'LISTING_NOT_FOUND',
        ),
      );
      final repository = _PublicProfileRepository(products: [profileSummaryProduct]);
      final app = await _pumpApp(
        tester,
        repository: repository,
        apiService: apiService,
      );

      app.products.goToProductPage(profileSummaryProduct);
      await tester.pumpAndSettle();

      expect(find.text('This listing is no longer available.'), findsOneWidget);
      expect(find.text('Removed skirt'), findsNothing);
    },
  );
}
