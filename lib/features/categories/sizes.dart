import 'package:flutter/material.dart';
import 'listing_choice.dart';

const noLabel = 'No size label';
const oneSize = 'One Size';
const _letters = ['XXXS', 'XXS', 'XS', 'S', 'M', 'L', 'XL', 'XXL', '3XL', '4XL', '5XL', '6XL', '7XL', '8XL'];

// Home filters by department, before a garment type has been chosen.
List<String> homeSizeOptions(ListingChoice? choice) {
  if (choice == null) {
    return [..._letters, oneSize, for (int i = 2; i <= 40; i += 2) 'UK $i', noLabel];
  }
  if (!choice.fitted) return const [];
  return [
    ...choice.sizes,
    if (choice.clothing && !choice.children)
      for (int i = 22; i <= 56; i++) 'W$i',
    noLabel,
  ];
}

const _hints = ['XXXS', 'XXS', 'XS', 'S', 'S', 'M', 'L', 'XL', 'XXL', '3XL', '4XL', '5XL', '6XL', '7XL', '8XL'];
String sizeCaption(String size) {
  final match = RegExp(r'^UK (\d+)$').firstMatch(size);
  final n = int.tryParse(match?.group(1) ?? '') ?? 0;
  return n > 0 && n.isEven && n <= 30 ? '$size (${_hints[n ~/ 2 - 1]})' : size;
}

final _inchSuit = RegExp(r'^(\d+(?:\.\d+)?) inches (short|regular|long)$');
final _waistAndLeg = RegExp(r'^(w\d+(?:\.\d+)?) l\d+(?:\.\d+)?$');
final _metricWaistAndLeg = RegExp(r'^(\d+(?:\.\d+)? cm waist) \d+(?:\.\d+)? cm leg$');

String _normal(String size) => switch (size.toLowerCase().trim()) {
  'small' => 's',
  'medium' => 'm',
  'large' => 'l',
  final label =>
    label
        .replaceAll('½', '.5')
        .replaceFirstMapped(_inchSuit, (match) => '${match[1]} ${match[2]}')
        .replaceAll(RegExp(r' years?$'), ' years')
        .replaceAll(RegExp(r' months?$'), ' months'),
};

bool matchesSize(String label, String requested) {
  final size = _normal(label);
  final wanted = _normal(requested);
  if (size == wanted) return true;
  // A waist-only filter accepts any leg length, never the reverse.
  final trousers = _waistAndLeg.firstMatch(size) ?? _metricWaistAndLeg.firstMatch(size);
  if (trousers != null) return trousers[1] == wanted;
  // Match a number within a printed range only when the system, age group
  // and units agree. Never convert approximate hints into search results.
  final range = RegExp(r'^([^0-9]*)(\d+(?:\.\d+)?)\s*(?:-|–|to)\s*(\d+(?:\.\d+)?)(.*)$').firstMatch(size);
  final value = RegExp(r'^([^0-9]*)(\d+(?:\.\d+)?)(.*)$').firstMatch(wanted);
  if (value == null || range == null || value[1] != range[1] || value[3] != range[4]) return false;
  final target = double.parse(value[2]!);
  return target >= double.parse(range[2]!) && target <= double.parse(range[3]!);
}

extension SizeChoices on ListingChoice {
  bool get shoes => branch == 'footwear';
  bool get hosiery => branch == 'socks';
  bool get bra => {'bras', 'sports-bras', 'bralettes', 'nursing-bras'}.contains(leaf);
  bool get trousers =>
      {'shorts', 'jeans', 'trousers', 'bottoms', 'leggings', 'skirts'}.contains(branch) ||
      {'trousers', 'shorts', 'bottoms', 'leggings'}.contains(leaf);
  bool get children => root == 'children';
  List<String> get measurements {
    if (shoes) return ['Internal length'];
    if (branch == 'baby') return ['Garment length'];
    if (branch == 'skirts' || leaf == 'skirts') return ['Waist', 'Length'];
    if (trousers) return ['Waist', 'Inside leg'];
    if (branch == 'dresses' || branch == 'jumpsuits' || {'dresses', 'pinafores', 'party-dresses'}.contains(leaf)) {
      return ['Chest width laid flat', 'Shoulder to hem'];
    }
    if (path == 'jewellery/rings') return ['Internal diameter'];
    if (root == 'accessories') {
      return [
        switch (branch) {
          'belts' => 'Waist',
          'gloves' => 'Hand circumference',
          _ => 'Head circumference',
        },
      ];
    }
    return ['Chest width laid flat'];
  }

