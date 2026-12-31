import 'package:flutter/material.dart';
import 'item_details.dart';
import 'listing_choice.dart';
import 'sizes.dart';

class ItemFields extends StatelessWidget {
  const ItemFields({
    super.key,
    required this.item,
    required this.onChanged,
    required this.photos,
    required this.notes,
    this.editing = false,
  });
  final ItemDetails item;
  final VoidCallback onChanged;
  final int photos;
  final String Function() notes;
  final bool editing;

  @override
  Widget build(BuildContext context) {
    final c = item.choice;
    String? validationMessage() =>
        item.validate(notes(), photos) ??
        (editing && c.bundle && !item.parcelFits ? 'Check that everything fits in one parcel.' : null);
    final colours = Theme.of(context).colorScheme;
    final optional = item.optionalFields;
    Widget field(String name) {
      if (name == 'Also find under') {
        final selected = (item.values[name] ?? '').split(', ').where((s) => s.isNotEmpty).toSet();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(name, style: Theme.of(context).textTheme.titleSmall),
            Wrap(
              spacing: 6,
              children: [
                for (final label in c.shortcuts)
                  FilterChip(
                    label: Text(label),
                    selected: selected.contains(label),
                    onSelected: (on) {
                      if (on) {
                        selected.add(label);
                      } else {
                        selected.remove(label);
                      }
                      item.values[name] = selected.join(', ');
                      onChanged();
                    },
                  ),
              ],
            ),
          ],
        );
      }
      final numeric =
          item.measurements.contains(name) ||
          {'Number of items', 'Piece count', 'Disc count', 'Quantity', 'Pack quantity'}.contains(name);
      final options = switch (name) {
        'Units' => item.units,
        _ => name.startsWith('Item ') ? ItemDetails.bricTypes : null,
      };
      final hint = switch (name) {
        'Author or contributor' => 'Use “No credited author” if none is named',
        'Format' when c.root == 'books' => 'Paperback, hardback, board book or other binding',
        'Sleeve condition' => 'Use “No sleeve” if missing',
        'Pack quantity' => 'For multipacks only',
        'Dimensions in cm' => 'Width × height × depth',
        'Age guidance and warnings' => 'Copy the original label. If unsure, please don’t list.',
        'Waist' => 'For elasticated waists, measure relaxed',
        _ => null,
      };
      final decoration = InputDecoration(
        labelText: name + (item.measurements.contains(name) ? ' (${item.unit})' : ''),
        helperText: hint,
        helperMaxLines: 3,
        errorMaxLines: 3,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      );
      void update(String value) {
        item.values[name] = value;
        if (c.root == 'bric-a-brac') item.nonFragile = false;
        if (name == 'Number of items') {
          item.parcelFits = false;
          item.values.removeWhere(
            (key, _) => key.startsWith('Item ') && (int.tryParse(key.substring(5)) ?? 0) > item.count,
          );
          item.evidence = false;
        }
        onChanged();
      }

