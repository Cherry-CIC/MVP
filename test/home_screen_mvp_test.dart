import 'package:cherry_mvp/core/config/app_images.dart';
import 'package:cherry_mvp/core/config/feature_flags.dart';
import 'package:cherry_mvp/core/config/app_strings.dart';
import 'package:cherry_mvp/core/models/category.dart';
import 'package:cherry_mvp/core/models/product.dart';
import 'package:cherry_mvp/core/router/nav_provider.dart';
import 'package:cherry_mvp/core/utils/result.dart';
import 'package:cherry_mvp/features/categories/category_repository.dart';
import 'package:cherry_mvp/features/categories/category_view_model.dart';
import 'package:cherry_mvp/features/home/home_repository.dart';
import 'package:cherry_mvp/features/home/home_viewmodel.dart';
import 'package:cherry_mvp/features/home/widgets/discover_button.dart';
import 'package:cherry_mvp/features/home/widgets/home_screen.dart';
import 'package:cherry_mvp/features/products/product_repository.dart';
import 'package:cherry_mvp/features/products/product_viewmodel.dart';
import 'package:cherry_mvp/features/search/widgets/search.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/unexpected_api_service.dart';

class _HomeRepositoryStub implements IHomeRepository {
  _HomeRepositoryStub(this.result, {this.onFetch});

  final Result<ProductPage> result;
  final Result<ProductPage> Function(String? categoryId)? onFetch;
  final requestedCategoryIds = <String?>[];

  @override
  Future<Result<ProductPage>> fetchProducts({
    int limit = 20,
    String? cursor,
    String? search,
    String? categoryId,
  }) async {
    requestedCategoryIds.add(categoryId);
    return onFetch?.call(categoryId) ?? result;
  }
}

class _CategoryRepositoryStub implements ICategoryRepository {
  _CategoryRepositoryStub(this.categories);

  final List<Category> categories;

  @override
  Future<Result<List<Category>>> fetchCategories() async {
    return Result.success(categories);
  }
}

class _ProductRepositoryStub extends ProductRepository {
  _ProductRepositoryStub(this.likedProducts) : super(const UnexpectedApiService());

  final List<Product> likedProducts;

  @override
  Future<Result<List<Product>>> fetchLikedProducts({LikedProductsPageListener? onConfirmedPage}) async {
    return Result.success(likedProducts);
  }
}

Future<({ProductViewModel productViewModel, _HomeRepositoryStub homeRepository})> _pumpHomeScreen(
  WidgetTester tester, {
  List<Product> products = const [],
  List<Product> likedProducts = const [],
  List<Category> categories = const [],
  Result<ProductPage>? fetchResult,
  Result<ProductPage> Function(String? categoryId)? onFetch,
  EdgeInsets mediaPadding = EdgeInsets.zero,
  VoidCallback? onOpenDiscover,
}) async {
  final navigator = NavigationProvider();
  final result =
      fetchResult ??
      Result.success(
        ProductPage(
          products: products,
          limit: 20,
          nextCursor: null,
          hasMore: false,
        ),
      );
  final homeRepository = _HomeRepositoryStub(result, onFetch: onFetch);
  final productViewModel = ProductViewModel(
    productRepository: _ProductRepositoryStub(likedProducts),
    navigator: navigator,
  );

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<NavigationProvider>.value(value: navigator),
        ChangeNotifierProvider<HomeViewModel>(
          create: (_) => HomeViewModel(homeRepository: homeRepository),
        ),
        ChangeNotifierProvider<CategoryViewModel>(
          create: (_) => CategoryViewModel(
            categoryRepository: _CategoryRepositoryStub(categories),
            navigator: navigator,
          ),
        ),
        ChangeNotifierProvider<ProductViewModel>.value(
          value: productViewModel,
        ),
      ],
      child: MaterialApp(
        home: MediaQuery(
          data: MediaQueryData.fromView(tester.view).copyWith(
            padding: mediaPadding,
          ),
          child: HomeScreen(onOpenDiscover: onOpenDiscover),
        ),
      ),
    ),
  );

  return (productViewModel: productViewModel, homeRepository: homeRepository);
}

