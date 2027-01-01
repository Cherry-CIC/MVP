import 'dart:async';

import 'package:cherry_mvp/core/config/app_images.dart';
import 'package:cherry_mvp/core/models/product.dart';
import 'package:cherry_mvp/core/router/router.dart';
import 'package:cherry_mvp/core/utils/result.dart';
import 'package:cherry_mvp/features/checkout/checkout_repository.dart';
import 'package:cherry_mvp/features/checkout/checkout_view_model.dart';
import 'package:cherry_mvp/features/donation/donation_repository.dart';
import 'package:cherry_mvp/features/home/home_repository.dart' as home;
import 'package:cherry_mvp/features/home/home_viewmodel.dart';
import 'package:cherry_mvp/features/products/deleted_listings.dart';
import 'package:cherry_mvp/features/products/delete_listing_view_model.dart';
import 'package:cherry_mvp/features/products/edit_listing/edit_listing_draft.dart';
import 'package:cherry_mvp/features/products/edit_listing/edit_listing_repository.dart';
import 'package:cherry_mvp/features/products/product_page.dart';
import 'package:cherry_mvp/features/products/product_repository.dart';
import 'package:cherry_mvp/features/products/product_viewmodel.dart';
import 'package:cherry_mvp/features/products/widgets/listing_actions_menu.dart';
import 'package:cherry_mvp/features/profile/models/seller_listing.dart';
import 'package:cherry_mvp/features/profile/profile_listings_repository.dart';
import 'package:cherry_mvp/features/profile/profile_listings_view_model.dart';
import 'package:cherry_mvp/features/profile/widgets/profile_listings_section.dart';
import 'package:cherry_mvp/features/profile/widgets/seller_listing_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/unexpected_api_service.dart';

const _product = Product(
  id: 'listing',
  userId: 'seller',
  name: 'Blue jacket',
  description: 'A blue denim jacket',
  quality: 'GOOD',
  productImages: [AppImages.product1],
  donation: 10,
  price: 10,
  securityFee: 1,
  likes: 0,
  number: 1,
  size: 'M',
  postageSizeId: 'small',
  status: 'active',
);

class _DetailsApi extends UnexpectedApiService {
  Product current = _product;
  int reads = 0;
  bool unavailable = false;

  @override
  Future<Result<T>> get<T>(String endpoint, {Map<String, dynamic>? queryParameters}) async {
    reads++;
    if (unavailable) return Result.failure('Not found', statusCode: 404);
    return Result.success({'success': true, 'data': current.toJson()} as T);
  }
}

class _Products extends ProductRepository {
  _Products(this.api, DeletedListings deleted) : super(api, deletedListings: deleted);
  final _DetailsApi api;
  Product get current => api.current;
  set current(Product product) => api.current = product;
  final visibilityRequests = <bool>[];
  Future<Result<void>> Function()? visibilityResponse;
  @override
  Future<Result<void>> setListingHidden(String productId, {required String ownerId, required bool hidden}) async {
    visibilityRequests.add(hidden);
    final result = await (visibilityResponse?.call() ?? Future.value(Result<void>.success(null, statusCode: 200)));
    if (result.isSuccess) {
      current = Product.fromJson({...current.toJson(), 'status': hidden ? 'unlisted' : 'active'});
    }
    return result;
  }

  int deletes = 0;
  Future<Result<void>> Function() respond = () async => Result.success(null, statusCode: 200);

  @override
  Future<Result<void>> deleteProduct(String id) {
    deletes++;
    return respond();
  }
}