  List<String> get sizes {
    if (path == 'jewellery/rings') {
      return [
        'Adjustable',
        for (final c in 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'.split('')) ...['UK $c', 'UK $c½'],
      ];
    }
    if (shoes) {
      return [
        if (children) ...[
          for (int i = 0; i <= 27; i++) 'UK infant ${_half(i)}',
          for (int i = 2; i <= 14; i++) 'UK junior ${_half(i)}',
        ],
        for (int i = 2; i <= 32; i++) 'UK adult ${_half(i)}',
        for (int i = children ? 15 : 32; i <= (children ? 41 : 52); i++) 'EU $i',
      ];
    }
    return [
      if (root == 'accessories') 'Adjustable',
      if (bra && leaf != 'bralettes')
        for (int i = 26; i <= 48; i += 2)
          for (final cup in ['A', 'B', 'C', 'D', 'DD', 'E', 'F', 'FF', 'G', 'GG', 'H']) 'UK $i$cup',
      if (children) ...[
        'Premature',
        'Newborn',
        'Up to 1 month',
        for (final interval in ['0 to 3', '3 to 6', '6 to 9', '9 to 12', '12 to 18', '18 to 24', '24 to 36'])
          '$interval months',
        '1 year',
        for (int i = 2; i <= 18; i++) ...['$i years', '${i - 1} to $i years'],
      ],
      if (root == 'women' && !hosiery && !bra)
        for (int i = 2; i <= 40; i += 2) 'UK $i',
      if (hosiery && !children)
        for (int i = 1; i <= 16; i++) 'UK adult $i',
      if (trousers && !children)
        for (int i = 22; i <= 56; i++) 'W$i',
      if (branch == 'shirts')
        for (int i = 26; i <= 44; i++) '${_half(i)} inches',
      if (branch == 'suits')
        for (int i = 32; i <= 60; i += 2)
          for (final length in ['Short', 'Regular', 'Long']) '$i $length',
      ..._letters,
      oneSize,
    ];
  }

  String get example => switch (branch) {
    'footwear' => children ? 'UK junior 4½ or EU 32' : 'UK adult 6½ or US 8',
    'socks' => children ? 'UK infant 4 to 7' : 'UK adult 4 to 7',
    'shirts' => '15½ inches or 39 cm',
    'suits' => '40 Regular or EU 50',
    'belts' => '32 to 36 inches',
    'jewellery' => 'UK M½ or 17 mm',
    'gloves' || 'headwear' => '56 cm or M',
    _ =>
      bra
          ? 'UK 34DD or S / M'
          : children
          ? '128 cm or 5 to 6 years'
          : trousers
          ? 'W30 L32 or 76 cm waist'
          : 'UK 8 to 10, EU 40 or 9XL',
  };
}

String _half(int i) => '${i ~/ 2}${i.isOdd ? '½' : ''}';

double? _sizeNumber(String value) => double.tryParse(value.replaceAll('½', '.5'));

final _safeLabel = RegExp(r"""^[\p{L}\p{N}][\p{L}\p{M}\p{N} .,/+()'"’″&–-]{0,63}$""", unicode: true);

String? checkSize(String value, ListingChoice choice) {
  if (!_safeLabel.hasMatch(value)) return 'Copy the printed size in up to 64 characters.';
  if (value.toLowerCase() == noLabel.toLowerCase() && (choice.newOnly || value != noLabel)) {
    return 'Use the size printed on the packaging.';
  }
  if (choice.shoes && RegExp(r'^UK [0-9]', caseSensitive: false).hasMatch(value)) {
    return 'Include infant, junior or adult for UK shoes.';
  }
  if (choice.shoes && value != noLabel && !RegExp(r'^[a-zA-Z]+.*[0-9]').hasMatch(value)) {
    return 'Include the shoe system and size.';
  }
  return null;
}

Future<String?> pickSize(BuildContext context, ListingChoice choice, {bool filter = false}) async {
  return Navigator.push<String>(
    context,
    MaterialPageRoute(
      builder: (_) => _SizePage(choice: choice, filter: filter),
    ),
  );
}

class _SizePage extends StatefulWidget {
  const _SizePage({required this.choice, required this.filter});
  final ListingChoice choice;
  final bool filter;
  @override
  State<_SizePage> createState() => _SizePageState();
}

class _SizePageState extends State<_SizePage> {
  String text = '';
  String? error;

  @override
  Widget build(BuildContext context) {
    final choice = widget.choice;
    final hints = choice.root == 'women' && !choice.hosiery && !choice.shoes && !choice.bra;
    final choices = choice.sizes.where((s) => s.toLowerCase().contains(text.toLowerCase())).toList();
    void use(String value) => Navigator.of(context).pop(value);
    return Scaffold(
      appBar: AppBar(title: Text(widget.filter ? 'Filter by size' : 'Size on the label')),
      body: SafeArea(
        child: ListView.builder(
          padding: const EdgeInsets.all(16),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          itemCount: choices.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    onChanged: (value) => setState(() {
                      text = value.trim();
                      error = null;
                    }),
                    maxLength: 64,
                    decoration: InputDecoration(
                      labelText: 'Find or enter a printed size',
                      helperText: choice.example,
                      helperMaxLines: 3,
                      errorText: error,
                      errorMaxLines: 3,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  if (text.isEmpty) _PrintedLabel(choice: choice),
                  if (text.isNotEmpty)
                    OutlinedButton(
                      onPressed: () {
                        final message = checkSize(text, choice);
                        if (message == null) {
                          use(text);
                        } else {
                          setState(() => error = message);
                        }
                      },
                      child: Text('Use “$text”'),
                    ),
                  if (!choice.newOnly && text.isEmpty)
                    ListTile(
                      title: const Text(noLabel),
                      subtitle: widget.filter ? null : const Text('Add measurements instead'),
                      trailing: const Icon(Icons.straighten_outlined),
                      onTap: () => use(noLabel),
                    ),
                  if (hints)
                    const Text('Letter sizes in brackets are approximate. Choose the size printed on the label.'),
                ],
              );
            }
            final s = choices[index - 1];
            return ListTile(title: Text(hints ? sizeCaption(s) : s), onTap: () => use(s));
          },
        ),
      ),
    );
  }
}

