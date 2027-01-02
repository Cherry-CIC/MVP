import 'package:cherry_mvp/core/models/category.dart';
import 'package:cherry_mvp/core/models/product.dart';
import 'catalogue.dart';

String department(String name) => switch (name.trim().toLowerCase()) {
  'board games' => 'toys & games',
  'vinyl & disk' => 'music',
  final other => other,
};

const _labels = {
  'bric-a-brac': 'Bric-a-brac',
  'toys & games': 'Toys & Board Games',
  'film & games': 'Films & Video Games',
  'tops': 'Tops & T-shirts',
  'knitwear': 'Jumpers & knitwear',
  'hoodies': 'Hoodies & sweatshirts',
  'coats': 'Coats & jackets',
  'suits': 'Suits & tailoring',
  'sets': 'Co-ords & sets',
  'nightwear': 'Nightwear & loungewear',
  'socks': 'Socks & hosiery',
  'swimwear': 'Swimwear & beachwear',
  'jumpsuits': 'Jumpsuits & playsuits',
  'school': 'School uniform',
  'baby': 'Baby clothing',
  'headwear': 'Hats & headwear',
  'hair': 'Hair accessories',
  'wallets': 'Purses & wallets',
  'scarves': 'Scarves & wraps',
  'formal': 'Formal accessories',
  'travel': 'Travel accessories',
  'non-fiction': 'Non-fiction',
  'tabletop': 'Games & puzzles',
  'film-and-tv': 'Film & TV',
  'home-decor': 'Home décor',
  't-shirts': 'T-shirts',
  'pe-kits': 'PE kits',
  'a-line': 'A-line',
  'cds': 'CDs',
  'dvds': 'DVDs',
  'blu-rays': 'Blu-rays',
  'pc': 'PC games',
  'cds-and-vinyl': 'CDs & vinyl',
  'dvds-and-games': 'DVDs & video games',
  'bundles/textiles': 'Textiles & fabric for reuse',
  'bundles/new-only': 'New underwear, socks or swimwear',
  'bundles/baby': 'Baby clothing',
  'bundles/clothing': 'Clothing',
  'bundles/music': 'Music',
  'fiction/general': 'General fiction',
  'non-fiction/general': 'General non-fiction',
  'socks/everyday': 'Everyday socks',
  'socks/thermal': 'Thermal socks',
  'socks/trainer': 'Trainer socks',
  'socks/dress': 'Dress socks',
  'socks/sports': 'Sports socks',
  'footwear/formal': 'Formal shoes',
  'footwear/sports': 'Sports shoes',
  'footwear/school': 'School shoes',
  'footwear/walking': 'Walking shoes',
  'tops/bodysuits': 'Fashion bodysuits',
  'swimwear/shorts': 'Swim shorts',
  'swimwear/sets': 'Swim sets',
  'sportswear/tops': 'Sports tops',
  'nightwear/tops': 'Nightwear tops',
  'knitwear/tops': 'Knitted tops',
  'shirts/formal': 'Formal shirts',
  'trousers/formal': 'Formal trousers',
  'trousers': 'Trousers',
  'suits/jackets': 'Suit jackets',
  'suits/two-piece': 'Two-piece suits',
  'suits/three-piece': 'Three-piece suits',
  'sportswear/football': 'Football shirts',
  'sportswear/bottoms': 'Tracksuit bottoms',
  'jumpsuits/jumpsuits': 'Jumpsuits',
  'tops/long-sleeved': 'Long-sleeved tops',
  'tops/crop': 'Crop tops',
  'tops/polos': 'Polo shirts',
  'tops/rugby': 'Rugby shirts',
  'underwear/thermals': 'Thermal underwear',
  'underwear/vests': 'Underwear vests',
  'underwear/base-layers': 'Underwear base layers',
  'swimwear/briefs': 'Swim briefs',
  'swimwear/trunks': 'Swimming trunks',
  'video-games/console': 'Console games',
  'video-games/handheld': 'Handheld games',
  'bags/shoulder': 'Shoulder bags',
  'bags/gym': 'Gym bags',
  'bags/laptop': 'Laptop bags',
  'headwear/sun': 'Sun hats',
  'headwear/bucket': 'Bucket hats',
  'headwear/headscarves': 'Headscarves',
  'shirts/short-sleeved': 'Short-sleeved shirts',
  'belts/trouser': 'Trouser belts',
  'belts/fashion': 'Fashion belts',
  'belts/waist': 'Waist belts',
  'gloves/fingerless': 'Fingerless gloves',
  'occasionwear/formal': 'Formal outfits',
  'music': 'Music',
  'maternity': 'Maternity & nursing',
};

