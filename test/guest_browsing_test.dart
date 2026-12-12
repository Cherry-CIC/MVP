import 'package:cherry_mvp/core/config/app_images.dart';
import 'package:cherry_mvp/core/config/app_strings.dart';
import 'package:cherry_mvp/core/models/product.dart';
import 'package:cherry_mvp/core/models/user.dart';
import 'package:cherry_mvp/core/router/router.dart';
import 'package:cherry_mvp/core/services/network/api_service.dart';
import 'package:cherry_mvp/core/services/username_service.dart';
import 'package:cherry_mvp/core/utils/result.dart';
import 'package:cherry_mvp/features/charity_page/charity_model.dart';
import 'package:cherry_mvp/features/charity_page/charity_profile_repository.dart';
import 'package:cherry_mvp/features/home/home_repository.dart';
import 'package:cherry_mvp/features/login/login_page.dart';
import 'package:cherry_mvp/features/login/login_repository.dart';
import 'package:cherry_mvp/features/login/login_viewmodel.dart';
import 'package:cherry_mvp/features/products/product_card.dart';
import 'package:cherry_mvp/features/products/product_repository.dart';
import 'package:cherry_mvp/features/products/product_viewmodel.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_firebase_auth.dart';
import 'support/unexpected_api_service.dart';

class _Catalogue extends Fake implements ApiService {
  final requests = <String>[];

  @override
  Future<Result<T>> get<T>(String endpoint, {Map<String, dynamic>? queryParameters}) async {
    requests.add(endpoint);
    final item = _product.toJson()..['charityId'] = 'charity-1';
    return Result.success(
      {
            'success': true,
            'data': endpoint.contains('/product-1/')
                ? item
                : {
                    'products': [item],
                  },
            'meta': {'limit': 20, 'hasMore': false},
          }
          as T,
    );
  }
}

class _Login extends Fake implements LoginRepository {
  final TestFirebaseAuth auth;
  _Login(this.auth);
  String activeUid = 'buyer-1';
  @override
  Future<Result<UserCredentials?>> signInWithSocial(SocialLoginType type) async {
    auth.currentUser = TestUser(activeUid);
    return Result.success(UserCredentials(uid: 'buyer-1', email: 'alex@example.test'));
  }
}

class _Products extends ProductRepository {
  _Products() : super(const UnexpectedApiService());
  int likes = 0;
  bool available = true;
  VoidCallback? onFetch;
  @override
  Future<Result<Product>> fetchPublicProduct(String productId) async {
    expect(productId, _product.id);
    onFetch?.call();
    return available ? Result.success(_product) : Result.failure('Unavailable', statusCode: 404);
  }

  @override
  Future<Result<ProductLikeUpdate>> likeProduct(Product p) async {
    likes++;
    return Result.success(const ProductLikeUpdate(liked: true, likes: 1));
  }
}