      return Padding(
        key: ValueKey(name),
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: options == null
            ? TextFormField(
                initialValue: item.values[name],
                decoration: decoration,
                keyboardType: numeric ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
                validator: (v) => item.errorFor(name, v ?? ''),
                onChanged: update,
              )
            : DropdownButtonFormField<String>(
                isExpanded: true,
                decoration: decoration,
                initialValue: name == 'Units'
                    ? item.unit
                    : options.contains(item.values[name])
                    ? item.values[name]
                    : null,
                items: [for (final option in options) DropdownMenuItem(value: option, child: Text(option))],
                validator: (v) => v == null ? 'Choose an option' : null,
                onChanged: (v) {
                  if (v != null) update(v);
                },
              ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (c.conditions.length > 1)
            DropdownButtonFormField<String>(
              key: ValueKey(c.path),
              isExpanded: true,
              initialValue: item.quality.isEmpty ? null : item.quality,
              decoration: InputDecoration(
                labelText: 'Condition',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              items: [
                for (final q in c.conditions)
                  DropdownMenuItem(
                    value: q,
                    child: Text(q == 'TEXTILES' ? 'Textiles (for reuse)' : categoryLabel(q.toLowerCase())),
                  ),
              ],
              onChanged: (v) {
                if (v == null) return;
                item.quality = v;
                if (item.textiles && item.size == noLabel) item.size = '';
                onChanged();
              },
              validator: (v) => v == null ? 'Choose a condition' : null,
            )
          else
            Text(
              c.newOnly ? 'Condition · New only' : 'Condition · Textiles (for reuse)',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          if (item.textiles) const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text(reuseMessage)),
          if (c.fitted)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(item.textiles ? 'Size (optional)' : 'Size on the label'),
              subtitle: Text(item.size.isEmpty ? 'Choose a size' : item.size),
              trailing: item.textiles && item.size.isNotEmpty
                  ? IconButton(
                      tooltip: 'Clear size',
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        item.size = '';
                        onChanged();
                      },
                    )
                  : const Icon(Icons.chevron_right),
              onTap: () async {
                final size = await pickSize(context, c);
                if (!context.mounted || size == null) return;
                item.size = size;
                onChanged();
              },
            ),
          if (c.bundle)
            const Text(
              'One price, one charity and one parcel. Use the lowest condition in the bundle and describe every item and fault. Keep new-only items separate.',
            ),
          if (c.root == 'film & games')
            const Text(
              'Physical copies only. Check the printed classification on every copy. No age-restricted or unverified titles, hardware, downloads, codes or account-bound games.',
            ),
          if (c.root == 'bric-a-brac')
            const Text(
              'Only non-fragile items accepted by the carrier. No glass, ceramics, personal information or electrical parts.',
            ),
          if (c.root == 'books') const Text('Physical books only. Mention any writing, damage or missing inserts.'),
          if (c.branch == 'workwear' || c.shoes) const Text('Protective equipment cannot be listed.'),
          if (item.measurements.isNotEmpty && item.units.length > 1) field('Units'),
          for (final key in item.fields)
            if (key != 'Units' && !optional.contains(key)) field(key),
          if (optional.contains('Pack quantity')) ...[
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('This is a multipack'),
              value: item.multipack,
              onChanged: (v) {
                if (v == true) {
                  item.values['Pack quantity'] = '';
                } else {
                  item.values.remove('Pack quantity');
                }
                onChanged();
              },
            ),
            if (item.multipack) field('Pack quantity'),
          ],
          if (optional.any((n) => n != 'Pack quantity'))
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Optional details'),
              initiallyExpanded: optional.any((name) => item.values[name]?.isNotEmpty ?? false) || item.designer,
              children: [
                for (final key in optional)
                  if (key != 'Pack quantity' && !(key == 'Fit' && c.maternity)) field(key),
                if (item.apparel)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: item.designer,
                    title: const Text('Designer item'),
                    onChanged: (v) {
                      item.designer = v ?? false;
                      onChanged();
                    },
                  ),
              ],
            ),
          if (c.root == 'bric-a-brac')
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: item.nonFragile,
              title: const Text('Everything is non-fragile and accepted by the carrier.'),
              onChanged: (v) {
                item.nonFragile = v ?? false;
                onChanged();
              },
            ),
          if (item.needsPhotoCheck)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(item.evidenceLabel),
              value: item.evidence,
              onChanged: photos == 0
                  ? null
                  : (v) {
                      item.evidence = v ?? false;
                      onChanged();
                    },
            ),
          if (editing && c.bundle)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: item.parcelFits,
              title: const Text('The whole bundle fits the selected parcel size and weight.'),
              onChanged: (v) {
                item.parcelFits = v ?? false;
                onChanged();
              },
            ),
          FormField<void>(
            validator: (_) => validationMessage(),
            builder: (state) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Item details are included in your description. ${item.description(notes()).length}/500',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if ((state.hasError ? validationMessage() : null) case final error?)
                  Semantics(
                    liveRegion: true,
                    child: Text(error, style: TextStyle(color: colours.error)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
