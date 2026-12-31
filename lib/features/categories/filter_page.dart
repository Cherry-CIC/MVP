import 'package:cherry_mvp/features/charity_page/charity_model.dart';
import 'package:flutter/material.dart';
import 'catalogue_filter.dart';
import 'listing_choice.dart';
import 'sizes.dart';

class FilterPage extends StatefulWidget {
  const FilterPage({super.key, required this.choice, required this.initial, required this.charities});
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
  late bool designer = widget.initial.designer;
  late bool unisex = widget.initial.includeUnisex;

  void apply() {
    if (!form.currentState!.validate()) return;
    Navigator.pop(
      context,
      CatalogueFilter(
        quality: quality,
        size: size,
        minimum: double.tryParse(min),
        maximum: double.tryParse(max),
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
    return Scaffold(
      appBar: AppBar(title: const Text('Filters')),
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
                    decoration: InputDecoration(prefixText: '£ ', labelText: lower ? 'Minimum price' : 'Maximum price'),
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
          ),
        ),
      ),
    );
  }
}