void main() {
  test('guests use public listings and details until they sign in', () async {
    final api = _Catalogue();
    final auth = TestFirebaseAuth(null);
    final home = HomeRepository(
      api,
      currentUserIdProvider: () => auth.currentUser?.uid,
      guestBrowsingEnabled: true,
    );
    final products = ProductRepository(api, firebaseAuth: auth, guestBrowsingEnabled: true);
    final charities = CharityProfileRepository(api, firebaseAuth: auth, guestBrowsingEnabled: true);
    final charity = Charity(
      id: 'charity-1',
      name: 'Test charity',
      imageUrl: '',
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );
    expect((await home.fetchProducts()).value?.products.single.id, _product.id);
    expect((await products.fetchProduct(_product.id)).value?.name, _product.name);
    expect((await charities.fetchProducts(charity)).value?.products.single.id, _product.id);
    auth.currentUser = TestUser('buyer-1');
    await home.fetchProducts();
    await products.fetchProduct(_product.id);
    expect(api.requests, [
      '/api/products/public',
      '/api/products/public/product-1/with-details',
      '/api/products/public',
      '/api/products/with-details',
      '/api/products/product-1/with-details',
    ]);
  });

  test('guest like lists stay empty and writes are refused without any API calls', () async {
    final repo = ProductRepository(
      const UnexpectedApiService(),
      firebaseAuth: TestFirebaseAuth(null),
      guestBrowsingEnabled: true,
    );
    expect((await repo.fetchLikedProducts()).value, isEmpty);
    expect((await repo.fetchLikedCharities()).value, isEmpty);
    expect((await repo.likeProduct(_product)).isSuccess, isFalse);
  });
  test('direct protected routes ask guests to log in before reading arguments', () {
    for (final name in [
      AppRoutes.checkout,
      AppRoutes.donations,
      AppRoutes.likedItems,
      AppRoutes.editProfile,
      AppRoutes.chat,
    ]) {
      final route = AppRoutes.generateRoute(RouteSettings(name: name), isGuest: true);
      expect(route.settings.name, AppRoutes.login);
    }
  });
  final nav = NavigationProvider();
  late TestFirebaseAuth auth;
  late _Login loginRepo;
  late _Products productRepo;
  late ProductViewModel products;
  Future<void> openLogin(WidgetTester t) async {
    SharedPreferences.setMockInitialValues({});
    await UsernameService.cacheUsernameForUid(await SharedPreferences.getInstance(), 'buyer-1', 'alex');
    auth = TestFirebaseAuth(null);
    productRepo = _Products();
    products = ProductViewModel(
      productRepository: productRepo,
      navigator: nav,
      currentUserIdProvider: () => auth.currentUser?.uid,
    );
    loginRepo = _Login(auth);
    final login = LoginViewModel(loginRepository: loginRepo, navigator: nav);
    await t.pumpWidget(
      MultiProvider(
        providers: [
          Provider<NavigationProvider>.value(value: nav),
          Provider<FirebaseAuth>.value(value: auth),
          ChangeNotifierProvider.value(value: products),
          ChangeNotifierProvider.value(value: login),
        ],
        child: MaterialApp(
          navigatorKey: nav.navigatorKey,
          onGenerateRoute: AppRoutes.generateRoute,
          home: const Scaffold(
            body: SizedBox(width: 250, child: ProductCard(product: _product)),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('product-like-product-1')));
    await t.pumpAndSettle();
    expect(find.byType(LoginPage), findsOneWidget);
    expect(productRepo.likes, 0);
    expect(find.text('Log in or sign up to like this item.'), findsOneWidget);
  }

  testWidgets('one guest like is saved on the original screen after login', (t) async {
    await openLogin(t);
    await t.tap(find.text(AppStrings.continueWithGoogle));
    await t.pumpAndSettle();
    expect(find.byType(ProductCard), findsOneWidget);
    expect(products.isProductLiked(_product.id), isTrue);
    expect(productRepo.likes, 1);
  });
  testWidgets('a like already saved by the buyer stays liked', (t) async {
    await openLogin(t);
    productRepo.onFetch = () => products.cacheLikedProducts([_product]);
    await t.tap(find.text(AppStrings.continueWithGoogle));
    await t.pumpAndSettle();
    expect(products.isProductLiked(_product.id), isTrue);
    expect(productRepo.likes, 0);
  });
  testWidgets('a different account at login completion never receives the pending like', (t) async {
    await openLogin(t);
    loginRepo.activeUid = 'buyer-2';
    await t.tap(find.text(AppStrings.continueWithGoogle));
    await t.pumpAndSettle();
    expect(find.byType(ProductCard), findsOneWidget);
    expect(productRepo.likes, 0);
  });
  testWidgets('an account change during the availability check discards the like', (t) async {
    await openLogin(t);
    productRepo.onFetch = () => auth.currentUser = TestUser('buyer-2');
    await t.tap(find.text(AppStrings.continueWithGoogle));
    await t.pumpAndSettle();
    expect(productRepo.likes, 0);
  });
  testWidgets('cancelling discards the like, even if the buyer logs in later', (t) async {
    await openLogin(t);
    final cancel = find.text('Continue browsing');
    await t.ensureVisible(cancel);
    await t.tap(cancel);
    await t.pumpAndSettle();
    nav.navigateTo(AppRoutes.login);
    await t.pumpAndSettle();
    await t.tap(find.text(AppStrings.continueWithGoogle));
    await t.pumpAndSettle();
    expect(find.byType(ProductCard), findsOneWidget);
    expect(productRepo.likes, 0);
  });
  testWidgets('an unavailable listing is not liked after login', (t) async {
    await openLogin(t);
    productRepo.available = false;
    await t.tap(find.text(AppStrings.continueWithGoogle));
    await t.pumpAndSettle();
    expect(find.text('This listing is no longer available.'), findsOneWidget);
    expect(productRepo.likes, 0);
  });
}

const _product = Product(
  id: 'product-1',
  userId: 'seller-1',
  name: 'Jumper',
  description: 'Blue jumper',
  quality: 'Good',
  productImages: [AppImages.product1],
  donation: 20,
  price: 20,
  securityFee: 2,
  likes: 0,
  number: 1,
  size: 'M',
  postageSizeId: 'small',
);
