import 'dart:async';
import 'package:cherry_mvp/features/products/product_repository.dart';
import 'package:cherry_mvp/features/products/product_viewmodel.dart';
import 'package:cherry_mvp/core/config/app_strings.dart';
import 'package:cherry_mvp/core/models/category.dart';
import 'package:cherry_mvp/core/models/product.dart';
import 'package:cherry_mvp/features/checkout/widgets/basket_list_item.dart';
import 'package:cherry_mvp/features/products/widgets/product_information.dart';
import 'package:cherry_mvp/core/router/nav_provider.dart';
import 'package:cherry_mvp/core/utils/result.dart';
import 'package:cherry_mvp/features/categories/category_picker.dart';
import 'package:cherry_mvp/features/categories/category_repository.dart';
import 'package:cherry_mvp/features/categories/category_view_model.dart';
import 'package:cherry_mvp/features/categories/item_details.dart';
import 'package:cherry_mvp/features/categories/item_fields.dart';
import 'package:cherry_mvp/features/categories/listing_choice.dart';
import 'package:cherry_mvp/features/categories/sizes.dart';
import 'package:cherry_mvp/features/charity_page/charity_model.dart';
import 'package:cherry_mvp/features/charity_page/charity_repository.dart';
import 'package:cherry_mvp/features/charity_page/charity_viewmodel.dart';
import 'package:cherry_mvp/features/donation/donation_repository.dart';
import 'package:cherry_mvp/features/donation/donation_view_model.dart';
import 'package:cherry_mvp/features/donation/models/donation_model.dart';
import 'package:cherry_mvp/features/donation/models/postage_size_info.dart';
import 'package:cherry_mvp/features/donation/widgets/donation_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

Category _category(String name) =>
    Category(id: name.toLowerCase(), name: name, imageUrl: '', createdAt: DateTime(2025), updatedAt: DateTime(2025));

class _Products extends Fake implements ProductRepository {}

class _Repository implements ICategoryRepository, ICharityRepository, IDonationRepository {
  final requests = <DonationRequest>[];
  @override
  Future<Result<List<Category>>> fetchCategories() async => Result.success([
    for (final n in [
      'Women',
      'Books',
      'Board Games',
      'Vinyl & Disk',
      'Film & games',
      'Bric-a-brac',
      'Designer',
      'Electronics',
    ])
      _category(n),
  ]);
  @override
  Future<Result<List<Charity>>> fetchCharities() async => Result.success([]);
  @override
  Future<Result<List<PostageSizeInfo>>> fetchPostageSizes() async => Result.success([]);
  @override
  Future<Result<DonationResponse>> submitDonation(DonationRequest request) {
    requests.add(request);
    return Completer<Result<DonationResponse>>().future;
  }
}