class _Profile implements IProfileListingsRepository {
  _Profile(this.products, {this.sold = false});
  final _Products products;
  final bool sold;
  int reads = 0;
  bool failRefresh = false;
  @override
  Future<Result<ProfileListingsPage>> fetchListings({int limit = 20, String? cursor}) async {
    reads++;
    if (failRefresh) return Result.failure('Temporary failure');
    return Result.success(
      ProfileListingsPage(
        listings: [
          SellerListing(
            id: 'listing',
            name: 'Blue jacket',
            imageUrls: const [],
            price: 10,
            userId: 'seller',
            status: sold ? 'sold' : products.current.status,
            number: sold ? 0 : products.current.number,
          ),
        ],
        limit: 20,
        nextCursor: null,
        hasMore: false,
      ),
    );
  }
}

class _Home implements home.IHomeRepository {
  _Home(this.products);
  final _Products products;
  int reads = 0;
  @override
  Future<Result<home.ProductPage>> fetchProducts({
    int limit = 20,
    String? cursor,
    String? search,
    String? categoryId,
  }) async {
    reads++;
    return Result.success(
      home.ProductPage(
        products: [if (products.current.status == 'active') products.current],
        limit: 20,
        nextCursor: null,
        hasMore: false,
      ),
    );
  }
}

class _Edit implements IEditListingRepository {
  _Edit(this.uid);
  final String Function() uid;
  @override
  bool canEdit(Product p) => p.userId == uid() && p.number > 0 && (p.status == 'active' || p.status == 'unlisted');
  @override
  Future<Result<Product>> load(String id) async => Result.success(_product);
  @override
  Future<EditListingSaveResult> save(Product original, EditListingDraft draft) => throw UnimplementedError();
}

class _Checkout implements ICheckoutRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Donation implements IDonationRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Harness {
  _Harness({this.uid = 'seller', bool sold = false}) {
    products = _Products(_DetailsApi(), deleted);
    profileRepo = _Profile(products, sold: sold);
    profile = ProfileListingsViewModel(
      repository: profileRepo,
      deletedListings: deleted,
      currentUserIdProvider: () => uid,
    );
    productVm = ProductViewModel(
      productRepository: products,
      navigator: nav,
      deletedListings: deleted,
      currentUserIdProvider: () => uid,
    );
    homeVm = HomeViewModel(homeRepository: homeRepo, deletedListings: deleted);
    deletion = DeleteListingViewModel(
      repository: products,
      deletedListings: deleted,
      currentUserId: () => uid,
    );
    checkout = CheckoutViewModel(
      checkoutRepository: _Checkout(),
      donationRepository: _Donation(),
      navigator: nav,
      currentUserIdProvider: () => uid,
    );
  }
  String uid;
  final nav = NavigationProvider();
  final deleted = DeletedListings();
  late final homeRepo = _Home(products);
  late final _Products products;
  late final _Profile profileRepo;
  late final ProfileListingsViewModel profile;
  late final ProductViewModel productVm;
  late final HomeViewModel homeVm;
  late final DeleteListingViewModel deletion;
  late final CheckoutViewModel checkout;
  final visited = <String?>[];

  Future<void> pump(WidgetTester tester, {double textScale = 1}) async {
    SharedPreferences.setMockInitialValues({});
    await profile.loadInitialListings();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<NavigationProvider>.value(value: nav),
          Provider<IEditListingRepository>.value(value: _Edit(() => uid)),
          ChangeNotifierProvider.value(value: deleted),
          ChangeNotifierProvider.value(value: productVm),
          ChangeNotifierProvider.value(value: profile),
          ChangeNotifierProvider.value(value: homeVm),
          ChangeNotifierProvider.value(value: deletion),
          ChangeNotifierProvider.value(value: checkout),
        ],
        child: MaterialApp(
          navigatorKey: nav.navigatorKey,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: ProfileListingsSection(onCreateListing: () {}),
            ),
          ),
          onGenerateRoute: (settings) {
            visited.add(settings.name);
            if (settings.name == AppRoutes.myListings ||
                settings.name == AppRoutes.editListing ||
                settings.name == AppRoutes.login) {
              return MaterialPageRoute<void>(
                settings: settings,
                builder: (_) => Scaffold(body: Text('Destination ${settings.name}')),
              );
            }
            return AppRoutes.generateRoute(settings);
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
  }
}

