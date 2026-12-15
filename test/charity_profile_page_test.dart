import 'dart:async';

import 'package:cherry_mvp/core/config/app_images.dart';
import 'package:cherry_mvp/core/config/app_strings.dart';
import 'package:cherry_mvp/core/config/app_theme.dart';
import 'package:cherry_mvp/core/models/product.dart';
import 'package:cherry_mvp/core/router/nav_provider.dart';
import 'package:cherry_mvp/core/router/nav_routes.dart';
import 'package:cherry_mvp/core/utils/result.dart';
import 'package:cherry_mvp/features/charity_page/charity_model.dart';
import 'package:cherry_mvp/features/charity_page/charity_page.dart';
import 'package:cherry_mvp/features/charity_page/charity_profile_args.dart';
import 'package:cherry_mvp/features/charity_page/charity_profile_page.dart';
import 'package:cherry_mvp/features/charity_page/charity_profile_repository.dart';
import 'package:cherry_mvp/features/charity_page/charity_repository.dart';
import 'package:cherry_mvp/features/charity_page/charity_viewmodel.dart';
import 'package:cherry_mvp/features/checkout/checkout_repository.dart';
import 'package:cherry_mvp/features/checkout/checkout_view_model.dart';
import 'package:cherry_mvp/features/checkout/widgets/basket_list_item.dart';
import 'package:cherry_mvp/features/discover/widgets/discover_charity_card.dart';
import 'package:cherry_mvp/features/donation/donation_repository.dart';
import 'package:cherry_mvp/features/orders/models/order_summary.dart';
import 'package:cherry_mvp/features/orders/widgets/order_card.dart';
import 'package:cherry_mvp/features/products/product_card.dart';
import 'package:cherry_mvp/features/products/product_page.dart';
import 'package:cherry_mvp/features/products/product_repository.dart';
import 'package:cherry_mvp/features/products/product_viewmodel.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_firebase_auth.dart';
import 'support/unexpected_api_service.dart';

final _dogsTrust = Charity(
  id: 'dogs-trust',
  name: 'Dogs Trust',
  imageUrl: AppImages.mind,
  description:
      'Dogs Trust, the UK\'s largest dog welfare charity, cares for every dog.',
  createdAt: DateTime(2025),
  updatedAt: DateTime(2025),
);

final _otherCharity = Charity(
  id: 'other-charity',
  name: 'Other Charity',
  imageUrl: AppImages.wwf,
  description: 'Another charity.',
  createdAt: DateTime(2025),
  updatedAt: DateTime(2025),
);

final _dogsProduct1 = Product(
  id: 'dogs-p1',
  userId: 'seller-1',
  name: 'Example product 1',
  description: 'Unique description for Dogs Trust item 1',
  quality: 'Great',
  productImages: const [AppImages.product1],
  donation: 3.0,
  price: 3.0,
  securityFee: 0.30,
  likes: 3,
  number: 1,
  size: 'M',
  postageSizeId: 'small',
  charityId: 'dogs-trust',
  charity: _dogsTrust,
);

final _dogsProduct2 = Product(
  id: 'dogs-p2',
  userId: 'seller-2',
  name: 'Example product 2',
  description: 'Unique description for Dogs Trust item 2',
  quality: 'Good',
  productImages: const [AppImages.product2],
  donation: 3.0,
  price: 3.0,
  securityFee: 0.30,
  likes: 3,
  number: 1,
  size: 'L',
  postageSizeId: 'small',
  charityId: 'dogs-trust',
  charity: _dogsTrust,
);

final _otherCharityProduct = Product(
  id: 'other-p1',
  userId: 'seller-3',
  name: 'Charity Y exclusive',
  description: 'Should never show on Dogs Trust profile',
  quality: 'Good',
  productImages: const [AppImages.product3],
  donation: 5.0,
  price: 5.0,
  securityFee: 0.50,
  likes: 1,
  number: 1,
  size: 'S',
  postageSizeId: 'small',
  charityId: 'other-charity',
  charity: _otherCharity,
);

class _FakeCharityProfileRepository implements ICharityProfileRepository {
  _FakeCharityProfileRepository({
    required this.charity,
    required this.returnedProducts,
  });

  final Charity charity;
  final List<Product> returnedProducts;

  @override
  Future<Result<Charity>> fetchCharity({
    String? charityId,
    String? charityName,
  }) async {
    return Result.success(charity);
  }

  @override
  Future<Result<CharityProfilePageData>> fetchProducts(
    Charity charity, {
    int limit = 20,
    String? cursor,
  }) async {
    return Result.success(
      CharityProfilePageData(
        charity: charity,
        products: returnedProducts,
        nextCursor: null,
        hasMore: false,
      ),
    );
  }
}

