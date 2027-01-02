import 'package:cherry_mvp/core/config/feature_flags.dart';
import 'package:cherry_mvp/core/models/faqs_model.dart';
import 'package:cherry_mvp/core/models/model.dart';
import 'package:cherry_mvp/core/services/network/api_endpoints.dart';
import 'package:cherry_mvp/core/services/network/api_service.dart';
import 'package:cherry_mvp/core/utils/result.dart';
import 'package:cherry_mvp/features/categories/catalogue.dart';
import 'package:cherry_mvp/features/categories/catalogue_filter.dart';
import 'package:cherry_mvp/features/categories/category_picker.dart';
import 'package:cherry_mvp/features/categories/item_details.dart';
import 'package:cherry_mvp/features/categories/listing_choice.dart';
import 'package:cherry_mvp/features/categories/sizes.dart';
import 'package:cherry_mvp/features/donation/models/donation_model.dart';
import 'package:cherry_mvp/features/home/home_repository.dart';
import 'package:cherry_mvp/features/home/home_viewmodel.dart';
import 'package:cherry_mvp/features/products/edit_listing/edit_listing_draft.dart';
import 'package:cherry_mvp/features/products/listing_details.dart';
import 'package:flutter_test/flutter_test.dart';

Category parent(String name) =>
    Category(id: 'parent-id', name: name, imageUrl: '', createdAt: DateTime(2025), updatedAt: DateTime(2025));
ListingChoice choice(String root, String id) => ListingChoice(parent(root), id);
Product product({String? path, String description = 'Original', String size = 'Small', String quality = 'GOOD'}) =>
    Product(
      id: 'listing',
      name: 'Cotton top',
      description: description,
      categoryId: 'parent-id',
      userId: 'seller',
      charityId: 'cause',
      subcategoryId: path,
      quality: quality,
      productImages: const ['https://example.org/top.jpg'],
      donation: 3,
      price: 3,
      securityFee: 1,
      likes: 0,
      number: 1,
      size: size,
      postageSizeId: 'parcel-id',
      status: 'active',
    );

