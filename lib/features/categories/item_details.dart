import 'catalogue.dart';
import 'listing_choice.dart';
import 'sizes.dart';

const _heading = 'Item details\n';
const _count = 'Number of items';
const _pack = 'Pack quantity';

/// The API has no separate fields for book credits, measurements or contents.
/// Store these as readable lines within the existing description allowance.
class ItemDetails {
  ItemDetails(this._choice, {String condition = '', String label = ''}) {
    quality = choice.conditions.length == 1
        ? choice.conditions.single
        : choice.conditions.contains(condition)
        ? condition
        : '';
    size = choice.fitted && !(textiles && label == oneSize) ? label : '';
    if (choice.maternity) values['Fit'] = 'Maternity';
  }

  ItemDetails reclassify(ListingChoice next) {
    final sameBranch =
        choice.parent.id == next.parent.id &&
        choice.branch == next.branch &&
        (!choice.bundle || choice.path == next.path);
    final other = ItemDetails(
      next,
      condition: quality,
      label: sameBranch && choice.newOnly == next.newOnly && choice.bra == next.bra && choice.trousers == next.trousers
          ? size
          : '',
    );
    for (final key in other.fields) {
      if (key == 'Also find under' && !(sameBranch && choice.path == next.path)) continue;
      if (key == 'Fit' && choice.maternity && !next.maternity && values[key] == 'Maternity') continue;
      if (values.containsKey(key) &&
          !other.values.containsKey(key) &&
          (sameBranch || other.optionalFields.contains(key))) {
        other.values[key] = values[key]!;
      }
    }
    other.designer = designer && other.apparel;
    return other;
  }

  ListingChoice _choice;
  ListingChoice get choice => _choice;
  final values = <String, String>{};
  late String quality;
  late String size;
  bool evidence = false;
  bool parcelFits = false;
  bool nonFragile = false;
  bool designer = false;
  bool get multipack => values.containsKey(_pack);

  bool get textiles => quality == 'TEXTILES';
  String get wireSize => !choice.fitted || (textiles && size.isEmpty) ? oneSize : size;
  int get count => int.tryParse(values[_count] ?? '') ?? 0;
  bool get needsPhotoCheck => choice.bundle || choice.newOnly || choice.shoes;
  String get photoHint {
    if (choice.bundle) {
      return 'Photograph each item and its available labels separately. ${choice.newOnly ? 'Show the tags or sealed packaging for every piece. ' : ''}Split the bundle if you need more than ten photos.';
    }
    if (choice.newOnly) return 'Include a photo of the original tags or sealed packaging. Show any hygiene strip.';
    if (choice.shoes) return 'Show both soles and any wear.';
    if (textiles) return 'Show the usable fabric and any damage.';
    if (choice.root == 'toys & games') return 'Show the age guidance and warnings. Hide personal details.';
    if (choice.clothing) {
      return 'If you can, include a photo of the size and material labels. Hide names and personal details.';
    }
    return 'Use original photos and show any damage.';
  }

  String get evidenceLabel => choice.bundle
      ? 'My photos show every item and available label${choice.newOnly ? ', including the original tags or sealed packaging' : ''}.'
      : choice.shoes
      ? 'My photos show both soles.'
      : 'My photos show the original tags or sealed packaging.';

  List<String> get measurements => size == noLabel && !textiles ? choice.measurements : const [];
  List<String> get units => choice.shoes
      ? const ['cm']
      : choice.path == 'jewellery/rings'
      ? const ['mm']
      : const ['cm', 'inches'];
  String get unit => values['Units'] ?? units.first;