Future<void> _openConfirmation(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Manage Blue jacket'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Delete listing'));
  await tester.pumpAndSettle();
}

Future<void> _chooseDelete(WidgetTester tester) async {
  await _openConfirmation(tester);
  await tester.tap(find.widgetWithText(FilledButton, 'Delete listing'));
  await tester.pumpAndSettle();
}

Future<void> _openVisibility(WidgetTester tester, String action) async {
  await tester.tap(find.byTooltip('Manage Blue jacket'));
  await tester.pumpAndSettle();
  expect(find.text('Edit listing'), findsOneWidget);
  expect(find.text('Delete listing'), findsOneWidget);
  expect(find.text(action == 'Hide' ? 'Restore listing' : 'Hide listing'), findsNothing);
  await tester.tap(find.text('$action listing'));
  await tester.pumpAndSettle();
  expect(find.byType(AlertDialog), findsOneWidget);
  expect(find.text('$action this listing?'), findsOneWidget);
}

Future<void> _changeVisibility(WidgetTester tester, String action) async {
  await _openVisibility(tester, action);
  await tester.tap(find.widgetWithText(FilledButton, '$action listing'));
  await tester.pumpAndSettle();
}

void main() {
  for (final initiallyHidden in [false, true]) {
    testWidgets('seller card reflects a remote ${initiallyHidden ? "restore" : "hide"} on return from details', (
      tester,
    ) async {
      final h = _Harness();
      final hidden = Product.fromJson({..._product.toJson(), 'status': 'unlisted'});
      h.products.current = initiallyHidden ? hidden : _product;
      await h.pump(tester);
      expect(h.profile.listings.single.isHidden, initiallyHidden);

      h.products.current = initiallyHidden ? _product : hidden;
      await tester.tap(find.text('Blue jacket'));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(h.products.api.reads, 1);
      expect(h.profileRepo.reads, 1);
      expect(h.profile.listings.single.isHidden, !initiallyHidden);
      expect(find.text('Hidden'), initiallyHidden ? findsNothing : findsOneWidget);
      await _openVisibility(tester, initiallyHidden ? 'Hide' : 'Restore');
      expect(h.products.visibilityRequests, isEmpty);
    });

    testWidgets('retained owner details reflect a second route’s ${initiallyHidden ? "restore" : "hide"}', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final h = _Harness();
      if (initiallyHidden) h.products.current = Product.fromJson({..._product.toJson(), 'status': 'unlisted'});
      await h.pump(tester);
      await tester.tap(find.text('Blue jacket'));
      await tester.pumpAndSettle();
      unawaited(h.nav.navigateTo(AppRoutes.product, arguments: h.products.current));
      await tester.pumpAndSettle();
      await _changeVisibility(tester, initiallyHidden ? 'Restore' : 'Hide');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.textContaining('Only you can see'), initiallyHidden ? findsNothing : findsOneWidget);
      await _openVisibility(tester, initiallyHidden ? 'Hide' : 'Restore');
      expect(h.products.visibilityRequests, [!initiallyHidden]);
    });
  }

  testWidgets('a timed-out restore confirmed on readback refreshes Home and the current search once', (tester) async {
    final h = _Harness();
    h.products.current = Product.fromJson({..._product.toJson(), 'status': 'unlisted'});
    await h.pump(tester);
    h.homeVm.updateSearchText('jacket');
    await tester.pump(HomeViewModel.searchDebounceDuration);
    expect(h.homeVm.searchProducts, isEmpty);
    h.products.visibilityResponse = () async {
      h.products.current = _product;
      return Result.failure('Timed out');
    };
    await _changeVisibility(tester, 'Restore');
    expect(h.products.visibilityRequests, [false]);
    expect(h.profile.listings.single.status, 'active');
    expect(h.homeVm.products, [_product]);
    expect(h.homeVm.searchProducts, [_product]);
    expect(h.homeRepo.reads, 3);
    expect(find.text('Listing restored'), findsOneWidget);
  });

  for (final failRefresh in [false, true]) {
    testWidgets('a timeout with ${failRefresh ? "failed" : "still hidden"} readback does not refresh Home', (
      tester,
    ) async {
      final h = _Harness();
      h.products.current = Product.fromJson({..._product.toJson(), 'status': 'unlisted'});
      await h.pump(tester);
      h.profileRepo.failRefresh = failRefresh;
      h.products.visibilityResponse = () async => Result.failure('Timed out', statusCode: 408);
      await _changeVisibility(tester, 'Restore');
      expect(h.products.visibilityRequests, [false]);
      expect(h.profileRepo.reads, 2);
      expect(h.deleted.hiddenFromPublic('listing'), isTrue);
      expect(h.homeRepo.reads, 0);
      expect(find.text('Listing restored'), findsNothing);
      expect(find.textContaining('We couldn’t confirm'), findsOneWidget);
    });
  }

  testWidgets('hide on the profile, restore on details and keep the same seller card', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final h = _Harness();
    await h.pump(tester);
    await h.homeVm.fetchProducts();
    expect(h.homeVm.products, hasLength(1));
    await _changeVisibility(tester, 'Hide');
    expect(h.products.visibilityRequests, [true]);
    expect(h.deleted.contains('listing'), isFalse);
    expect(find.text('Hidden'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Blue jacket.*Hidden')), findsOneWidget);
    expect(h.homeVm.products, isEmpty);
    await tester.tap(find.text('Blue jacket'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Only you can see'), findsOneWidget);
    expect(find.text('Buy Now'), findsNothing);
    await _changeVisibility(tester, 'Restore');
    expect(find.textContaining('Only you can see'), findsNothing);
    expect(h.products.visibilityRequests, [true, false]);
    expect(h.products.deletes, 0);
    expect(h.homeVm.products, hasLength(1));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(SellerListingCard), findsOneWidget);
    expect(find.text('Hidden'), findsNothing);
    expect(h.profile.listings.single.status, 'active');
  });

  testWidgets('hide from a product snapshot and restore on the profile at large text', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final h = _Harness();
    await h.pump(tester, textScale: 2);
    unawaited(h.nav.navigateTo(AppRoutes.product, arguments: _product));
    await tester.pumpAndSettle();
    await _changeVisibility(tester, 'Hide');
    expect(find.textContaining('Only you can see'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Hidden'), findsOneWidget);
    await _changeVisibility(tester, 'Restore');
    expect(h.products.visibilityRequests, [true, false]);
    expect(find.text('Hidden'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final hidden in [false, true]) {
    testWidgets('cancelling the ${hidden ? "restore" : "hide"} prompt sends nothing', (tester) async {
      final h = _Harness();
      if (hidden) h.products.current = Product.fromJson({..._product.toJson(), 'status': 'unlisted'});
      await h.pump(tester);
      await _openVisibility(tester, hidden ? 'Restore' : 'Hide');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(h.products.visibilityRequests, isEmpty);
      expect(h.profile.listings.single.isHidden, hidden);
    });
  }

  testWidgets('a refused restore leaves the item hidden and never displays a backend message', (tester) async {
    final h = _Harness();
    h.products.current = Product.fromJson({..._product.toJson(), 'status': 'unlisted'});
    h.products.visibilityResponse = () async =>
        Result.failure('PRIVATE', statusCode: 409, errorCode: 'LISTING_NOT_AVAILABLE');
    await h.pump(tester);
    await _changeVisibility(tester, 'Restore');
    expect(find.text('This listing cannot be restored at the moment.'), findsOneWidget);
    expect(find.textContaining('PRIVATE'), findsNothing);
    expect(find.text('Hidden'), findsOneWidget);
    expect(h.products.visibilityRequests, [false]);
    expect(h.deleted.contains('listing'), isFalse);
  });

  testWidgets('pending hide disables the menu and prevents concurrent changes and deletion', (tester) async {
    final h = _Harness();
    final response = Completer<Result<void>>();
    h.products.visibilityResponse = () => response.future;
    await h.pump(tester);
    await _openVisibility(tester, 'Hide');
    await tester.tap(find.widgetWithText(FilledButton, 'Hide listing'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(tester.widget<ListingActionsMenu>(find.byType(ListingActionsMenu)).busy, isTrue);
    expect(find.text('Hidden'), findsNothing);
    final session = h.deletion.session;
    expect(await h.deletion.setHidden('listing', ownerId: 'seller', hidden: true, actionSession: session), isNull);
    expect(
      await h.deletion.delete('listing', ownerId: 'seller', knownSold: false, actionSession: session),
      DeleteListingOutcome.alreadyPending,
    );
    response.complete(Result.failure('PRIVATE', statusCode: 409, errorCode: 'LISTING_PAYMENT_PENDING'));
    await tester.pumpAndSettle();
    expect(h.products.visibilityRequests, [true]);
    expect(h.products.deletes, 0);
    expect(find.textContaining('A payment is in progress'), findsOneWidget);
    expect(find.text('Hidden'), findsNothing);
  });

  testWidgets('a different account cannot confirm a previous seller’s prompt', (tester) async {
    final h = _Harness();
    await h.pump(tester);
    await _openVisibility(tester, 'Hide');
    h.uid = 'other';
    await tester.tap(find.widgetWithText(FilledButton, 'Hide listing'));
    await tester.pumpAndSettle();
    expect(h.products.visibilityRequests, isEmpty);
  });

  test('late success after an account change cannot hide the new user’s listing', () async {
    final h = _Harness();
    final response = Completer<Result<void>>();
    h.products.visibilityResponse = () => response.future;
    final change = h.deletion.setHidden('listing', ownerId: 'seller', hidden: true, actionSession: h.deletion.session);
    h.uid = 'other';
    response.complete(Result.success(null, statusCode: 200));
    expect(await change, isNull);
    expect(h.deleted.hiddenFromPublic('listing'), isFalse);
    expect(h.deletion.isPending('listing'), isFalse);
  });

  testWidgets('a stale unlisted product cannot offer buyer actions or enter the basket', (tester) async {
    final h = _Harness(uid: 'buyer');
    final hidden = Product.fromJson({..._product.toJson(), 'status': 'unlisted'});
    await h.pump(tester);
    unawaited(h.nav.navigateTo(AppRoutes.product, arguments: hidden));
    await tester.pumpAndSettle();
    expect(find.text('This listing is no longer available.'), findsOneWidget);
    expect(find.byType(ListingActionsMenu), findsNothing);
    expect(h.checkout.addItem(hidden), isFalse);
  });

  for (final status in ['pending', null, 'active']) {
    testWidgets('no visibility action for ${status ?? "missing"} status with ineligible stock or state', (
      tester,
    ) async {
      final h = _Harness();
      h.products.current = Product.fromJson({
        ..._product.toJson(),
        'status': status,
        'number': status == 'active' ? 0 : 1,
      });
      await h.pump(tester);
      if (find.byType(ListingActionsMenu).evaluate().isNotEmpty) {
        await tester.tap(find.byTooltip('Manage Blue jacket'));
        await tester.pumpAndSettle();
        expect(find.text('Hide listing'), findsNothing);
        expect(find.text('Restore listing'), findsNothing);
      }
      expect(h.products.visibilityRequests, isEmpty);
    });
  }

  for (final snapshot in [false, true]) {
    testWidgets('plain 404 hides ${snapshot ? "hydrated details" : "a direct link"} without recording a deletion', (
      tester,
    ) async {
      final h = _Harness(uid: 'buyer');
      h.products.api.unavailable = true;
      await h.pump(tester);
      unawaited(
        h.nav.navigateTo(
          AppRoutes.product,
          arguments: snapshot
              ? Product.fromJson({..._product.toJson(), 'charityId': 'charity'})
              : {'productId': 'listing'},
        ),
      );
      await tester.pumpAndSettle();
      expect(h.products.api.reads, 1);
      expect(find.text('This listing is no longer available.'), findsOneWidget);
      expect(find.text('Buy Now'), findsNothing);
      expect(h.deleted.contains('listing'), isFalse);
    });
  }

  testWidgets('an uncertain hide reads back the seller status without repeating the write', (tester) async {
    final h = _Harness();
    await h.pump(tester);
    await h.homeVm.fetchProducts();
    h.products.visibilityResponse = () async {
      h.products.current = Product.fromJson({..._product.toJson(), 'status': 'unlisted'});
      return Result.failure('Timed out');
    };
    await _changeVisibility(tester, 'Hide');
    expect(h.products.visibilityRequests, [true]);
    expect(h.profileRepo.reads, 2);
    expect(find.text('Listing hidden'), findsNothing);
    expect(find.text('Hidden'), findsOneWidget);
    expect(h.homeVm.products, isEmpty);
    h.products.current = _product;
    await h.profile.refreshListings();
    await tester.pumpAndSettle();
    expect(h.deleted.hiddenFromPublic('listing'), isFalse);
    expect(find.text('Hidden'), findsNothing);
  });

  testWidgets('owner menu is a separate accessible 48px target at top right of photo', (tester) async {
    final semantics = tester.ensureSemantics();

    final h = _Harness();
    await h.pump(tester);
    final card = tester.getRect(find.byType(SellerListingCard));
    final menu = tester.getRect(find.byType(ListingActionsMenu));
    expect(menu.size, const Size.square(48));
    expect(menu.top - card.top, 8);
    expect(card.right - menu.right, 8);
    expect(tester.getSemantics(find.byTooltip('Manage Blue jacket')).getSemanticsData().tooltip, 'Manage Blue jacket');
    await tester.tap(find.byTooltip('Manage Blue jacket'));
    await tester.pumpAndSettle();
    expect(find.text('Edit listing'), findsOneWidget);
    expect(find.text('Delete listing'), findsOneWidget);
    expect(find.byType(ProductPage), findsNothing);
    await tester.tap(find.text('Edit listing'));
    await tester.pumpAndSettle();
    expect(h.visited, [AppRoutes.editListing]);
    semantics.dispose();
  });

  testWidgets('card deletion stays removed after refresh failure and shows refresh retry', (tester) async {
    final h = _Harness();
    await h.pump(tester);
    h.profileRepo.failRefresh = true;
    await _chooseDelete(tester);
    expect(find.byType(AlertDialog), findsNothing);
    expect(h.products.deletes, 1);
    expect(find.text('Listing deleted'), findsOneWidget);
    expect(find.byType(SellerListingCard), findsNothing);
    expect(find.text('Refresh again'), findsOneWidget);
    h.profileRepo.failRefresh = false;
    await tester.tap(find.text('Refresh again'));
    await tester.pumpAndSettle();
    expect(find.byType(SellerListingCard), findsNothing);
    expect(h.homeRepo.reads, 1);
  });

  testWidgets('deletion from own details returns to existing listings and rejects stale refresh', (tester) async {
    final h = _Harness();
    await h.pump(tester);
    await tester.tap(find.text('Blue jacket'));
    await tester.pumpAndSettle();
    expect(find.byType(ProductPage), findsOneWidget);
    await _chooseDelete(tester);
    expect(find.byType(ProductPage), findsNothing);
    expect(find.byType(ProfileListingsSection), findsOneWidget);
    expect(find.byType(SellerListingCard), findsNothing);
    expect(find.text('Listing deleted'), findsOneWidget);
    expect(h.products.deletes, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('deletion opened outside own profile navigates to own listings', (tester) async {
    final h = _Harness();
    await h.pump(tester);
    unawaited(h.nav.navigateTo(AppRoutes.product, arguments: _product));
    await tester.pumpAndSettle();
    await _chooseDelete(tester);
    expect(find.text('Destination ${AppRoutes.myListings}'), findsOneWidget);
    expect(find.byType(ProductPage), findsNothing);
  });

  testWidgets('403 refreshes a Product argument route and explains the refusal', (tester) async {
    final h = _Harness();
    h.products.respond = () async => Result.failure('Ignored', statusCode: 403, errorCode: 'LISTING_NOT_OWNER');
    await h.pump(tester);
    unawaited(h.nav.navigateTo(AppRoutes.product, arguments: _product));
    await tester.pumpAndSettle();
    h.products.current = Product.fromJson({..._product.toJson(), 'userId': 'someone-else'});
    await _chooseDelete(tester);
    expect(h.products.api.reads, 1);
    expect(h.profileRepo.reads, 2);
    expect(h.deleted.contains('listing'), isFalse);
    expect(find.text(DeleteListingOutcome.notOwner.message), findsOneWidget);
    expect(find.byTooltip('Manage Blue jacket'), findsNothing);
  });

  testWidgets('401 offers the existing sign-in route', (tester) async {
    final h = _Harness();
    h.products.respond = () async => Result.failure('Ignored', statusCode: 401);
    await h.pump(tester);
    await _chooseDelete(tester);
    expect(find.text(DeleteListingOutcome.unauthenticated.message), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
    expect(h.deleted.contains('listing'), isFalse);
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(h.visited, [AppRoutes.login]);
  });

  testWidgets('the single confirmation can be cancelled without deleting', (tester) async {
    final h = _Harness();
    await h.pump(tester);
    await _openConfirmation(tester);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('Delete this listing?'), findsOneWidget);
    expect(h.products.deletes, 0);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(h.products.deletes, 0);
    expect(find.byType(SellerListingCard), findsOneWidget);
  });

  testWidgets('dismissing the menu sends no request', (tester) async {
    final h = _Harness();
    await h.pump(tester);
    await tester.tap(find.byTooltip('Manage Blue jacket'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(h.products.deletes, 0);
    expect(find.byType(SellerListingCard), findsOneWidget);
  });

  testWidgets('a pending deletion disables the menu and a refusal keeps the listing visible', (tester) async {
    final h = _Harness();
    final response = Completer<Result<void>>();
    h.products.respond = () => response.future;
    await h.pump(tester);
    await _openConfirmation(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Delete listing'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(h.products.deletes, 1);
    expect(tester.widget<ListingActionsMenu>(find.byType(ListingActionsMenu)).busy, isTrue);
    expect(find.byType(AlertDialog), findsNothing);
    response.complete(Result.failure('Retained', statusCode: 409, errorCode: 'LISTING_HAS_SALES'));
    await tester.pumpAndSettle();
    expect(find.text(DeleteListingOutcome.hasSales.message), findsOneWidget);
    expect(find.byType(SellerListingCard), findsOneWidget);
    expect(h.deleted.contains('listing'), isFalse);
  });

  for (final sold in [true, false]) {
    testWidgets('no owner menu for ${sold ? 'sold listing' : 'another owner'}', (tester) async {
      final h = _Harness(sold: sold, uid: sold ? 'seller' : 'buyer');
      await h.pump(tester);
      expect(find.byType(ListingActionsMenu), findsNothing);
    });
  }

  testWidgets('owner cards and menus support large text on a narrow screen', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final h = _Harness();
    await h.pump(tester, textScale: 2.5);
    await _chooseDelete(tester);
    expect(h.products.deletes, 1);
    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