Future<_Repository> _pump(WidgetTester tester, {bool dark = false, double scale = 1, Widget? child}) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final repo = _Repository();
  final nav = NavigationProvider();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider.value(value: nav),
        ChangeNotifierProvider(
          create: (_) => ProductViewModel(productRepository: _Products(), navigator: nav),
        ),
        ChangeNotifierProvider(
          create: (_) => DonationViewModel(donationRepository: repo, navigator: nav),
        ),
        ChangeNotifierProvider(
          create: (_) => CategoryViewModel(categoryRepository: repo, navigator: nav),
        ),
        ChangeNotifierProvider(
          create: (_) => CharityViewModel(charityRepository: repo, navigator: nav),
        ),
      ],
      child: MaterialApp(
        theme: dark ? ThemeData.dark() : ThemeData.light(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home:
            child ??
            Scaffold(
              body: SingleChildScrollView(
                child: DonationForm(
                  useCatalogue: true,
                  selectedImages: [XFile('photo.jpg')],
                  photos: const Text('Photo picker'),
                  initialCharity: dummyCharities.first,
                ),
              ),
            ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

Future<void> _tap(WidgetTester tester, String label) async {
  final target = label == 'Category'
      ? find.ancestor(of: find.text(label), matching: find.byType(InkWell)).first
      : find.text(label).last;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  for (final item in [
    ('Women', 'socks', 'Everyday socks', 'Brand new items only'),
    ('Bric-a-brac', 'stationery', 'Bookmarks', 'What can I list here?'),
    ('Board Games', 'toys', 'Dolls', 'Non-electronic toys only'),
    ('Board Games', 'tabletop', 'Puzzles', 'Every piece matters'),
    ('Vinyl & Disk', 'music', 'CDs', 'Ready to play'),
    ('Film & games', 'film-and-tv', 'DVDs', 'Ready to play'),
  ]) {
    testWidgets('${item.$3} has one scrollable warning and Go back leaves it unselected', (tester) async {
      await _pump(
        tester,
        dark: true,
        scale: 1.5,
        child: CategoryPicker(selling: true, start: ListingChoice(_category(item.$1), item.$2)),
      );
      await _tap(tester, item.$3);
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.text(item.$4), findsOneWidget);
      final accept = tester.widget<FilledButton>(find.byType(FilledButton));
      expect(accept.onPressed == null, item.$1 == 'Film & games');
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await _tap(tester, 'Go back');
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text(item.$3), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('Give sends a book with no size question and keeps its parcel, price and author', (tester) async {
    final repo = await _pump(tester);
    expect(find.text('Photo picker'), findsNothing);
    await _tap(tester, 'Category');
    expect(find.text('Electronics'), findsNothing);
    expect(find.text('Designer'), findsNothing);
    await _tap(tester, 'Books');
    await _tap(tester, 'Fiction');
    await tester.enterText(find.byType(TextField), 'sci-fi');
    await tester.pumpAndSettle();
    await _tap(tester, 'Science fiction');
    expect(find.text('Size on the label'), findsNothing);
    expect(find.text('Photo picker'), findsOneWidget);
    final state = tester.state<DonationFormState>(find.byType(DonationForm));
    state.selectedPostageSize = PostageSizeInfo(
      id: 'parcel',
      size: PostageSize.small,
      type: 'inpost',
      description: 'Small',
      weight: 500,
    );
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'A novel');
    await tester.enterText(fields.at(2), '4.50');
    await tester.enterText(fields.at(3), 'A Writer');
    await tester.enterText(fields.at(4), 'Paperback');
    await _tap(tester, 'Condition');
    await _tap(tester, 'Good');
    final submit = find.widgetWithText(FilledButton, AppStrings.submitDonation);
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pump();
    final request = repo.requests.single;
    expect(request.subcategoryId, 'fiction/science-fiction');
    expect(request.categoryId, 'books');
    expect(request.size, 'One Size');
    expect(request.postageSizeId, 'parcel');
    expect(request.description, contains('Author or contributor: A Writer'));
    expect(request.price, 4.5);
    expect(request.donation, request.price);
    expect(request.categoryConfirmation, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a used dress cannot become socks without explicit confirmation and fresh proof', (tester) async {
    await _pump(tester);
    await _tap(tester, 'Category');
    await _tap(tester, 'Women');
    await tester.enterText(find.byType(TextField), 'dresses');
    await tester.pumpAndSettle();
    await _tap(tester, 'Dresses');
    await _tap(tester, 'Midi');
    await _tap(tester, 'Condition');
    await _tap(tester, 'Good');
    await _tap(tester, 'Size on the label');
    await _tap(tester, 'UK 4 (XXS)');
    final form = tester.state<DonationFormState>(find.byType(DonationForm));
    expect(form.selectedSize, 'UK 4');
    await _tap(tester, 'Women › Dresses › Midi');
    await _tap(tester, 'Women');
    await tester.enterText(find.byType(TextField).last, 'socks');
    await tester.pumpAndSettle();
    await _tap(tester, 'Socks & hosiery');
    await _tap(tester, 'Everyday socks');
    expect(form.selectedQuality, 'GOOD');
    expect(find.textContaining('we’re sure you understand'), findsOneWidget);
    await _tap(tester, 'I confirm this is brand new');
    expect(form.selectedQuality, 'NEW');
    expect(form.selectedSize, isEmpty);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('My photos show the original tags or sealed packaging.'), findsOneWidget);
  });

  for (final pair in [
    ('underwear/bras', 'Band and cup', '34', 'DD', 'UK 34DD'),
    ('jeans/skinny', 'Waist and leg', '30', '32', 'W30 L32'),
    ('socks/everyday', 'Another labelled size', '4', '7', 'UK adult 4 to 7'),
  ]) {
    testWidgets('the size picker preserves ${pair.$2}', (tester) async {
      final item = ItemDetails(ListingChoice(_category('Women'), pair.$1));
      await _pump(
        tester,
        child: Scaffold(
          body: SingleChildScrollView(
            child: StatefulBuilder(
              builder: (_, refresh) =>
                  ItemFields(item: item, onChanged: () => refresh(() {}), photos: 1, notes: () => ''),
            ),
          ),
        ),
      );
      await _tap(tester, 'Size on the label');
      await _tap(tester, pair.$2);
      await tester.enterText(find.byType(TextFormField).first, pair.$3);
      await tester.enterText(find.byType(TextFormField).last, pair.$4);
      await _tap(tester, 'Use printed size');
      expect(item.size, pair.$5);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('shoe ranges compare both fractional endpoints and preserve the label', (tester) async {
    final shoes = ListingChoice(_category('Women'), 'footwear/trainers');
    String? selected;
    await _pump(
      tester,
      child: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async => selected = await pickSize(context, shoes),
            child: const Text('Choose size'),
          ),
        ),
      ),
    );
    await _tap(tester, 'Choose size');
    await _tap(tester, 'Another labelled size');
    for (final ends in [('7½', '6'), ('7.5', '6'), ('8', '7½')]) {
      await tester.enterText(find.byType(TextFormField).first, ends.$1);
      await tester.enterText(find.byType(TextFormField).last, ends.$2);
      await _tap(tester, 'Use printed size');
      expect(find.text('Check the size range'), findsOneWidget);
      expect(selected, isNull);
    }
    await tester.enterText(find.byType(TextFormField).first, '6½');
    await _tap(tester, 'Use printed size');
    expect(selected, 'UK adult 6½ to 7½');
  });

  testWidgets('the full basket size wraps on a narrow screen with enlarged text', (tester) async {
    const label = 'UK 8 to 10 / EU 36 to 38 / US 4 to 6';
    final product = Product(
      id: 'dress',
      name: 'Summer dress',
      description: '',
      quality: 'GOOD',
      productImages: const [],
      donation: 4,
      price: 4,
      securityFee: 1,
      likes: 0,
      number: 1,
      size: label,
      postageSizeId: 'parcel',
      subcategoryId: 'dresses/midi',
    );
    for (final scale in [1.0, 2.0]) {
      await _pump(
        tester,
        scale: scale,
        child: Scaffold(
          body: SizedBox(
            width: 320,
            child: ListView(children: [BasketListItem(product: product)]),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final size = tester.renderObject<RenderParagraph>(find.text(label));
      expect(size.didExceedMaxLines, isFalse, reason: 'Size truncated at text scale $scale');
      final logo = find.byKey(const ValueKey('basket-charity-logo-dress'));
      expect(tester.getBottomLeft(find.text(label)).dy, lessThanOrEqualTo(tester.getTopLeft(logo).dy));
    }
  });

  for (final dark in [true, false]) {
    testWidgets('basket and listing hide non-fit sizes and mark bundles (dark = $dark)', (tester) async {
      for (final path in ['fiction/science-fiction', 'bundles/books', 'bundles/textiles']) {
        final p = Product(
          id: '1',
          name: 'Two items',
          description: 'Two items',
          quality: path.endsWith('textiles') ? 'TEXTILES' : 'GOOD',
          productImages: const [],
          donation: 4,
          price: 4,
          securityFee: 1,
          likes: 0,
          number: 1,
          size: 'One Size',
          postageSizeId: 'parcel',
          subcategoryId: path,
        );
        await _pump(
          tester,
          dark: dark,
          child: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  BasketListItem(product: p),
                  ProductInformation(product: p),
                ],
              ),
            ),
          ),
        );
        expect(find.text('One Size'), findsNothing);
        expect(find.text('Bundle'), path.startsWith('bundles/') ? findsNWidgets(2) : findsNothing);
        expect(tester.takeException(), isNull);
      }
    });
  }

  testWidgets('No size label reveals only measurements for the garment', (tester) async {
    final item = ItemDetails(ListingChoice(_category('Women'), 'jeans/skinny'));
    await _pump(
      tester,
      scale: 1.5,
      child: Scaffold(
        body: SingleChildScrollView(
          child: StatefulBuilder(
            builder: (_, refresh) =>
                ItemFields(item: item, onChanged: () => refresh(() {}), photos: 1, notes: () => ''),
          ),
        ),
      ),
    );
    await _tap(tester, 'Size on the label');
    await _tap(tester, 'No size label');
    expect(find.text('Waist (cm)'), findsOneWidget);
    expect(find.text('Inside leg (cm)'), findsOneWidget);
    expect(find.text('Chest width laid flat (cm)'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