class _Pages implements ApiService {
  final pages = <List<Product>>[];
  final params = <Map<String, dynamic>>[];
  final endpoints = <String>[];
  @override
  Future<Result<T>> get<T>(String endpoint, {Map<String, dynamic>? queryParameters}) async {
    params.add(queryParameters!);
    endpoints.add(endpoint);
    final products = pages.removeAt(0);
    return Result.success(
      {
            'success': true,
            'data': {
              'products': [for (final product in products) product.toJson()],
            },
            'meta': {
              'limit': 20,
              'hasMore': pages.isNotEmpty,
              'nextCursor': pages.isEmpty ? null : 'page-${pages.length}',
            },
          }
          as T,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('Home size options follow the department and avoid duplicate dropdown entries', () {
    expect(homeSizeOptions(null), containsAll(['M', 'UK 8', oneSize]));
    expect(homeSizeOptions(choice('Women', '')), contains('UK 4'));
    expect(homeSizeOptions(choice('Men', '')), contains('W32'));
    expect(homeSizeOptions(choice('Children', '')), contains('3 to 6 months'));
    for (final name in ['Books', 'Board Games', 'Music', 'Bric-a-brac', 'Film & games']) {
      expect(homeSizeOptions(choice(name, '')), isEmpty);
    }
    for (final name in catalogue.keys) {
      final options = homeSizeOptions(choice(name, ''));
      expect(options.toSet(), hasLength(options.length));
    }
  });

  test('game labels distinguish physical games from video games without changing listing rules', () {
    final puzzle = choice('Board Games', 'tabletop/puzzles');
    final video = choice('Film & games', 'video-games/pc');
    expect(choice('Toys & games', '').label, 'Toys & Board Games');
    expect(puzzle.breadcrumb, startsWith('Toys & Board Games › '));
    expect(video.breadcrumb, startsWith('Films & Video Games › '));
    expect(puzzle.confirmation, 'complete');
    expect(video.confirmation, 'working-video');
  });

  test('ten departments, 49 subjects, eleven individual bric-a-brac types and no generic other', () {
    expect(catalogue, hasLength(10));
    expect(catalogue['books']!['fiction']!.split(' '), hasLength(19));
    expect(catalogue['books']!['non-fiction']!.split(' '), hasLength(30));
    expect(catalogue['bric-a-brac']!.values.join(' ').split(' '), hasLength(12));
    for (final root in catalogue.entries) {
      for (final group in root.value.entries) {
        final types = group.value.split(' ');
        expect(types.toSet(), hasLength(types.length));
        for (final type in types) {
          final item = choice(root.key, '${group.key}/$type');
          expect(item.approved, isTrue, reason: item.breadcrumb);
          expect(item.label, isNotEmpty);
          expect(type, isNot('other'));
          expect(item.conditions, isNotEmpty);
          expect(warningFor(item) != null, item.confirmation != null);
          if (item.newOnly) expect(item.conditions, ['NEW']);
          if (item.bundle) expect(item.fitted, isFalse);
        }
      }
    }
    expect(choice('Bric-a-brac', 'home-decor/electronics').approved, isFalse);
    expect(choice('Children', 'baby/dummies').approved, isFalse);
    expect(choice('Designer', 'tops/t-shirts').approved, isFalse);
    expect(choice('Men', 'dresses/midi').approved, isFalse);
  });

  for (final example in [
    ('Women', 'tops/bodysuits', 'new-only'),
    ('Women', 'underwear/nursing-bras', 'new-only'),
    ('Men', 'underwear/boxers', 'new-only'),
    ('Children', 'underwear/pants', 'new-only'),
    ('Unisex', 'socks/everyday', 'new-only'),
    ('Children', 'swimwear/shorts', 'new-only'),
    ('Women', 'bundles/new-only', 'new-only'),
    ('Bric-a-brac', 'home-decor/vases', 'bric-a-brac'),
    ('Board Games', 'toys/dolls', 'non-electronic'),
    ('Toys & games', 'tabletop/puzzles', 'complete'),
    ('Vinyl & Disk', 'music/cds', 'working-audio'),
    ('Film & games', 'video-games/pc', 'working-video'),
    ('Children', 'baby/bodysuits', null),
    ('Women', 'swimwear/sarongs', null),
    ('Women', 'swimwear/cover-ups', null),
  ]) {
    test('${example.$1} > ${example.$2} applies the correct restriction', () {
      final item = choice(example.$1, example.$2);
      expect(item.approved, isTrue);
      expect(item.confirmation, example.$3);
    });
  }
  test('the selling FAQ follows the catalogue release', () {
    final questions = dummyFaqData.expand((c) => c.entries).map((entry) => entry.question);
    expect(questions.contains('What items can’t I sell?'), FeatureFlags.listingCategories);
  });

  test('legacy sizes and parent-only payloads survive a title-only edit unchanged', () {
    for (final size in ['XS', 'Small', 'Medium', 'Large', 'XL', 'XXL', 'One Size']) {
      final json = product(size: size).toJson();
      expect(json.containsKey('subcategoryId'), isFalse);
      final p = Product.fromJson(json);
      final draft = EditListingDraft.fromProduct(p).copyWith(name: 'New title');
      expect(draft.size, size);
      expect(draft.changedFields(p, p.productImages), {'name': 'New title'});
    }
  });
  test('reclassification sends a new confirmation only on entry and never reuses it', () {
    final p = product();
    final socks = EditListingDraft.fromProduct(p).copyWith(choice: choice('Women', 'socks/everyday'), quality: 'NEW');
    expect(socks.changedFields(p, p.productImages), {
      'subcategoryId': 'socks/everyday',
      'categoryConfirmation': 'new-only',
      'quality': 'NEW',
    });
    final book = socks.copyWith(choice: choice('Books', 'fiction/fantasy'), size: oneSize);
    expect(book.changedFields(p, p.productImages).containsKey('categoryConfirmation'), isFalse);
    expect(sameListingDetails(p, product(path: 'tops/t-shirts')), isFalse);
    expect(product(path: 'fiction/fantasy', size: oneSize).displaySize, isEmpty);
    expect(product(size: oneSize).displaySize, 'One Size');
  });

  test('a parent-only move clears stale details and needs a new type only for classified listings', () {
    final original = product(path: 'socks/everyday', quality: 'NEW');
    final socks = EditListingDraft.fromProduct(original).copyWith(choice: choice('Women', 'socks/everyday'));
    final edited = socks.copyWith(categoryId: original.categoryId, name: 'New socks');
    expect(edited.subcategoryId, 'socks/everyday');
    expect(edited.categoryConfirmation, 'new-only');
    expect(edited.changedFields(original, original.productImages), {'name': 'New socks'});

    final moved = socks.copyWith(categoryId: 'books');
    expect(moved.subcategoryId, isNull);
    expect(moved.categoryConfirmation, isNull);
    expect(moved.validate(original), isNotNull);
    final books = Category(
      id: 'books',
      name: 'Books',
      imageUrl: '',
      createdAt: DateTime(2025),
      updatedAt: DateTime(2025),
    );
    final book = moved.copyWith(choice: ListingChoice(books, 'fiction/fantasy'), size: oneSize);
    expect(book.validate(original), isNull);
    expect(book.changedFields(original, original.productImages), {
      'categoryId': 'books',
      'subcategoryId': 'fiction/fantasy',
      'size': oneSize,
    });
    final legacy = product();
    final changed = EditListingDraft.fromProduct(legacy).copyWith(categoryId: 'new-parent');
    expect(changed.validate(legacy), isNull);
    expect(changed.changedFields(legacy, legacy.productImages), {'categoryId': 'new-parent'});
  });

  test('wire fields survive the upload copy but are omitted for old requests', () {
    DonationRequest payload(ListingChoice? selected) => DonationRequest(
      name: 'Brand new socks',
      description: '',
      categoryId: 'parent-id',
      charityId: 'cause',
      quality: 'NEW',
      size: 'UK adult 4 to 7',
      postageSizeId: 'parcel',
      donation: 3,
      price: 3,
      subcategoryId: selected?.path,
      categoryConfirmation: selected?.confirmation,
    );
    final old = payload(null).toJson();
    expect(old.keys, isNot(contains('subcategoryId')));
    expect(old.keys, isNot(contains('categoryConfirmation')));
    final json = payload(choice('Women', 'socks/everyday')).copyWith(productImages: ['photo']).toJson();
    expect(json['subcategoryId'], 'socks/everyday');
    expect(json['categoryConfirmation'], 'new-only');
    expect(json['postageSize'], 'parcel');
    expect(json['number'], 1);
    expect(json.containsKey('description'), isFalse);
  });

  test('size hints never change exact or age-specific matches', () {
    expect(sizeCaption('UK 4'), 'UK 4 (XXS)');
    expect(sizeCaption('UK 40'), 'UK 40');
    expect(matchesSize('UK 4', 'XXS'), isFalse);
    expect(matchesSize('Small', 'S'), isTrue);
    expect(matchesSize('Small', 'UK 8'), isFalse);
    expect(matchesSize('UK adult 4 to 7', 'UK adult 5½'), isTrue);
    expect(matchesSize('UK infant 4 to 7', 'UK junior 5'), isFalse);
    expect(matchesSize('2 to 3 years', '3 months'), isFalse);
    expect(matchesSize('No size label', 'UK 10'), isFalse);
    expect(choice('Children', 'footwear/trainers').sizes, contains('UK infant 13½'));
    expect(choice('Men', 'shirts/casual').sizes, contains('15½ inches'));
    expect(choice('Women', 'underwear/bras').sizes, contains('UK 34DD'));
  });
  test('suit filters match inch presets without conflating lengths or units', () {
    final suit = product(path: 'suits/jackets', size: '40 inches Regular');
    expect(const CatalogueFilter(size: '40 Regular').matches(suit, choice('Men', 'suits')), isTrue);
    expect(matchesSize('40 Short', '40 inches Short'), isTrue);
    expect(matchesSize('40 inches Long', '40 Regular'), isFalse);
    expect(matchesSize('40 cm Regular', '40 Regular'), isFalse);
    expect(matchesSize('EU 40 Regular', '40 Regular'), isFalse);
    expect(matchesSize('40 inches', '40'), isFalse);
  });
  test('waist filters respect the requested leg length and units', () {
    final jeans = product(path: 'jeans/skinny', size: 'W32 L30');
    expect(const CatalogueFilter(size: 'W32').matches(jeans, choice('Women', 'jeans')), isTrue);
    expect(matchesSize('W32 L30', 'W32 L30'), isTrue);
    expect(matchesSize('W32 L30', 'W32 L32'), isFalse);
    expect(matchesSize('W32', 'W32 L30'), isFalse);
    expect(matchesSize('W32 L30', 'W3'), isFalse);
    expect(matchesSize('W32½ L30', 'W32'), isFalse);
    expect(matchesSize('82 cm waist 76 cm leg', '82 cm waist'), isTrue);
    expect(matchesSize('82 cm waist 76 cm leg', 'W82'), isFalse);
  });
  test('missing label measurements round trip without duplicating the description', () {
    final item = ItemDetails(choice('Women', 'dresses/midi'), condition: 'GOOD', label: noLabel);
    expect(item.validate('', 1), isNotNull);
    item.values.addAll({'Chest width laid flat': '46', 'Shoulder to hem': '94'});
    expect(item.validate('', 1), isNull);
    final text = item.description('A summer dress');
    expect(text, contains('Chest width laid flat: 46 cm'));
    final next = ItemDetails(item.choice, condition: 'GOOD', label: noLabel);
    final notes = next.restore(text);
    expect(notes, 'A summer dress');
    expect(next.description(notes), text);
    expect(item.validate('x' * 500, 1), isNotNull);
    item.quality = 'TEXTILES';
    item.size = '';
    expect(item.validate('Torn skirt for patchwork', 1), isNull);
    expect(item.description('Torn skirt for patchwork'), isNot(contains('Chest width')));
  });
  test('hygiene evidence and bundle contents block invalid listings', () {
    final item = ItemDetails(choice('Women', 'socks/everyday'), condition: 'GOOD');
    expect(item.quality, 'NEW');
    expect(item.validate('', 1), isNotNull);
    item.size = 'UK adult 4 to 7';
    expect(item.validate('', 1), isNotNull);
    item.evidence = true;
    expect(item.validate('', 1), isNull);
    final bundle = ItemDetails(choice('Books', 'bundles/books'), condition: 'FAIR')..evidence = true;
    bundle.values.addAll({'Number of items': '2', 'Book titles': 'Emma and Persuasion'});
    expect(bundle.validate('Worn covers', 1), isNotNull);
    expect(bundle.validate('Worn covers', 2), isNull);
    expect(bundle.wireSize, oneSize);
    expect(bundle.optionalFields, isEmpty);
    expect(product(path: 'bundles/books').displaySize, isEmpty);
  });
  test('parent browsing includes legacy items, a leaf excludes them and filters remain exact', () {
    const f = CatalogueFilter();
    expect(f.matches(product(), choice('Women', '')), isTrue);
    expect(f.matches(product(), choice('Women', 'tops')), isFalse);
    expect(f.matches(product(path: 'tops/t-shirts'), choice('Women', 'tops')), isTrue);
    expect(f.matches(product(path: 'tops/t-shirts', quality: 'TEXTILES'), choice('Women', 'tops')), isFalse);
    expect(
      const CatalogueFilter(
        quality: 'TEXTILES',
      ).matches(product(path: 'tops/t-shirts', quality: 'TEXTILES'), choice('Women', 'tops')),
      isTrue,
    );
    expect(
      const CatalogueFilter(size: 'S', minimum: 2, maximum: 4, charityId: 'cause').matches(product(), null),
      isTrue,
    );
  });

  test('reclassification keeps compatible fields only and requires fresh evidence', () {
    final item = ItemDetails(choice('Women', 'dresses/wrap'), label: 'UK 4', condition: 'GOOD')
      ..values.addAll({'Brand': 'A', 'Fit': 'Petite', 'Also find under': 'Midi'})
      ..evidence = true;
    final dress = item.reclassify(choice('Women', 'dresses/evening'));
    expect(dress.size, 'UK 4');
    expect(dress.values, {'Brand': 'A', 'Fit': 'Petite'});
    final socks = dress.reclassify(choice('Women', 'socks/everyday'));
    expect(socks.evidence, isFalse);
    expect(socks.size, isEmpty);
    expect(socks.quality, 'NEW');
    final book = socks.reclassify(choice('Books', 'fiction/fantasy'));
    expect(book.values, isEmpty);
    expect(book.wireSize, oneSize);
    final fabric = ItemDetails(item.choice, label: oneSize, condition: 'TEXTILES');
    expect(fabric.size, isEmpty);
    fabric.quality = 'GOOD';
    expect(fabric.validate('No faults', 1), isNotNull);
  });

  test('leaving maternity clears the automatic fit but preserves compatible details', () {
    final dress = choice('Women', 'dresses/midi');
    final maternity = ListingChoice(dress.parent, dress.path, true);
    final item = ItemDetails(maternity, condition: 'GOOD', label: 'UK 12')
      ..values.addAll({'Brand': 'Example', 'Also find under': 'Wrap'});
    expect(item.description('Linen'), contains('Fit: Maternity'));
    final regular = item.reclassify(dress);
    expect(regular.values, {'Brand': 'Example', 'Also find under': 'Wrap'});
    expect(regular.size, 'UK 12');
    expect(regular.description('Linen'), 'Linen\n\nItem details\nBrand: Example\nAlso find under: Wrap');
    expect(regular.reclassify(maternity).values['Fit'], 'Maternity');
  });

  test('restoring a listing does not infer maternity from seller notes or unrelated fits', () {
    final dress = ItemDetails(choice('Women', 'dresses/midi'));
    const notes = 'Loose fit\nFit: Maternity';
    expect(dress.restore(notes), notes);
    expect(dress.choice.maternity, isFalse);
    final skirt = ItemDetails(choice('Women', 'skirts/midi'));
    expect(skirt.restore('Item details\nFit: Maternity'), isEmpty);
    expect(skirt.choice.maternity, isFalse);
    expect(skirt.values['Fit'], 'Maternity');
  });

  test('media, fragile items, multipacks and unsupported bundle pieces are held', () {
    final media = ItemDetails(choice('Film & games', 'video-games/pc'), condition: 'NEW');
    expect(media.validate('', 1), contains('classification'));
    final bundle = ItemDetails(choice('Bric-a-brac', 'bundles/bric-a-brac'), condition: 'GOOD')..evidence = true;
    bundle.values.addAll({
      'Number of items': '2',
      'Item 1': 'Bookmarks',
      'Item 2': 'Batteries',
      'Contents and sizes where relevant': 'Two items',
      'Materials and dimensions in cm': '5 cm paper',
    });
    expect(bundle.validate('', 2), isNotNull);
    bundle.nonFragile = true;
    expect(bundle.validate('', 2), isNotNull);
    bundle.values['Item 2'] = 'Postcards';
    expect(bundle.validate('', 2), isNull);
    bundle.values['Materials and dimensions in cm'] = 'glass 5 cm';
    expect(bundle.validate('', 2), isNotNull);
    final socks = ItemDetails(choice('Women', 'socks/everyday'), label: 'M')..evidence = true;
    socks.values['Pack quantity'] = '';
    expect(socks.validate('', 1), isNotNull);
    socks.values['Pack quantity'] = '3';
    expect(socks.validate('', 1), isNull);
  });

  test('a midi wrap dress appears once by either route using only seller-supplied details', () async {
    final api = _Pages();
    final vm = HomeViewModel(homeRepository: HomeRepository(api, currentUserIdProvider: () => 'buyer'));
    addTearDown(vm.dispose);
    final route = choice('Women', 'dresses/midi');
    final listing = product(path: 'dresses/wrap', description: 'Item details\nAlso find under: Midi, Summer');
    api.pages.addAll([
      [listing, listing],
    ]);
    await vm.selectChoice(route);
    expect(vm.searchProducts, hasLength(1));
    expect(api.params.single['subcategoryId'], 'dresses');
    const filter = CatalogueFilter();
    expect(filter.matches(listing, choice('Women', 'dresses/wrap')), isTrue);
    expect(filter.matches(listing, ListingChoice(route.parent, route.path, true)), isFalse);
    expect(filter.matches(product(path: 'dresses/wrap', description: 'Midi dress'), route), isFalse);
    expect(matchesSize('1 to 2 years', '1 year'), isTrue);
    expect(matchesSize('UK adult 5', 'UK junior 5'), isFalse);
  });

  for (final guest in [true, false]) {
    test('guest=$guest Home filters survive paging and refresh independently of Search', () async {
      final api = _Pages()
        ..pages.addAll([
          [product(size: 'Large')],
          [product(size: 'Small')],
          [product(size: 'Large')],
        ]);
      final vm = HomeViewModel(
        homeRepository: HomeRepository(
          api,
          currentUserIdProvider: () => guest ? null : 'buyer',
          guestBrowsingEnabled: true,
        ),
      );
      addTearDown(vm.dispose);
      const filters = CatalogueFilter(quality: 'GOOD', size: 'S', minimum: 2, maximum: 4, charityId: 'cause');
      await vm.applyHomeFilters(filters);
      expect(vm.products.single.size, 'Small');
      expect(vm.hasActiveSearch, isFalse);
      expect(vm.hasMore, isTrue);
      await vm.loadMoreProducts();
      expect(vm.products.single.size, 'Small');
      expect(vm.hasMore, isFalse);
      expect(api.params.last['cursor'], 'page-1');
      vm.clearSearch();
      expect(vm.homeFilters, same(filters));
      api.pages.add([product(size: 'Large')]);
      await vm.refreshProducts();
      expect(vm.products, isEmpty);
      expect(api.endpoints.toSet(), {guest ? ApiEndpoints.publicProductsWithDetails : ApiEndpoints.productsWithDetails});

      api.pages.add([product(path: 'fiction/science-fiction', size: oneSize)]);
      await vm.selectHomeCategory(parent('Books'));
      expect(vm.products.single.subcategoryId, 'fiction/science-fiction');
      expect(vm.homeFilters.size, isNull);
      expect(vm.homeFilters.quality, 'GOOD');
      expect(vm.homeFilters.charityId, 'cause');
      expect(vm.homeFilters.maximum, 4);
      expect(api.params.last['categoryId'], 'parent-id');
      vm.clearForAccountChange();
      expect(vm.homeFilters.active, isFalse);
    });

    test('guest=$guest follows cursors past empty pages and never routes a branch to recommendations', () async {
      final api = _Pages()
        ..pages.addAll([
          [],
          [product()],
          [product(path: 'fiction/science-fiction', size: oneSize)],
        ]);
      final vm = HomeViewModel(
        homeRepository: HomeRepository(
          api,
          currentUserIdProvider: () => guest ? null : 'buyer',
          guestBrowsingEnabled: true,
        ),
      );
      addTearDown(vm.dispose);
      await vm.selectChoice(choice('Books', 'fiction'));
      expect(vm.searchProducts.single.id, 'listing');
      expect(api.params, hasLength(3));
      expect(api.params.last['cursor'], 'page-1');
      expect(api.params.every((p) => p['categoryId'] == 'parent-id' && p['subcategoryId'] == 'fiction'), isTrue);
      expect(api.endpoints.toSet(), {
        guest ? ApiEndpoints.publicProductsWithDetails : ApiEndpoints.productsWithDetails,
      });
      final key = choice('Books', 'fiction/science-fiction');
      api.pages.addAll([[], [], [], [], [], []]);
      await vm.selectChoice(key);
      expect(vm.isSearchEmpty, isFalse);
      expect(vm.searchHasMore, isTrue);
      await vm.loadMoreSearchProducts();
      expect(vm.isSearchEmpty, isTrue);
      vm.clearSearch();
      expect(vm.choice, isNull);
    });
  }
}