  List<String> get requiredFields {
    final c = choice;
    if (c.bundle) {
      return [
        _count,
        c.root == 'books' ? 'Book titles' : 'Contents and sizes where relevant',
        if (c.root == 'toys & games') 'Age guidance and warnings',
        if (c.root == 'film & games') 'Formats, regions or platforms and online access',
        if (c.root == 'bric-a-brac') 'Materials and dimensions in cm',
        if (c.newOnly) 'Printed sizes',
      ];
    }
    return [
      if (c.root == 'books') ...['Author or contributor', 'Format'],
      if (c.root == 'toys & games') ...[
        'Age guidance and warnings',
        if (c.branch == 'toys') 'What’s included',
        if ({'jigsaws', 'puzzles'}.contains(c.leaf)) 'Piece count',
      ],
      if (c.root == 'music') ...[
        'Artist',
        if (c.leaf == 'vinyl') ...['Record condition', 'Sleeve condition'],
      ],
      if (c.branch == 'film-and-tv') ...['Disc format', 'Region as printed', if (c.leaf == 'box-sets') 'Disc count'],
      if (c.branch == 'video-games') ...['Platform', 'Format', 'Online access required'],
      if (c.branch == 'home-decor') ...['Main material', 'Dimensions in cm'],
      if (c.branch == 'collectables') ...['Quantity', 'Main material'],
      if (c.branch == 'stationery') 'Quantity',
      if (c.branch == 'sets' ||
          {'two-piece', 'three-piece', 'skirt-suits', 'trouser-suits', 'tuxedos'}.contains(c.leaf)) ...[
        'Included pieces',
        if (c.branch == 'suits') 'Matching bottoms size',
      ],
      if (c.branch == 'swimwear' && {'sets', 'bikinis'}.contains(c.leaf)) 'Top and bottom sizes',
    ];
  }

  bool get apparel => !choice.bundle && (choice.clothing || choice.shoes || choice.root == 'accessories');
  List<String> get optionalFields => [
    if (apparel) ...['Brand', 'Colour', 'Material', 'Fit'],
    if (choice.shortcuts.isNotEmpty) 'Also find under',
    if (choice.shoes) ...['Width fitting', 'Heel height', 'Original box'],
    if (!choice.bundle && choice.root == 'music') ...[
      'Year',
      'Genre',
      if (choice.leaf == 'vinyl') ...['Speed', 'Pressing'] else 'Edition',
    ],
    if (!choice.bundle && choice.root == 'toys & games') ...[
      'Brand',
      'Language',
      'Theme',
      if (choice.branch == 'tabletop') ...['Player count', 'Playing time'],
    ],
    if (choice.branch == 'home-decor') ...['Maker', 'Colour', 'Style'],
    if (choice.branch == 'stationery') ...['Paper size', 'Dimensions in cm', 'Design'],
    if (choice.branch == 'collectables') ...['Maker', 'Date', 'Origin', 'Dimensions in cm'],
    if (choice.root == 'books' && !choice.bundle) ...['ISBN', 'Edition', 'Language', 'Reading age'],
    if (choice.branch == 'school') 'School',
    if (choice.newOnly && !choice.bundle) _pack,
  ];
  List<String> get fields => [
    ...requiredFields,
    ...measurements,
    ...optionalFields,
    if (measurements.isNotEmpty) 'Units',
    if (choice.root == 'film & games') 'Classification',
    if (choice.path == 'bundles/bric-a-brac')
      for (int i = 1; i <= count && i <= 10; i++) 'Item $i',
  ];
  static final bricTypes = [
    for (final group in catalogue['bric-a-brac']!.entries)
      if (group.key != 'bundles')
        for (final type in group.value.split(' ')) categoryLabel(type),
  ];