class _ProductRepositoryStub extends ProductRepository {
  _ProductRepositoryStub() : super(const UnexpectedApiService());

  @override
  Future<Result<ProductLikeUpdate>> unlikeProduct(String productId) async =>
      Result.success(const ProductLikeUpdate(liked: false, likes: 4));

  @override
  Future<Result<List<Product>>> fetchLikedProducts({LikedProductsPageListener? onConfirmedPage}) async =>
      Result.success(const []);

  @override
  Future<Result<CharityLikeUpdate>> likeCharity(Charity charity) async =>
      Result.success(
        CharityLikeUpdate(
          liked: true,
          likes: charity.likes + 1,
          charity: charity.copyWith(likes: charity.likes + 1),
        ),
      );

  @override
  Future<Result<CharityLikeUpdate>> unlikeCharity(String charityId) async =>
      Result.success(const CharityLikeUpdate(liked: false, likes: 0));

  @override
  Future<Result<Product>> fetchProduct(String productId) async {
    for (final item in [_dogsProduct1, _dogsProduct2, _otherCharityProduct]) {
      if (item.id == productId) return Result.success(item);
    }
    return Result.failure('Missing', statusCode: 404);
  }
}

class _CharityRepositoryStub implements ICharityRepository {
  final List<Charity> charities;
  _CharityRepositoryStub([List<Charity>? charities])
      : charities = charities ?? [_dogsTrust, _otherCharity];

  @override
  Future<Result<List<Charity>>> fetchCharities() async =>
      Result.success(charities);
}

