import 'dart:async';

import 'package:flutter/material.dart';
import 'package:cherry_mvp/core/config/feature_flags.dart';
import 'package:cherry_mvp/core/models/category.dart';
import 'package:cherry_mvp/features/categories/category_view_model.dart';
import 'package:cherry_mvp/features/categories/category_picker.dart';
import 'package:cherry_mvp/features/categories/listing_choice.dart';
import 'package:cherry_mvp/features/home/home_viewmodel.dart';
import 'package:cherry_mvp/features/home/widgets/dashboard.dart';
import 'package:cherry_mvp/features/home/widgets/discover_button.dart';
import 'package:cherry_mvp/features/products/product_viewmodel.dart';
import 'package:cherry_mvp/features/search/widgets/search.dart';
import 'package:provider/provider.dart';

class HomeScreen extends StatefulWidget {
  /// Opens the Discover footer tab; falls back to the Discover route when null.
  final VoidCallback? onOpenDiscover;

  const HomeScreen({this.onOpenDiscover, super.key});

  @override
  HomeScreenState createState() => HomeScreenState();
}

class HomeScreenState extends State<HomeScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final categoryViewModel = context.read<CategoryViewModel?>();
      if (categoryViewModel != null) {
        unawaited(categoryViewModel.ensureCategoriesLoaded());
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  /// Scrolls the Home feed back to the very top so the search bar, category
  /// pills, and Discover banner are immediately visible again.
  void scrollToTop() {
    if (!_scrollController.hasClients || _scrollController.offset <= 0) {
      return;
    }
    unawaited(
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final topSafeArea = MediaQuery.paddingOf(context).top;
    final discoverTopPadding = FeatureFlags.showSearch ? 8.0 : 16.0 + topSafeArea;
    final categories = context.watch<CategoryViewModel?>()?.categories ?? const <Category>[];
    final selectedCategory = context.select<HomeViewModel, Category?>((vm) => vm.homeCategory);
    final showCategoryPills = FeatureFlags.showSearch && categories.isNotEmpty;

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () async {
          await Future.wait([
            context.read<HomeViewModel>().refreshProducts(),
            context.read<ProductViewModel>().hydrateLikedProducts(),
          ]);
        },
        child: NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            if (notification.depth == 0 &&
                notification.metrics.axis == Axis.vertical &&
                notification.metrics.extentAfter < 600) {
              context.read<HomeViewModel>().loadMoreProducts();
            }
            return false;
          },
          child: CustomScrollView(
            controller: _scrollController,
            // Lets an empty or failed Home still be pulled down to refresh.
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              if (FeatureFlags.showSearch)
                SliverFloatingHeader(
                  child: ColoredBox(
                    color: Theme.of(context).scaffoldBackgroundColor,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: EdgeInsets.fromLTRB(
                            16,
                            4 + topSafeArea,
                            16,
                            showCategoryPills ? 8 : 6,
                          ),
                          child: !FeatureFlags.listingCategories
                              ? const Search(showAsBar: true)
                              : Row(
                                  children: [
                                    const Expanded(child: Search(showAsBar: true)),
                                    IconButton(
                                      tooltip: 'Browse categories',
                                      style: IconButton.styleFrom(
                                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                        minimumSize: const Size(48, 38),
                                        padding: const EdgeInsets.symmetric(vertical: 7),
                                      ),
                                      icon: const Icon(Icons.grid_view_outlined),
                                      onPressed: () async {
                                        final start = selectedCategory == null ? null : ListingChoice(selectedCategory);
                                        final choice = await pickCategory(context, selling: false, start: start);
                                        if (context.mounted && choice != null) {
                                          await openSearch(context, choice: choice);
                                        }
                                      },
                                    ),
                                  ],
                                ),
                        ),
                        if (showCategoryPills)
                          _HomeCategoryBar(
                            categories: categories,
                            selectedCategory: selectedCategory,
                            onSelected: (category) => context.read<HomeViewModel>().selectHomeCategory(category),
                          ),
                      ],
                    ),
                  ),
                ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(16, discoverTopPadding, 16, 16),
                sliver: SliverToBoxAdapter(
                  child: DiscoverButton(onTap: widget.onOpenDiscover),
                ),
              ),
              const DashboardPage(),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeCategoryBar extends StatelessWidget {
  const _HomeCategoryBar({
    required this.categories,
    required this.selectedCategory,
    required this.onSelected,
  });

  final List<Category> categories;
  final Category? selectedCategory;
  final ValueChanged<Category?> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Row(
        children: [
          _CategoryPill(
            label: 'All',
            isSelected: selectedCategory == null,
            onTap: () => onSelected(null),
          ),
          for (final category in categories)
            if (!FeatureFlags.listingCategories || department(category.name) != 'electronics') ...[
              const SizedBox(width: 8),
              _CategoryPill(
                label: FeatureFlags.listingCategories ? categoryLabel(department(category.name)) : category.name,
                isSelected: selectedCategory?.id == category.id,
                onTap: () => onSelected(category),
              ),
            ],
        ],
      ),
    );
  }
}

class _CategoryPill extends StatelessWidget {
  const _CategoryPill({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colours = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: isSelected,
      label: label,
      child: Material(
        color: isSelected ? colours.primary.withValues(alpha: 0.14) : colours.surfaceContainerHighest,
        shape: StadiumBorder(
          side: BorderSide(
            color: isSelected ? colours.primary : colours.outlineVariant,
          ),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Text(
              label,
              maxLines: 1,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: isSelected ? colours.primary : colours.onSurface,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