String categoryLabel(String key) {
  final label = key.split('/').last;
  final display = label.replaceAll('-and-', ' & ').replaceAll('-', ' ');
  return _labels[key] ?? _labels[label] ?? (display.isEmpty ? '' : display[0].toUpperCase() + display.substring(1));
}

const clothingDepartments = {'women', 'men', 'unisex', 'children'};
const maternityBranches = ['dresses', 'tops', 'trousers', 'jeans', 'nightwear', 'coats', 'underwear'];

bool hasFit(String? id) {
  if (id == null) return true;
  return switch (id.split('/').first) {
    'bundles' ||
    'fiction' ||
    'non-fiction' ||
    'toys' ||
    'tabletop' ||
    'music' ||
    'film-and-tv' ||
    'video-games' ||
    'home-decor' ||
    'collectables' ||
    'stationery' ||
    'bags' ||
    'wallets' ||
    'scarves' ||
    'formal' ||
    'hair' ||
    'travel' => false,
    'jewellery' => id == 'jewellery/rings' || id == 'jewellery',
    _ => id != 'headwear/headscarves',
  };
}

extension ListingDisplay on Product {
  bool get isBundle => subcategoryId?.startsWith('bundles/') ?? false;
  bool get isTextiles => quality.toUpperCase() == 'TEXTILES';
  String get displaySize =>
      !hasFit(subcategoryId) || (isTextiles && size == 'One Size' && subcategoryId != null) ? '' : size;
}

class ListingChoice {
  const ListingChoice(this.parent, [this.path = '', this.maternity = false]);
  final bool maternity;
  final Category parent;
  final String path;
  String get root => department(parent.name);
  String get branch => path.split('/').first;
  String get leaf => path.split('/').last;
  bool get isLeaf => path.contains('/');
  bool get approved => isLeaf && (catalogue[root]?[branch]?.split(' ').contains(leaf) ?? false);
  bool get bundle => branch == 'bundles';
  bool get clothing => clothingDepartments.contains(root) && branch != 'footwear';
  bool get fitted => hasFit(path) && (clothingDepartments.contains(root) || root == 'accessories');
  String get label => switch ((root, path)) {
    ('women', 'underwear') => 'Underwear & lingerie',
    ('women', 'trousers') => 'Trousers & leggings',
    ('music', 'music') => 'Physical music',
    ('children', 'bundles/clothing') => 'Children’s clothing',
    (_, '') => categoryLabel(root),
    _ => categoryLabel(path),
  };

  // Secondary routes are seller-selected and never cross restriction groups.
  bool get hasShortcuts =>
      isLeaf && const {'dresses', 'skirts', 'jeans', 'footwear', 'trousers', 'coats'}.contains(branch);
  List<String> get shortcuts => !hasShortcuts
      ? []
      : [
          for (final type in catalogue[root]![branch]!.split(' '))
            if (type != leaf) categoryLabel('$branch/$type'),
        ];
  String get breadcrumb => [
    categoryLabel(root),
    if (maternity) 'Maternity',
    if (path.isNotEmpty) categoryLabel(branch),
    if (isLeaf) label,
  ].join(' › ');

  String? get confirmation {
    if (!isLeaf) return null;
    if (root == 'bric-a-brac') return 'bric-a-brac';
    if (root == 'music') return 'working-audio';
    if (root == 'film & games') return 'working-video';
    if (root == 'toys & games') return branch == 'toys' || path == 'bundles/toys' ? 'non-electronic' : 'complete';
    if (branch == 'underwear' ||
        branch == 'socks' ||
        (branch == 'swimwear' && !{'cover-ups', 'sarongs'}.contains(leaf)) ||
        {'tops/bodysuits', 'sportswear/sports-bras', 'bundles/new-only'}.contains(path)) {
      return 'new-only';
    }
    return null;
  }

  // The agreed rules don't yet specify which classifications can be checked.
  String? get sellingHold => root == 'film & games'
      ? 'Film and video game listings are paused until classification checks are confirmed.'
      : null;
  bool get newOnly => confirmation == 'new-only';

  List<String> get conditions {
    if (newOnly) return const ['NEW'];
    if (path == 'bundles/textiles') return const ['TEXTILES'];
    return ['NEW', 'EXCELLENT', 'GOOD', 'FAIR', if (clothing) 'WORN', if (clothing && !bundle) 'TEXTILES'];
  }
}

const reuseMessage =
    'These items are intended for sewing, crafts, upcycling and other creative projects. They may no longer be suitable to wear.';