class _CheckoutRepositoryStub implements ICheckoutRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _DonationRepositoryStub implements IDonationRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _wrapWithProviders({
  required NavigationProvider navigator,
  required ProductViewModel productViewModel,
  ICharityProfileRepository? charityProfileRepository,
  ICharityRepository? charityRepository,
  required Widget child,
  RouteFactory? onGenerateRoute,
}) {
  final checkoutViewModel = CheckoutViewModel(
    donationRepository: _DonationRepositoryStub(),
    checkoutRepository: _CheckoutRepositoryStub(),
    navigator: navigator,
    currentUserIdProvider: () => 'buyer-1',
  );
  return MultiProvider(
    providers: [
      Provider<FirebaseAuth>.value(value: TestFirebaseAuth()),
      Provider<NavigationProvider>.value(value: navigator),
      ChangeNotifierProvider<ProductViewModel>.value(value: productViewModel),
      ChangeNotifierProvider<CheckoutViewModel>.value(value: checkoutViewModel),
      if (charityProfileRepository != null)
        Provider<ICharityProfileRepository>.value(
          value: charityProfileRepository,
        ),
      if (charityRepository != null)
        ChangeNotifierProvider<CharityViewModel>(
          create: (_) => CharityViewModel(
            charityRepository: charityRepository,
            navigator: navigator,
          ),
        ),
    ],
    child: MaterialApp(
      theme: buildTheme(Brightness.light),
      navigatorKey: navigator.navigatorKey,
      onGenerateRoute: onGenerateRoute ?? AppRoutes.generateRoute,
      home: child,
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Donate uses the short description for the matching charity ID only', (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final unicef = _dogsTrust.copyWith(
      id: 'JjtnorVqAxWBSmX8wOX9',
      name: 'UNICEF',
      description: 'Full UNICEF profile description.',
    );
    final other = unicef.copyWith(id: 'other-record', description: 'Another record with the same name.');
    final navigator = NavigationProvider();
    final repository = _CharityRepositoryStub([unicef, other]);
    final productViewModel = ProductViewModel(
      productRepository: _ProductRepositoryStub(),
      navigator: navigator,
    );
    Future<void> openPage({required bool selectionMode}) async {
      await tester.pumpWidget(_wrapWithProviders(
        navigator: navigator,
        productViewModel: productViewModel,
        charityRepository: repository,
        child: CharityPage(selectionMode: selectionMode),
      ));
      await tester.pumpAndSettle();
    }

    const shortDescription =
        'Help children grow up healthy, with vaccines, clean water and care when emergencies strike.';
    await openPage(selectionMode: true);
    final shortText = find.text(shortDescription);
    expect(shortText, findsOneWidget);
    expect(tester.widget<Text>(shortText).maxLines, isNull);
    expect(find.text(other.description!), findsOneWidget);
    expect(find.text(unicef.description!), findsNothing);

    await openPage(selectionMode: false);
    expect(shortText, findsNothing);
    expect(find.text(unicef.description!), findsOneWidget);
  });

  testWidgets(
    'renders Dogs Trust layout, isolates charity listings, navigates to ProductPage and back',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final navigator = NavigationProvider();
      final productViewModel = ProductViewModel(
        productRepository: _ProductRepositoryStub(),
        navigator: navigator,
        currentUserIdProvider: () => 'buyer-1',
      )..setProduct(_otherCharityProduct);

      final repo = _FakeCharityProfileRepository(
        charity: _dogsTrust,
        returnedProducts: [_dogsProduct1, _otherCharityProduct, _dogsProduct2],
      );

      await tester.pumpWidget(
        _wrapWithProviders(
          navigator: navigator,
          productViewModel: productViewModel,
          charityProfileRepository: repo,
          child: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => CharityProfilePage(
                        args: CharityProfileArgs(charity: _dogsTrust),
                        repository: repo,
                      ),
                    ),
                  ),
                  child: const Text('Open Dogs Trust'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Dogs Trust'));
      await tester.pumpAndSettle();

      expect(find.text(AppStrings.charityProfileTitle), findsOneWidget);
      expect(find.text('Dogs Trust'), findsOneWidget);
      expect(find.text(AppStrings.charityProfileLocation), findsOneWidget);
      expect(find.text(_dogsTrust.description!), findsOneWidget);

      // Verify description renders above product listings.
      final descBottom = tester.getBottomLeft(find.text(_dogsTrust.description!)).dy;
      final firstCardTop = tester.getTopLeft(find.text('Example product 1')).dy;
      expect(descBottom, lessThan(firstCardTop));

      // Verify Charity X items show and Charity Y item is strictly excluded.
      expect(find.text('Example product 1'), findsOneWidget);
      expect(find.text('Example product 2'), findsOneWidget);
      expect(find.text('Charity Y exclusive'), findsNothing);

      // Selecting a product opens ProductPage; pressing back returns to CharityProfilePage.
      await tester.tap(find.text('Example product 1'));
      await tester.pumpAndSettle();
      expect(find.byType(ProductPage), findsOneWidget);
      expect(find.text(_dogsProduct1.description), findsOneWidget);

      await tester.tap(find.byTooltip('Back').first);
      await tester.pumpAndSettle();
      expect(find.byType(CharityProfilePage), findsOneWidget);
      expect(find.text('Dogs Trust'), findsOneWidget);

      // Workable back button on CharityProfilePage returns to previous route.
      await tester.tap(find.byKey(const ValueKey('charity-profile-back-button')));
      await tester.pumpAndSettle();
      expect(find.text('Open Dogs Trust'), findsOneWidget);
    },
  );

  testWidgets(
    'preserves earlier ProductPage route across Product A -> View Charity Profile -> Product B -> Back -> Back',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final navigator = NavigationProvider();
      final productViewModel = ProductViewModel(
        productRepository: _ProductRepositoryStub(),
        navigator: navigator,
        currentUserIdProvider: () => 'buyer-1',
      )..setProduct(_otherCharityProduct);

      final repo = _FakeCharityProfileRepository(
        charity: _dogsTrust,
        returnedProducts: [_dogsProduct1, _dogsProduct2],
      );

      await tester.pumpWidget(
        _wrapWithProviders(
          navigator: navigator,
          productViewModel: productViewModel,
          charityProfileRepository: repo,
          child: const ProductPage(),
        ),
      );
      await tester.pumpAndSettle();

      // Ancestor route initially displays Product A (_otherCharityProduct).
      expect(find.text(_otherCharityProduct.description), findsOneWidget);

      // Navigate into Dogs Trust charity profile via View Charity Profile route.
      unawaited(navigator.openCharityProfile(_dogsTrust));
      await tester.pumpAndSettle();
      expect(find.byType(CharityProfilePage), findsOneWidget);

      // Open Product B (_dogsProduct2) from Dogs Trust profile.
      await tester.tap(find.text('Example product 2'));
      await tester.pumpAndSettle();
      expect(find.text(_dogsProduct2.description), findsOneWidget);

      // Pop from Product B back to Dogs Trust CharityProfilePage.
      await tester.tap(find.byTooltip('Back').first);
      await tester.pumpAndSettle();
      expect(find.byType(CharityProfilePage), findsOneWidget);

      // Pop from CharityProfilePage back to original Product A route.
      await tester.tap(find.byKey(const ValueKey('charity-profile-back-button')));
      await tester.pumpAndSettle();
      expect(find.byType(ProductPage), findsOneWidget);
      expect(find.text(_otherCharityProduct.description), findsOneWidget);
    },
  );

  testWidgets(
    'requires confirmation popup before reporting or blocking a charity',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final reports = <Map<String, String?>>[];
      final blocks = <String>[];
      final navigator = NavigationProvider();
      final productViewModel = ProductViewModel(
        productRepository: _ProductRepositoryStub(),
        navigator: navigator,
        currentUserIdProvider: () => 'buyer-1',
      );
      final repo = _FakeCharityProfileRepository(
        charity: _dogsTrust,
        returnedProducts: [_dogsProduct1],
      );

      await tester.pumpWidget(
        _wrapWithProviders(
          navigator: navigator,
          productViewModel: productViewModel,
          charityProfileRepository: repo,
          child: CharityProfilePage(
            args: CharityProfileArgs(charity: _dogsTrust),
            repository: repo,
            onReportCharity: (charityId, {required reason, message}) async {
              reports.add({
                'charityId': charityId,
                'reason': reason,
                'message': message,
              });
              return Result.success(null);
            },
            onBlockCharity: (charityId) async {
              blocks.add(charityId);
              return Result.success(null);
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Report charity: cancelling confirmation popup prevents opening report sheet.
      await tester.tap(find.byKey(const ValueKey('charity-profile-safety-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppStrings.reportCharityMenuLabel));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.reportCharityConfirmTitle), findsOneWidget);
      await tester.tap(find.text(AppStrings.productPageCancel));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.productPageReportSubmit), findsNothing);
      expect(reports, isEmpty);

      // Confirm report popup -> opens report sheet -> submit report.
      await tester.tap(find.byKey(const ValueKey('charity-profile-safety-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppStrings.reportCharityMenuLabel));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppStrings.reportCharityConfirmAction));
      await tester.pumpAndSettle();
      expect(find.text('Misleading information'), findsOneWidget);
      await tester.tap(find.text('Misleading information'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppStrings.productPageReportSubmit));
      await tester.pumpAndSettle();
      expect(reports, [
        {
          'charityId': 'dogs-trust',
          'reason': 'misleading_information',
          'message': '',
        },
      ]);

      // 2. Block charity: cancelling confirmation popup leaves listings visible.
      await tester.tap(find.byKey(const ValueKey('charity-profile-safety-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppStrings.blockCharityMenuLabel));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.blockCharityConfirmTitle), findsOneWidget);
      await tester.tap(find.text(AppStrings.productPageCancel));
      await tester.pumpAndSettle();
      expect(blocks, isEmpty);
      expect(find.text('Example product 1'), findsOneWidget);

      // Confirm block popup -> calls block handler and hides listings.
      await tester.tap(find.byKey(const ValueKey('charity-profile-safety-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppStrings.blockCharityMenuLabel));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppStrings.blockCharityConfirmAction));
      await tester.pumpAndSettle();
      expect(blocks, ['dogs-trust']);
      expect(find.text('Example product 1'), findsNothing);
      expect(find.text(AppStrings.charityProfileBlockedMessage), findsOneWidget);
    },
  );

  testWidgets(
    'all charity logo touchpoints open CharityProfilePage except CharityPage selectionMode',
    (tester) async {
      tester.view.physicalSize = const Size(500, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final openedRoutes = <CharityProfileArgs>[];

      Route<dynamic> captureRoute(RouteSettings settings) {
        if (settings.name == AppRoutes.charityProfile) {
          openedRoutes.add(CharityProfileArgs.fromRouteArgument(settings.arguments)!);
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => const Scaffold(body: Text('Charity Destination')),
          );
        }
        return AppRoutes.generateRoute(settings);
      }

      ProductViewModel makeVm(NavigationProvider nav) => ProductViewModel(
            productRepository: _ProductRepositoryStub(),
            navigator: nav,
            currentUserIdProvider: () => 'buyer-1',
          );

      // A. ProductCard badge
      final navA = NavigationProvider();
      await tester.pumpWidget(
        _wrapWithProviders(
          navigator: navA,
          productViewModel: makeVm(navA),
          onGenerateRoute: captureRoute,
          child: Scaffold(
            body: Center(
              child: SizedBox(
                width: 220,
                child: ProductCard(product: _dogsProduct1),
              ),
            ),
          ),
        ),
      );
      await tester.tap(
        find.byKey(ValueKey('product-card-charity-logo-${_dogsProduct1.id}')),
      );
      await tester.pumpAndSettle();
      expect(openedRoutes.last.charityId, 'dogs-trust');

      // B. DiscoverCharityCard logo badge and cover image
      final navB = NavigationProvider();
      await tester.pumpWidget(
        _wrapWithProviders(
          navigator: navB,
          productViewModel: makeVm(navB),
          onGenerateRoute: captureRoute,
          child: const Scaffold(
            body: Center(
              child: SizedBox(
                width: 240,
                child: DiscoverCharityCard(
                  title: 'Dogs Trust',
                  description: 'Desc',
                  imagePath: AppImages.product1,
                  logoPath: AppImages.mind,
                  likes: 4,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.runAsync(
        () => precacheImage(
          const AssetImage(AppImages.product1),
          tester.element(find.byType(DiscoverCharityCard)),
        ),
      );
      await tester.pumpAndSettle();

      // Tapping the like button toggles like state without opening the profile.
      final countBeforeLikeTap = openedRoutes.length;
      expect(find.byIcon(Icons.favorite_border), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('discover-charity-like-Dogs Trust')),
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.favorite), findsOneWidget);
      expect(openedRoutes.length, countBeforeLikeTap);

      // Tapping the cover image opens CharityProfilePage.
      await tester.tap(
        find.byKey(const ValueKey('discover-charity-image-Dogs Trust')),
      );
      await tester.pumpAndSettle();
      expect(openedRoutes.length, countBeforeLikeTap + 1);
      expect(openedRoutes.last.charityName, 'Dogs Trust');
      expect(openedRoutes.last.charityImageUrl, AppImages.mind);
      navB.goBack();
      await tester.pumpAndSettle();

      // Tapping the logo badge also opens CharityProfilePage.
      await tester.tap(
        find.byKey(const ValueKey('discover-charity-logo-Dogs Trust')),
      );
      await tester.pumpAndSettle();
      expect(openedRoutes.length, countBeforeLikeTap + 2);
      expect(openedRoutes.last.charityName, 'Dogs Trust');

      // C. OrderCard logo badge
      const order = OrderSummary(
        id: 'order-1',
        productId: 'dogs-p1',
        productName: 'Shirt',
        imageUrl: '',
        size: 'M',
        charityId: 'dogs-trust',
        charityLogoUrl: AppImages.mind,
        itemPriceMinor: 300,
        totalAmountMinor: 330,
        currency: 'GBP',
        deliveryState: 'pending',
        deliveryLabel: '',
      );
      final navC = NavigationProvider();
      await tester.pumpWidget(
        _wrapWithProviders(
          navigator: navC,
          productViewModel: makeVm(navC),
          onGenerateRoute: captureRoute,
          child: const Scaffold(body: OrderCard(order: order)),
        ),
      );
      expect(
        find.bySemanticsLabel(AppStrings.charityProfileViewButton),
        findsOneWidget,
      );
      final countBeforeOrderTap = openedRoutes.length;
      await tester.tap(find.byKey(const ValueKey('order-charity-logo-order-1')));
      await tester.pumpAndSettle();
      expect(openedRoutes.length, countBeforeOrderTap + 1);
      expect(openedRoutes.last.charityId, 'dogs-trust');

      // D. BasketListItem charity logo badge
      final navD = NavigationProvider();
      final basketProduct = Product(
        id: _dogsProduct1.id,
        userId: _dogsProduct1.userId,
        name: _dogsProduct1.name,
        description: _dogsProduct1.description,
        quality: _dogsProduct1.quality,
        productImages: const [],
        donation: _dogsProduct1.donation,
        price: _dogsProduct1.price,
        securityFee: _dogsProduct1.securityFee,
        likes: _dogsProduct1.likes,
        number: _dogsProduct1.number,
        size: _dogsProduct1.size,
        postageSizeId: _dogsProduct1.postageSizeId,
        charityId: _dogsProduct1.charityId,
        charity: _dogsProduct1.charity,
      );
      await tester.pumpWidget(
        _wrapWithProviders(
          navigator: navD,
          productViewModel: makeVm(navD),
          onGenerateRoute: captureRoute,
          child: Scaffold(body: BasketListItem(product: basketProduct)),
        ),
      );
      final countBeforeBasketTap = openedRoutes.length;
      await tester.tap(
        find.byKey(ValueKey('basket-charity-logo-${_dogsProduct1.id}')),
      );
      await tester.pumpAndSettle();
      expect(openedRoutes.length, countBeforeBasketTap + 1);
      expect(openedRoutes.last.charityId, 'dogs-trust');

      // E. CharityPage browse mode (selectionMode: false) opens CharityProfilePage
      final routeCountBeforeBrowse = openedRoutes.length;
      final navE = NavigationProvider();
      await tester.pumpWidget(
        _wrapWithProviders(
          navigator: navE,
          productViewModel: makeVm(navE),
          charityRepository: _CharityRepositoryStub(),
          onGenerateRoute: captureRoute,
          child: const CharityPage(selectionMode: false),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dogs Trust'));
      await tester.pumpAndSettle();
      expect(openedRoutes.length, routeCountBeforeBrowse + 1);
      expect(openedRoutes.last.charityId, 'dogs-trust');

      // F. CharityPage listing selection mode (selectionMode: true) returns selection cleanly
      final navKey2 = NavigationProvider();
      Charity? selectedFromListing;
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<NavigationProvider>.value(value: navKey2),
            ChangeNotifierProvider<ProductViewModel>.value(value: makeVm(navKey2)),
            ChangeNotifierProvider<CharityViewModel>(
              create: (_) => CharityViewModel(
                charityRepository: _CharityRepositoryStub(),
                navigator: navKey2,
              ),
            ),
          ],
          child: MaterialApp(
            navigatorKey: navKey2.navigatorKey,
            onGenerateRoute: captureRoute,
            home: Scaffold(
              body: TextButton(
                onPressed: () async {
                  final picked = await navKey2.navigatorKey.currentState!
                      .push<Charity>(
                    MaterialPageRoute(
                      builder: (_) => const CharityPage(selectionMode: true),
                    ),
                  );
                  selectedFromListing = picked;
                },
                child: const Text('Pick Charity'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Pick Charity'));
      await tester.pumpAndSettle();
      final countBeforeSelectionTap = openedRoutes.length;
      await tester.tap(find.text('Dogs Trust'));
      await tester.pumpAndSettle();
      expect(openedRoutes.length, countBeforeSelectionTap);
      expect(selectedFromListing?.id, 'dogs-trust');
    },
  );

  testWidgets(
    'empty charity listings state shows branded List an item button that navigates to Donations with charity preselected',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final navigator = NavigationProvider();
      final productViewModel = ProductViewModel(
        productRepository: _ProductRepositoryStub(),
        navigator: navigator,
        currentUserIdProvider: () => 'buyer-1',
      );
      final emptyRepo = _FakeCharityProfileRepository(
        charity: _dogsTrust,
        returnedProducts: const [],
      );
      Charity? capturedInitialCharity;

      await tester.pumpWidget(
        _wrapWithProviders(
          navigator: navigator,
          productViewModel: productViewModel,
          charityProfileRepository: emptyRepo,
          onGenerateRoute: (settings) {
            if (settings.name == AppRoutes.donations) {
              capturedInitialCharity = settings.arguments as Charity?;
              return MaterialPageRoute<bool>(
                settings: settings,
                builder: (_) => const Scaffold(
                  body: Text('Donation Listing Destination'),
                ),
              );
            }
            return AppRoutes.generateRoute(settings);
          },
          child: CharityProfilePage(
            args: CharityProfileArgs(charity: _dogsTrust),
            repository: emptyRepo,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(AppStrings.charityProfileEmptyListings), findsOneWidget);
      final listButton = find.byKey(
        const ValueKey('charity-profile-list-item-button'),
      );
      expect(listButton, findsOneWidget);
      expect(
        find.widgetWithText(FilledButton, AppStrings.charityProfileListAnItem),
        findsOneWidget,
      );

      await tester.tap(listButton);
      await tester.pumpAndSettle();

      expect(find.text('Donation Listing Destination'), findsOneWidget);
      expect(capturedInitialCharity?.id, 'dogs-trust');
      expect(capturedInitialCharity?.name, 'Dogs Trust');
    },
  );

  testWidgets('charity cards update counts on open, load more and refresh, preserving a newer unlike', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final navigator = NavigationProvider();
    final model = ProductViewModel(productRepository: _ProductRepositoryStub(), navigator: navigator)
      ..cacheLikedProducts([_dogsProduct1, _dogsProduct2]);
    var firstCount = 4;
    Completer<void>? pending;
    final started = Completer<void>();
    final repository = _PaginatedCharityProfileRepository(
      onFetchCharity: ({charityId, charityName}) async => Result.success(_dogsTrust),
      onFetchProducts: (charity, {limit = 20, cursor}) async {
        final product = cursor == null ? _dogsProduct1 : _dogsProduct2;
        final snapshot = Product.fromJson({...product.toJson(), 'charity': null, 'likes': cursor == null ? firstCount : 6});
        if (pending != null) {
          started.complete();
          await pending.future;
        }
        return Result.success(CharityProfilePageData(
          charity: charity,
          products: [snapshot],
          nextCursor: cursor == null ? 'second' : null,
          hasMore: cursor == null,
        ));
      },
    );
    await tester.pumpWidget(_wrapWithProviders(
      navigator: navigator,
      productViewModel: model,
      child: CharityProfilePage(args: CharityProfileArgs(charity: _dogsTrust), repository: repository),
    ));
    await tester.pumpAndSettle();

    Finder countOn(Product product, int count) => find.descendant(
      of: find.byKey(ValueKey('product-like-${product.id}')),
      matching: find.text('$count'),
    );
    expect(countOn(_dogsProduct1, 4), findsOneWidget);
    // Loading another page must not reapply the first page's old count.
    final newerListing = Product.fromJson({..._dogsProduct1.toJson(), 'charity': null, 'likes': 7});
    model.beginProductCountRefresh()([newerListing]);
    await tester.tap(find.text(AppStrings.profileListingsLoadMore));
    await tester.pumpAndSettle();
    expect(countOn(_dogsProduct1, 7), findsOneWidget);
    expect(countOn(_dogsProduct2, 6), findsOneWidget);

    firstCount = 5;
    final refresh = tester.widget<RefreshIndicator>(find.byType(RefreshIndicator)).onRefresh;
    await refresh();
    await tester.pumpAndSettle();
    expect(countOn(_dogsProduct1, 5), findsOneWidget);

    pending = Completer<void>();
    final delayedRefresh = refresh();
    await started.future;
    expect((await model.setProductLiked(_dogsProduct1, false)).isSuccess, isTrue);
    pending.complete();
    await delayedRefresh;
    await tester.pumpAndSettle();
    expect(countOn(_dogsProduct1, 4), findsOneWidget);
    expect(model.isProductLiked(_dogsProduct1.id), isFalse);
  });

  testWidgets(
    'advances past empty filtered initial pages without showing the empty state alongside Load more, and refreshes when embedded charity changes',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final navigator = NavigationProvider();
      final productViewModel = ProductViewModel(
        productRepository: _ProductRepositoryStub(),
        navigator: navigator,
        currentUserIdProvider: () => 'buyer-1',
      );

      final paginatedRepo = _PaginatedCharityProfileRepository(
        onFetchCharity: ({charityId, charityName}) async => Result.success(
          charityId == 'other-charity' ? _otherCharity : _dogsTrust,
        ),
        onFetchProducts: (charity, {limit = 20, cursor}) async {
          if (charity.id == 'other-charity') {
            return Result.success(
              CharityProfilePageData(
                charity: charity,
                products: [_otherCharityProduct],
                nextCursor: null,
                hasMore: false,
              ),
            );
          }
          if (cursor == null) {
            // Page 1 returns only an item belonging to another charity, which
            // CharityProfileViewModel filters out while hasMore is true.
            return Result.success(
              CharityProfilePageData(
                charity: charity,
                products: [_otherCharityProduct],
                nextCursor: 'page-2',
                hasMore: true,
              ),
            );
          }
          if (cursor == 'page-2') {
            return Result.success(
              CharityProfilePageData(
                charity: charity,
                products: [_dogsProduct1],
                nextCursor: null,
                hasMore: false,
              ),
            );
          }
          return Result.success(
            CharityProfilePageData(
              charity: charity,
              products: const [],
              nextCursor: null,
              hasMore: false,
            ),
          );
        },
      );

      await tester.pumpWidget(
        _wrapWithProviders(
          navigator: navigator,
          productViewModel: productViewModel,
          charityProfileRepository: paginatedRepo,
          child: CharityProfilePage(
            args: CharityProfileArgs(charity: _dogsTrust),
            repository: paginatedRepo,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // ViewModel automatically skipped empty filtered page 1 to show page 2 directly.
      expect(find.text('Example product 1'), findsOneWidget);
      expect(find.text(AppStrings.charityProfileEmptyListings), findsNothing);
      expect(find.text(AppStrings.profileListingsLoadMore), findsNothing);

      // Replacing the embedded Charity object (without separate charityId/charityName) refreshes the page.
      await tester.pumpWidget(
        _wrapWithProviders(
          navigator: navigator,
          productViewModel: productViewModel,
          charityProfileRepository: paginatedRepo,
          child: CharityProfilePage(
            args: CharityProfileArgs(charity: _otherCharity),
            repository: paginatedRepo,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Other Charity'), findsOneWidget);
      expect(find.text('Charity Y exclusive'), findsOneWidget);
    },
  );

  testWidgets(
    'does not show the empty-listings message alongside Load more when products remain empty past the auto-advance cap',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final navigator = NavigationProvider();
      final productViewModel = ProductViewModel(
        productRepository: _ProductRepositoryStub(),
        navigator: navigator,
        currentUserIdProvider: () => 'buyer-1',
      );

      var pageIndex = 0;
      final deepRepo = _PaginatedCharityProfileRepository(
        onFetchCharity: ({charityId, charityName}) async =>
            Result.success(_dogsTrust),
        onFetchProducts: (charity, {limit = 20, cursor}) async {
          pageIndex++;
          if (pageIndex <= 5) {
            return Result.success(
              CharityProfilePageData(
                charity: charity,
                products: [_otherCharityProduct],
                nextCursor: 'page-${pageIndex + 1}',
                hasMore: true,
              ),
            );
          }
          return Result.success(
            CharityProfilePageData(
              charity: charity,
              products: [_dogsProduct1],
              nextCursor: null,
              hasMore: false,
            ),
          );
        },
      );

      await tester.pumpWidget(
        _wrapWithProviders(
          navigator: navigator,
          productViewModel: productViewModel,
          charityProfileRepository: deepRepo,
          child: CharityProfilePage(
            args: CharityProfileArgs(charity: _dogsTrust),
            repository: deepRepo,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Empty message and List button must NOT render while more pages exist.
      expect(find.text(AppStrings.charityProfileEmptyListings), findsNothing);
      expect(
        find.byKey(const ValueKey('charity-profile-list-item-button')),
        findsNothing,
      );
      expect(find.text(AppStrings.profileListingsLoadMore), findsOneWidget);

      await tester.tap(find.text(AppStrings.profileListingsLoadMore));
      await tester.pumpAndSettle();
      expect(find.text('Example product 1'), findsOneWidget);
      expect(find.text(AppStrings.profileListingsLoadMore), findsNothing);
    },
  );

  testWidgets(
    'shows load-more error and retries cleanly when fetching next page fails',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final navigator = NavigationProvider();
      final productViewModel = ProductViewModel(
        productRepository: _ProductRepositoryStub(),
        navigator: navigator,
        currentUserIdProvider: () => 'buyer-1',
      );
      var page2Calls = 0;

      final repo = _PaginatedCharityProfileRepository(
        onFetchCharity: ({charityId, charityName}) async =>
            Result.success(_dogsTrust),
        onFetchProducts: (charity, {limit = 20, cursor}) async {
          if (cursor == null) {
            return Result.success(
              CharityProfilePageData(
                charity: charity,
                products: [_dogsProduct1],
                nextCursor: 'page-2',
                hasMore: true,
              ),
            );
          }
          page2Calls++;
          if (page2Calls == 1) {
            return Result.failure(AppStrings.charityProfileLoadError);
          }
          return Result.success(
            CharityProfilePageData(
              charity: charity,
              products: [_dogsProduct2],
              nextCursor: null,
              hasMore: false,
            ),
          );
        },
      );

      await tester.pumpWidget(
        _wrapWithProviders(
          navigator: navigator,
          productViewModel: productViewModel,
          charityProfileRepository: repo,
          child: CharityProfilePage(
            args: CharityProfileArgs(charity: _dogsTrust),
            repository: repo,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Example product 1'), findsOneWidget);
      expect(find.text(AppStrings.profileListingsLoadMore), findsOneWidget);

      await tester.tap(find.text(AppStrings.profileListingsLoadMore));
      await tester.pumpAndSettle();

      expect(find.text('Example product 1'), findsOneWidget);
      expect(find.text(AppStrings.profileListingsLoadMoreFailed), findsOneWidget);
      expect(find.text(AppStrings.retry), findsOneWidget);

      await tester.tap(find.text(AppStrings.retry));
      await tester.pumpAndSettle();

      expect(find.text('Example product 1'), findsOneWidget);
      expect(find.text('Example product 2'), findsOneWidget);
      expect(find.text(AppStrings.profileListingsLoadMoreFailed), findsNothing);
      expect(find.text(AppStrings.retry), findsNothing);
      expect(find.text(AppStrings.profileListingsLoadMore), findsNothing);
    },
  );
}

class _PaginatedCharityProfileRepository implements ICharityProfileRepository {
  _PaginatedCharityProfileRepository({
    required this.onFetchCharity,
    required this.onFetchProducts,
  });

  final Future<Result<Charity>> Function({
    String? charityId,
    String? charityName,
  }) onFetchCharity;
  final Future<Result<CharityProfilePageData>> Function(
    Charity charity, {
    int limit,
    String? cursor,
  }) onFetchProducts;

  @override
  Future<Result<Charity>> fetchCharity({
    String? charityId,
    String? charityName,
  }) => onFetchCharity(charityId: charityId, charityName: charityName);

  @override
  Future<Result<CharityProfilePageData>> fetchProducts(
    Charity charity, {
    int limit = 20,
    String? cursor,
  }) => onFetchProducts(charity, limit: limit, cursor: cursor);
}
