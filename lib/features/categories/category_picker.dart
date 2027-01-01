import 'package:cherry_mvp/core/models/category.dart';
import 'package:cherry_mvp/core/utils/status.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'catalogue.dart';
import 'category_icon.dart';
import 'category_view_model.dart';
import 'listing_choice.dart';

typedef SellerWarning = ({String title, String message, String accept});

SellerWarning? warningFor(ListingChoice item) => switch (item.confirmation) {
  'new-only' => (
    title: 'Brand new items only',
    message:
        'For hygiene reasons, ${item.bundle ? 'every item in this bundle' : item.label.toLowerCase()} must be brand new, unworn and unwashed. If you’ve tried them on, even once, please don’t list them. Show the original tags or sealed packaging in a photo.\n\n'
        'Listing used items breaks cherry’s Community Rules. We may remove the listing. Serious or repeated breaches could lead to an account ban.\n\n'
        'Sorry, but we’re sure you understand why we have to be strict on this 🫶',
    accept: item.bundle ? 'I confirm every item is brand new' : 'I confirm this is brand new',
  ),
  'bric-a-brac' => (
    title: 'What can I list here?',
    message:
        'Only list the home décor, stationery or collectables shown here. You can’t currently sell electronics on cherry. Please don’t list batteries, dummies (new or used), feeding equipment, cosmetics, medicines, food, safety equipment or recalled goods. If nothing fits, please don’t list it.\n\n'
        'Large, low-value items can be harder to sell because postage may cost more than the item itself.',
    accept: 'I confirm my item is permitted and understand that large, low-value items may not sell.',
  ),
  'non-electronic' => (
    title: 'Non-electronic toys only',
    message:
        'Electronic, battery-powered and remote-controlled toys cannot currently be sold on cherry, even with the batteries removed.',
    accept: item.bundle ? 'I confirm all toys are non-electronic' : 'I confirm my toy is non-electronic',
  ),
  'complete' => (
    title: 'Every piece matters',
    message:
        'Please ensure all pieces are present and the set is complete. Where possible, include a photo of the completed puzzle or all game components to reassure buyers.',
    accept: 'I confirm everything is included',
  ),
  'working-audio' => (
    title: 'Ready to play',
    message:
        'All CDs, vinyl records and cassettes must be in full working order. Please check for skipping, scratches or damage that affects playback before listing.',
    accept: 'I confirm everything plays correctly',
  ),
  'working-video' => (
    title: 'Ready to play',
    message:
        'All DVDs, Blu-rays and video games must be in full working order. Where possible, include a photo showing the film or game running on a screen to reassure buyers.',
    accept: 'I confirm everything works correctly',
  ),
  _ => null,
};

Future<bool> confirmListing(BuildContext context, ListingChoice item) async {
  final warning = warningFor(item);
  if (warning == null) return true;
  return await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          scrollable: true,
          title: Text(warning.title, style: Theme.of(dialog).textTheme.titleLarge),
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(warning.message),
              if (item.sellingHold case final reason?)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(reason, style: Theme.of(context).textTheme.titleMedium),
                ),
              const SizedBox(height: 20),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: const Color(0xffc90043), foregroundColor: Colors.white),
                onPressed: item.sellingHold == null ? () => Navigator.pop(dialog, true) : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(warning.accept, textAlign: TextAlign.center),
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(foregroundColor: Theme.of(dialog).colorScheme.onSurface),
                onPressed: () => Navigator.pop(dialog, false),
                child: const Text('Go back'),
              ),
            ],
          ),
        ),
      ) ??
      false;
}

Future<ListingChoice?> pickCategory(BuildContext context, {required bool selling, ListingChoice? start}) {
  final model = context.read<CategoryViewModel>();
  return Navigator.of(context).push<ListingChoice>(
    MaterialPageRoute(
      builder: (_) => ChangeNotifierProvider.value(
        value: model,
        child: CategoryPicker(selling: selling, start: start),
      ),
    ),
  );
}

const discoverCategoryRoute = '/discover/category';

class CategoryPicker extends StatefulWidget {
  const CategoryPicker({super.key, required this.selling, this.start}) : onBrowse = null;
  const CategoryPicker._browse({
    required ListingChoice category,
    required void Function(BuildContext, ListingChoice) onSelected,
  }) : selling = false,
       start = category,
       onBrowse = onSelected;

  static Future<void> browse(
    BuildContext context,
    ListingChoice category,
    void Function(BuildContext, ListingChoice) onSelected,
  ) => Navigator.of(context).push<void>(
    MaterialPageRoute(
      settings: const RouteSettings(name: discoverCategoryRoute),
      builder: (_) => CategoryPicker._browse(category: category, onSelected: onSelected),
    ),
  );

  final void Function(BuildContext, ListingChoice)? onBrowse;
  final bool selling;
  final ListingChoice? start;

  @override
  State<CategoryPicker> createState() => _CategoryPickerState();
}