Category _category(String id, String name) => Category(
  id: id,
  name: name,
  imageUrl: '',
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

Product _product(int index) {
  return Product(
    id: 'mvp-product-$index',
    name: 'MVP item $index',
    description: 'Test product',
    quality: 'Good',
    productImages: const [AppImages.product1],
    donation: 6,
    price: 7,
    securityFee: 1,
    likes: 0,
    number: index,
    size: 'M',
    postageSizeId: 'small',
  );
}

void main() {
  if (FeatureFlags.listingCategories) {
    testWidgets('Home filters stay fixed, keep edits local until applied and reset in place', (tester) async {
      await _pumpHomeScreen(
        tester,
        categories: [
          _category('books', 'Books'),
          for (var i = 0; i < 12; i++) _category('cat$i', 'Department $i'),
        ],
      );
      await tester.pumpAndSettle();
      final icon = find.byIcon(Icons.tune);
      final position = tester.getCenter(icon);
      await tester.drag(find.text('All'), const Offset(-350, 0));
      await tester.pumpAndSettle();
      expect(tester.getCenter(icon), position);
      await tester.tap(icon);
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.text('All sizes'), findsOneWidget);
      expect(find.byType(TextFormField), findsNothing);
      await tester.tap(find.text('Good'));
      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Filters'), findsOneWidget);

      await tester.tap(icon);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Good'));
      final range = find.byType(RangeSlider);
      expect(find.text('Any price'), findsOneWidget);
      await tester.dragFrom(tester.getTopLeft(range) + const Offset(24, 24), const Offset(150, 0));
      await tester.pumpAndSettle();
      expect(find.textContaining('From £'), findsOneWidget);
      await tester.dragFrom(tester.getTopRight(range) + const Offset(-24, 24), const Offset(-150, 0));
      await tester.pumpAndSettle();
      expect(find.textContaining(' – £'), findsOneWidget);
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(find.byType(SearchPage), findsNothing);
      expect(find.byTooltip('Filters (2 active)'), findsOneWidget);
      expect(find.text('No items match your filters.'), findsOneWidget);
      await tester.tap(find.text('Reset filters'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Filters'), findsOneWidget);
    });

    testWidgets('Home size dropdown and price range persist on smaller screens', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await _pumpHomeScreen(tester, categories: [_category('women', 'Women')]);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Women'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.tune));
      await tester.pumpAndSettle();
      await tester.tap(find.text('All sizes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('UK 4 (XXS)').last);
      await tester.pumpAndSettle();
      final slider = find.byType(RangeSlider);
      tester.widget<RangeSlider>(slider).onChanged!(const RangeValues(6, 53));
      await tester.pumpAndSettle();
      expect(find.text('£6 – £65'), findsOneWidget);
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      final model = tester.element(find.byType(HomeScreen)).read<HomeViewModel>();
      expect(model.homeFilters.size, 'UK 4');
      expect(model.homeFilters.minimum, 6);
      expect(model.homeFilters.maximum, 65);
      await tester.tap(find.byIcon(Icons.tune));
      await tester.pumpAndSettle();
      expect(find.text('UK 4 (XXS)'), findsOneWidget);
      expect(tester.widget<RangeSlider>(slider).values, const RangeValues(6, 53));
      final max = tester.widget<RangeSlider>(slider).max;
      tester.widget<RangeSlider>(slider).onChanged!(RangeValues(0, max));
      await tester.pumpAndSettle();
      expect(find.text('Any price'), findsOneWidget);
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(model.homeFilters.minimum, isNull);
      expect(model.homeFilters.maximum, isNull);
      expect(model.homeFilters.size, 'UK 4');
    });

    testWidgets('Books has no Home size field and resetting filters retains the category', (tester) async {
      final result = await _pumpHomeScreen(tester, categories: [_category('books', 'Books')]);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Books'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.tune));
      await tester.pumpAndSettle();
      expect(find.text('Exact printed size'), findsNothing);
      expect(find.text('Size'), findsNothing);
      await tester.tap(find.text('Good'));
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.tune));
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.text('Reset filters')));
      await tester.pumpAndSettle();
      expect(result.homeRepository.requestedCategoryIds.last, 'books');
      expect(find.byTooltip('Filters'), findsOneWidget);
    });
  }

  testWidgets('HomeScreen shows the slimmer global search bar', (tester) async {
    await _pumpHomeScreen(tester);

    expect(find.text('Find something special...'), findsOneWidget);
    expect(find.byIcon(Icons.search), findsOneWidget);
  });

  testWidgets(
    'HomeScreen keeps the search bar and discover tile cleanly below the top safe area',
    (tester) async {
      await _pumpHomeScreen(
        tester,
        mediaPadding: const EdgeInsets.only(top: 32),
      );

      final searchTop = tester.getTopLeft(find.byType(Search)).dy;
      final searchBottom = tester.getBottomLeft(find.byType(Search)).dy;
      final discoverTop = tester.getTopLeft(find.byType(DiscoverButton)).dy;

      expect(searchTop, 36);
      expect(discoverTop, greaterThan(searchBottom));
    },
  );

  testWidgets('HomeScreen shows category pills below search without Charities and filters Home items', (tester) async {
    final women = _category('women', 'Women');
    final men = _category('men', 'Men');
    final allProduct = _product(1);
    final womenProduct = _product(2);

    final pumped = await _pumpHomeScreen(
      tester,
      categories: [women, men],
      onFetch: (categoryId) {
        if (categoryId == 'women') {
          return Result.success(
            ProductPage(products: [womenProduct], limit: 20, nextCursor: null, hasMore: false),
          );
        }
        if (categoryId == 'men') {
          return Result.success(
            const ProductPage(products: [], limit: 20, nextCursor: null, hasMore: false),
          );
        }
        return Result.success(
          ProductPage(products: [allProduct], limit: 20, nextCursor: null, hasMore: false),
        );
      },
    );
    await tester.pumpAndSettle();

    expect(find.text('All'), findsOneWidget);
    expect(find.text('Women'), findsOneWidget);
    expect(find.text('Men'), findsOneWidget);
    expect(find.text('Charities'), findsNothing);
    expect(find.text('MVP item 1'), findsOneWidget);

    await tester.tap(find.text('Women'));
    await tester.pumpAndSettle();

    expect(pumped.homeRepository.requestedCategoryIds.last, 'women');
    expect(find.text('MVP item 2'), findsOneWidget);
    expect(find.text('MVP item 1'), findsNothing);

    await tester.tap(find.text('Men'));
    await tester.pumpAndSettle();

    if (FeatureFlags.listingCategories) {
      expect(find.textContaining('Nothing available here at the moment.'), findsOneWidget);
      expect(find.text('List an item'), findsOneWidget);
    } else {
      expect(find.text('No items in Men yet'), findsOneWidget);
    }
    await tester.tap(find.text('Show all items'));
    await tester.pumpAndSettle();

    expect(pumped.homeRepository.requestedCategoryIds.last, isNull);
    expect(find.text('MVP item 1'), findsOneWidget);
  });

  testWidgets('HomeScreen hides search bar and category pills when scrolling down and reveals them on scroll up', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pumpHomeScreen(
      tester,
      categories: [_category('women', 'Women'), _category('men', 'Men')],
      products: List.generate(12, (index) => _product(index + 1)),
    );
    await tester.pumpAndSettle();

    expect(find.byType(Search), findsOneWidget);
    expect(find.text('Women'), findsOneWidget);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
    await tester.pumpAndSettle();

    expect(find.byType(Search), findsNothing);
    expect(find.text('Women'), findsNothing);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, 250));
    await tester.pumpAndSettle();

    expect(find.byType(Search), findsOneWidget);
    expect(find.text('Women'), findsOneWidget);
  });

  testWidgets('scrolling horizontal category pills does not trigger vertical feed pagination', (tester) async {
    final categories = [
      for (final name in ['Women', 'Men', 'Children', 'Accessories', 'Unisex', 'Designer', 'Books', 'Board Games'])
        _category(name.toLowerCase(), name),
    ];
    final pumped = await _pumpHomeScreen(
      tester,
      categories: categories,
      fetchResult: Result.success(
        ProductPage(
          products: List.generate(4, (index) => _product(index + 1)),
          limit: 20,
          nextCursor: 'cursor-2',
          hasMore: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final initialRequests = pumped.homeRepository.requestedCategoryIds.length;

    await tester.drag(find.byType(SingleChildScrollView), const Offset(-200, 0));
    await tester.pumpAndSettle();

    expect(pumped.homeRepository.requestedCategoryIds.length, initialRequests);
  });

  testWidgets('HomeScreen hides charity advert placeholders for the MVP', (tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pumpHomeScreen(
      tester,
      products: List.generate(6, (index) => _product(index + 1)),
    );
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.text('MVP item 1'), findsOneWidget);
    expect(find.text(AppStrings.adText), findsNothing);
  });

  testWidgets('HomeScreen shows product load errors on fetch failure', (tester) async {
    await _pumpHomeScreen(
      tester,
      fetchResult: Result.failure('technical failure'),
    );
    await tester.pump();

    expect(find.text(AppStrings.failedToLoadProducts), findsOneWidget);
    expect(find.text('technical failure'), findsOneWidget);
    expect(find.text(AppStrings.noProductsAvailable), findsNothing);
  });

  testWidgets('an empty Home can be pulled down to refresh', (tester) async {
    final pumped = await _pumpHomeScreen(tester);
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.noProductsAvailable), findsOneWidget);
    final requestsBefore = pumped.homeRepository.requestedCategoryIds.length;

    await tester.fling(find.byType(CustomScrollView), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();

    expect(pumped.homeRepository.requestedCategoryIds.length, requestsBefore + 1);
  });

  testWidgets('a failed Home can be pulled down to refresh', (tester) async {
    final pumped = await _pumpHomeScreen(
      tester,
      fetchResult: Result.failure('technical failure'),
    );
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.failedToLoadProducts), findsOneWidget);
    final requestsBefore = pumped.homeRepository.requestedCategoryIds.length;

    await tester.fling(find.byType(CustomScrollView), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();

    expect(pumped.homeRepository.requestedCategoryIds.length, requestsBefore + 1);
  });

  testWidgets('HomeScreen restores liked hearts from the API', (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final product = _product(1);
    final pumped = await _pumpHomeScreen(
      tester,
      products: [product],
      likedProducts: [product],
    );
    await tester.pumpAndSettle();

    expect(pumped.productViewModel.isProductLiked(product.id), isTrue);
  });
}