/// Separate controls for the most common multi-part labels. The seller can
/// still copy an unusual label exactly using the search field above.
class _PrintedLabel extends StatefulWidget {
  const _PrintedLabel({required this.choice});
  final ListingChoice choice;

  @override
  State<_PrintedLabel> createState() => _PrintedLabelState();
}

class _PrintedLabelState extends State<_PrintedLabel> {
  final form = GlobalKey<FormState>();
  late final choice = widget.choice;
  late final waist = choice.trousers && !choice.children;
  late final shoes = choice.hosiery || choice.shoes;
  late final collar = choice.branch == 'shirts';
  late final chest = choice.branch == 'suits' && !waist;
  late final systems = waist || collar || chest
      ? ['inches', 'cm']
      : shoes
      ? [
          if (choice.children) ...['UK infant', 'UK junior'],
          'UK adult',
          'EU',
          'US',
        ]
      : ['UK', 'EU', 'US', 'FR', 'IT', 'AU'];
  late String system = systems.first;
  String first = '';
  String second = '';
  String? error;

  @override
  Widget build(BuildContext context) {
    final title = choice.bra
        ? 'Band and cup'
        : waist
        ? 'Waist and leg'
        : chest
        ? 'Chest and length'
        : collar
        ? 'Collar size'
        : 'Another labelled size';
    final numeric = waist || chest || collar || choice.bra;
    Widget input(String name, {bool extra = false, bool number = false}) => TextFormField(
      decoration: InputDecoration(labelText: name, errorMaxLines: 2),
      keyboardType: number ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
      onChanged: (value) {
        if (extra) {
          second = value.trim();
        } else {
          first = value.trim();
        }
      },
      validator: (v) {
        final value = v?.trim() ?? '';
        if (value.isEmpty) return extra && !choice.bra ? null : 'Enter the printed value';
        if (number && (!RegExp(r'^\d+(?:\.\d+|½)?$').hasMatch(value) || (_sizeNumber(value) ?? 0) <= 0)) {
          return 'Use a positive number';
        }
        if (extra && choice.bra && !RegExp(r'^[a-zA-Z]+(?:[ /-]+[a-zA-Z]+)*$').hasMatch(value)) {
          return 'Enter the cup letters, such as DD or D/DD';
        }
        if (extra &&
            !waist &&
            !chest &&
            !choice.bra &&
            (_sizeNumber(first) ?? 0) > (_sizeNumber(value) ?? double.infinity)) {
          return 'Check the size range';
        }
        return null;
      },
    );
    return ExpansionTile(
      title: Text(title),
      tilePadding: EdgeInsets.zero,
      children: [
        Form(
          key: form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<String>(
                decoration: InputDecoration(labelText: numeric && !choice.bra ? 'Units' : 'Size system'),
                initialValue: system,
                items: [for (final unit in systems) DropdownMenuItem(value: unit, child: Text(unit))],
                onChanged: (v) {
                  if (v != null) system = v;
                },
              ),
              input(
                choice.bra
                    ? 'Band'
                    : waist
                    ? 'Waist'
                    : collar
                    ? 'Collar'
                    : chest
                    ? 'Chest'
                    : 'Printed size',
                number: numeric,
              ),
              if (!collar)
                input(
                  choice.bra
                      ? 'Cup'
                      : waist
                      ? 'Inside leg (optional)'
                      : chest
                      ? 'Length, e.g. Regular (optional)'
                      : 'Upper end of range (optional)',
                  extra: true,
                  number: waist,
                ),
              if (error != null) Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              OutlinedButton(
                onPressed: () {
                  if (!form.currentState!.validate()) return;
                  final label = choice.bra
                      ? '$system $first$second'
                      : waist
                      ? (system == 'inches'
                            ? 'W$first${second.isEmpty ? '' : ' L$second'}'
                            : '$first cm waist${second.isEmpty ? '' : ' $second cm leg'}')
                      : collar || chest
                      ? '$first $system${second.isEmpty ? '' : ' $second'}'
                      : '$system $first${second.isEmpty ? '' : ' to $second'}';
                  final message = checkSize(label, choice);
                  if (message != null) {
                    setState(() => error = message);
                    return;
                  }
                  Navigator.pop(context, label);
                },
                child: const Text('Use printed size'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
