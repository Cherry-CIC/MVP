import 'package:cherry_mvp/features/charity_page/charity_model.dart';
import 'package:flutter/material.dart';
import 'catalogue_filter.dart';
import 'listing_choice.dart';
import 'sizes.dart';

class FilterPage extends StatefulWidget {
  const FilterPage({
    super.key,
    required this.choice,
    required this.initial,
    required this.charities,
    this.homeSheet = false,
  });
  final bool homeSheet;
  final ListingChoice? choice;
  final CatalogueFilter initial;
  final List<Charity> charities;

  @override
  State<FilterPage> createState() => _FilterPageState();
}

class _FilterPageState extends State<FilterPage> {
  final form = GlobalKey<FormState>();
  late String? quality = widget.initial.quality;
  late String? size = widget.initial.size;
  late String? charity = widget.initial.charityId;
  late String min = widget.initial.minimum?.toString() ?? '';
  late String max = widget.initial.maximum?.toString() ?? '';
  late double? lowerPrice = widget.initial.minimum;
  late double? upperPrice = widget.initial.maximum;
  late bool designer = widget.initial.designer;
  late bool unisex = widget.initial.includeUnisex;

  void apply() {
    if (!form.currentState!.validate()) return;
    Navigator.pop(
      context,
      CatalogueFilter(
        quality: quality,
        size: size,
        minimum: widget.homeSheet ? lowerPrice : double.tryParse(min),
        maximum: widget.homeSheet ? upperPrice : double.tryParse(max),
        charityId: charity,
        designer: designer,
        includeUnisex: unisex,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.choice;
    final charities = {for (final charity in widget.charities) charity.id: charity.name};
    final options = c == null || !c.isLeaf
        ? [
            'NEW',
            'EXCELLENT',
            'GOOD',
            'FAIR',
            if (c == null || c.clothing) ...['WORN', 'TEXTILES'],
          ]
        : c.conditions;
    final sizes = widget.homeSheet ? homeSizeOptions(c) : const <String>[];
    return Scaffold(
      resizeToAvoidBottomInset: !widget.homeSheet,
      appBar: AppBar(
        title: const Text('Filters'),
        automaticallyImplyLeading: !widget.homeSheet,
        actions: widget.homeSheet ? const [CloseButton()] : null,
      ),
      bottomNavigationBar: widget.homeSheet
          ? SafeArea(
              top: false,
              minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.pop(context, const CatalogueFilter()),
                      child: const Text('Reset filters'),
                    ),
                  ),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                      onPressed: apply,
                      child: const Text('Apply'),
                    ),
                  ),
                ],
              ),
            )
          : null,
      body: SafeArea(
        child: Form(
          key: form,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text('Condition', style: Theme.of(context).textTheme.titleMedium),
              Wrap(
                spacing: 6,
                children: [
                  for (final q in options)
                    FilterChip(
                      label: Text(q == 'TEXTILES' ? 'Textiles (for reuse)' : categoryLabel(q.toLowerCase())),
                      selected: quality == q,
                      onSelected: (on) => setState(() => quality = on ? q : null),
                    ),
                ],
              ),
              if (widget.homeSheet) ...[
                if (sizes.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: DropdownButtonFormField<String>(
                      isExpanded: true,
                      menuMaxHeight: 360,
                      initialValue: size ?? '',
                      decoration: const InputDecoration(labelText: 'Size'),
                      items: [
                        const DropdownMenuItem(value: '', child: Text('All sizes')),
                        if (size != null && !sizes.contains(size)) DropdownMenuItem(value: size, child: Text(size!)),
                        for (final option in sizes)
                          DropdownMenuItem(
                            value: option,
                            child: Text(c?.root == 'women' ? sizeCaption(option) : option),
                          ),
                      ],
                      onChanged: (value) => setState(() => size = value == '' ? null : value),
                    ),
                  ),
                _PriceRange(
                  minimum: lowerPrice,
                  maximum: upperPrice,
                  onChanged: (lower, upper) => setState(() {
                    lowerPrice = lower;
                    upperPrice = upper;
                  }),
                ),
              ] else ...[
                if (c != null && c.fitted)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Size'),
                    subtitle: Text(size ?? 'All sizes'),
                    trailing: size == null
                        ? const Icon(Icons.chevron_right)
                        : IconButton(
                            tooltip: 'Clear size',
                            icon: const Icon(Icons.close),
                            onPressed: () => setState(() => size = null),
                          ),
                    onTap: () async {
                      final selected = await pickSize(context, c, filter: true);
                      if (mounted && selected != null) setState(() => size = selected);
                    },
                  ),
                if (c == null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: TextFormField(
                      decoration: const InputDecoration(labelText: 'Exact printed size', hintText: 'UK 4 or S'),
                      initialValue: size,
                      onChanged: (v) => size = v.trim().isEmpty ? null : v.trim(),
                    ),
                  ),
                for (final lower in [true, false])
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: TextFormField(
                      initialValue: lower ? min : max,
                      decoration: InputDecoration(
                        prefixText: '£ ',
                        labelText: lower ? 'Minimum price' : 'Maximum price',
                      ),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (v) {
                        if (lower) {
                          min = v.trim();
                        } else {
                          max = v.trim();
                        }
                      },
                      validator: (v) {
                        if ((v ?? '').trim().isEmpty) return null;
                        final parsed = double.tryParse(v!);
                        if (parsed == null || !parsed.isFinite || parsed < 0) return 'Enter a valid price';
                        if (!lower && (double.tryParse(min) ?? 0) > parsed) return 'Check the price range';
                        return null;
                      },
                    ),
                  ),
              ],
              if (charities.isNotEmpty)
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: charities.containsKey(charity) ? charity : '',
                  decoration: const InputDecoration(labelText: 'Charity'),
                  items: [
                    const DropdownMenuItem(value: '', child: Text('All charities')),
                    for (final entry in charities.entries)
                      if (entry.key.isNotEmpty)
                        DropdownMenuItem(
                          value: entry.key,
                          child: Text(entry.value, overflow: TextOverflow.ellipsis),
                        ),
                  ],
                  onChanged: (v) => charity = v == '' ? null : v,
                ),
              if (!widget.homeSheet) ...[
                if (c == null || clothingDepartments.contains(c.root) || c.root == 'accessories')
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Designer'),
                    subtitle: const Text('Selected by sellers. Authenticity is not verified.'),
                    value: designer,
                    onChanged: (v) => setState(() => designer = v ?? false),
                  ),
                if ((c?.root == 'women' || c?.root == 'men') && c?.branch != 'maternity')
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Include unisex items'),
                    value: unisex,
                    onChanged: (v) => setState(() => unisex = v ?? false),
                  ),
                const SizedBox(height: 20),
                FilledButton(onPressed: apply, child: const Text('Show results')),
                TextButton(
                  onPressed: () => Navigator.pop(context, const CatalogueFilter()),
                  child: const Text('Clear filters'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PriceRange extends StatelessWidget {
  const _PriceRange({required this.minimum, required this.maximum, required this.onChanged});

  final double? minimum;
  final double? maximum;
  final void Function(double?, double?) onChanged;

  @override
  Widget build(BuildContext context) {
    // Give low prices more room. The final position leaves the upper bound open.
    final prices = <double>{
      for (double price = 0; price <= 50; price++) price,
      for (double price = 55; price <= 200; price += 5) price,
      ?minimum,
      ?maximum,
    }.toList()..sort();
    final last = prices.length;
    final start = prices.indexOf(minimum ?? 0).toDouble();
    final end = maximum == null ? last.toDouble() : prices.indexOf(maximum!).toDouble();
    String label(double value) {
      if (value.round() == last) return 'No limit';
      final price = prices[value.round()];
      return '£${price.toStringAsFixed(price % 1 == 0 ? 0 : 2)}';
    }

    final caption = switch ((minimum, maximum)) {
      (null, null) => 'Any price',
      (null, _) => 'Up to ${label(end)}',
      (_, null) => 'From ${label(start)}',
      _ => '${label(start)} – ${label(end)}',
    };
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 12,
            children: [
              Text('Price', style: theme.textTheme.titleMedium),
              Text(caption, style: theme.textTheme.titleMedium),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTickMarkColor: Colors.transparent,
              inactiveTickMarkColor: Colors.transparent,
              trackHeight: 4,
            ),
            child: RangeSlider(
              values: RangeValues(start, end),
              max: last.toDouble(),
              divisions: last,
              labels: RangeLabels(label(start), label(end)),
              semanticFormatterCallback: label,
              onChanged: (range) {
                final low = range.start.round();
                final high = range.end.round();
                if (low == last || high == 0) return;
                onChanged(low == 0 ? null : prices[low], high == last ? null : prices[high]);
              },
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('£0', style: theme.textTheme.bodySmall),
              Text('No limit', style: theme.textTheme.bodySmall),
            ],
          ),
        ],
      ),
    );
  }
}