  String? errorFor(String key, String value) {
    final text = value.trim();
    if (text.isEmpty) {
      return optionalFields.contains(key) && !(key == _pack && multipack) ? null : 'Please complete this field';
    }
    if ({_count, _pack, 'Quantity', 'Piece count', 'Disc count'}.contains(key)) {
      final min = key == _count || key == _pack ? 2 : 1;
      final number = int.tryParse(text);
      if (number == null || number < min) return 'Enter a whole number of at least $min';
      if (key == _count && number > 10) return 'Split bundles with more than ten items';
    }
    if (measurements.contains(key) && (!RegExp(r'^\d+(?:\.\d+)?$').hasMatch(text) || double.parse(text) <= 0)) {
      return 'Enter a positive measurement';
    }
    if (key.startsWith('Item ') && !bricTypes.contains(text)) return 'Choose a permitted item type';
    if (choice.root == 'bric-a-brac' &&
        key.contains(RegExp('material', caseSensitive: false)) &&
        RegExp(
          r'\b(glass|crystal|ceramics?|porcelain|china|pottery|earthenware|stoneware|terracotta)\b',
          caseSensitive: false,
        ).hasMatch(text)) {
      return 'Fragile items cannot currently be listed';
    }
    if (key == 'Dimensions in cm' && !RegExp(r'[1-9]').hasMatch(text)) return 'Include the measurements in cm';
    return null;
  }

  String? validate(String notes, int photos) {
    if (!choice.approved) return 'Choose a specific item type.';
    if (choice.sellingHold != null) return choice.sellingHold;
    if (choice.root == 'bric-a-brac' && !nonFragile) return 'Confirm the carrier can accept your item.';
    if (!choice.conditions.contains(quality)) return 'Choose the condition.';
    if (choice.fitted && !textiles && size.isEmpty) return 'Choose the size or select No size label.';
    if (choice.fitted && size.isNotEmpty) {
      final error = checkSize(size, choice);
      if (error != null) return error;
    }
    if (photos < 1 || photos > 10) return 'Include between one and ten original photos.';
    if (choice.bundle && count > photos) return 'Add a separate photo for each item.';
    if (needsPhotoCheck && !evidence) return 'Please check the required photos.';
    for (final key in fields) {
      if (errorFor(key, key == 'Units' ? unit : values[key] ?? '') != null) return 'Check the field “$key”.';
    }
    if ((textiles || ['FAIR', 'WORN'].contains(quality)) && notes.trim().isEmpty) {
      return textiles ? 'Describe the usable fabric and any damage.' : 'Describe the wear and any faults.';
    }
    if (description(notes).length > 500) return 'Shorten the description and item details to 500 characters in total.';
    return null;
  }

  String description(String notes) {
    final lines = [
      for (final key in fields)
        if (key != 'Units' && (values[key]?.trim().isNotEmpty ?? false))
          '$key: ${values[key]!.trim()}${measurements.contains(key) ? ' $unit' : ''}',
      if (designer && apparel) 'Designer: Yes',
    ];
    return [if (notes.trim().isNotEmpty) notes.trim(), if (lines.isNotEmpty) _heading + lines.join('\n')].join('\n\n');
  }

  /// Only unpack a recognised section which round-trips exactly. Never
  /// reinterpret a legacy description or discard unfamiliar seller text.
  String restore(String description) {
    final index = description.lastIndexOf(_heading);
    if (index < 0) return description;
    final notes = description.substring(0, index).trimRight();
    for (final line in description.substring(index + _heading.length).split('\n')) {
      final colon = line.indexOf(': ');
      if (colon < 1) continue;
      final key = line.substring(0, colon);
      final value = line.substring(colon + 2);
      if (key == 'Designer') {
        designer = value == 'Yes';
      } else if (measurements.contains(key) && value.contains(' ')) {
        values[key] = value.split(' ').first;
        values['Units'] = value.split(' ').last;
      } else {
        values[key] = value;
      }
    }
    if (description == this.description(notes) && units.contains(unit)) {
      // Maternity shares the regular item path. Only restore it from recognised item details.
      if (choice.root == 'women' && maternityBranches.contains(choice.branch) && values['Fit'] == 'Maternity') {
        _choice = ListingChoice(choice.parent, choice.path, true);
      }
      return notes;
    }
    values.clear();
    designer = false;
    return description;
  }
}