class _CategoryPickerState extends State<CategoryPicker> {
  Category? parent;
  String? branch;
  String query = '';
  final search = TextEditingController();

  @override
  void initState() {
    super.initState();
    parent = widget.start?.parent;
    branch = widget.start?.path.isNotEmpty == true ? widget.start!.branch : null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<CategoryViewModel>().ensureCategoriesLoaded();
    });
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  void level(Category? next, String? group) {
    FocusScope.of(context).unfocus();
    search.clear();
    setState(() {
      parent = next;
      branch = group;
      query = '';
    });
  }

  Future<void> select(ListingChoice item) async {
    if (widget.onBrowse case final browse?) {
      browse(context, item);
      return;
    }
    if (widget.selling && (!item.approved || !await confirmListing(context, item))) return;
    if (mounted) Navigator.pop(context, item);
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<CategoryViewModel>();
    final roots = vm.categories.where(
      (c) => catalogue.containsKey(department(c.name)) || (!widget.selling && department(c.name) != 'electronics'),
    );
    final current = parent;
    final groups = current == null ? null : catalogue[department(current.name)];
    final here = current == null ? null : ListingChoice(current, branch ?? '');
    final options = [
      if (current == null)
        for (final c in roots) ListingChoice(c)
      else if (groups != null && branch == null) ...[
        for (final key in groups.keys) ...[
          if (key == 'footwear' && department(current.name) == 'women') ListingChoice(current, 'maternity'),
          ListingChoice(current, key),
        ],
      ] else if (groups != null) ...[
        if (branch == 'maternity') ...[
          for (final key in maternityBranches)
            for (final type in groups[key]!.split(' ')) ListingChoice(current, '$key/$type', true),
        ] else
          for (final type in groups[branch]?.split(' ') ?? <String>[]) ListingChoice(current, '$branch/$type'),
        if (branch == 'school' && department(current.name) == 'children') ListingChoice(current, 'footwear/school'),
      ],
    ];
    final visible = options
        .where((o) => normalise(o.maternity ? o.breadcrumb : o.label).contains(normalise(query)))
        .toList();
    final browse = widget.onBrowse;
    final canGoUp = current != null && browse == null;
    void up() => canGoUp ? level(branch == null ? null : parent, null) : Navigator.pop(context);
    return PopScope(
      canPop: !canGoUp,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && canGoUp) up();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: BackButton(onPressed: up),
          title: Text(here?.label ?? 'Categories'),
          actions: browse == null ? [CloseButton(onPressed: () => Navigator.pop(context))] : const [],
          centerTitle: browse == null ? null : true,
          scrolledUnderElevation: browse == null ? null : 0,
        ),
        body: SafeArea(
          child: Builder(
            builder: (context) {
              if (current == null && roots.isEmpty) {
                if (vm.status.type == StatusType.loading || vm.status.type == StatusType.uninitialized) {
                  return const Center(child: CircularProgressIndicator());
                }
                return Center(
                  child: TextButton(
                    onPressed: vm.fetchCategories,
                    child: const Text('Categories unavailable. Try again'),
                  ),
                );
              }
              Widget row(ListTile tile) {
                if (browse == null) return tile;
                return DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: Theme.of(context).colorScheme.outline)),
                  ),
                  child: ListTileTheme.merge(
                    minTileHeight: 60,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                    child: tile,
                  ),
                );
              }

              return ListView(
                key: ValueKey(here?.breadcrumb),
                padding: browse == null
                    ? const EdgeInsets.fromLTRB(12, 8, 12, 24)
                    : const EdgeInsets.fromLTRB(16, 0, 16, 24),
                children: [
                  if (options.length > 7)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: TextField(
                        controller: search,
                        onChanged: (v) => setState(() => query = v),
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.search),
                          hintText: 'Find a category',
                          suffixIcon: query.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Clear',
                                  icon: const Icon(Icons.close),
                                  onPressed: () {
                                    search.clear();
                                    setState(() => query = '');
                                  },
                                ),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                      ),
                    ),
                  if (!widget.selling && here != null && query.isEmpty)
                    row(
                      ListTile(
                        leading: const Icon(Icons.apps_outlined),
                        title: Text('View all ${here.label}'),
                        onTap: () => select(here),
                      ),
                    ),
                  if (visible.isEmpty) const ListTile(title: Text('No matching categories')),
                  for (final item in visible)
                    row(
                      ListTile(
                        leading: CategoryIcon(item),
                        title: Text(item.label),
                        subtitle: item.maternity ? Text(categoryLabel(item.branch)) : null,
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () {
                          if (item.isLeaf || !catalogue.containsKey(item.root)) {
                            select(item);
                          } else if (browse != null) {
                            CategoryPicker.browse(context, item, browse);
                          } else {
                            level(item.parent, item.path.isEmpty ? null : item.path);
                          }
                        },
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  String normalise(String text) {
    final plain = text.toLowerCase().replaceAll(RegExp('[^a-z0-9]'), '');
    return plain == 'scifi' ? 'sciencefiction' : plain;
  }
}
