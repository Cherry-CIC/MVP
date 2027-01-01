import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cherry_mvp/core/config/feature_flags.dart';
import 'package:cherry_mvp/core/config/app_spacing.dart';
import 'package:cherry_mvp/core/config/app_strings.dart';
import 'package:cherry_mvp/core/models/product.dart';
import 'package:cherry_mvp/core/router/nav_provider.dart';
import 'package:cherry_mvp/core/router/nav_routes.dart';
import 'package:cherry_mvp/core/utils/utils.dart';
import 'package:cherry_mvp/features/home/widgets/ad_example.dart';
import 'package:cherry_mvp/features/categories/listing_choice.dart';
import 'package:cherry_mvp/features/categories/catalogue_filter.dart';
import 'package:cherry_mvp/features/categories/list_in_category.dart';
import 'package:cherry_mvp/features/home/home_viewmodel.dart';
import 'package:cherry_mvp/features/home/widgets/dashboard_loading_widget.dart';
import 'package:cherry_mvp/features/home/widgets/dashboard_error_widget.dart';
import 'package:cherry_mvp/features/home/widgets/dashboard_empty_widget.dart';
import 'package:cherry_mvp/features/products/blocked_users.dart';
import 'package:cherry_mvp/features/products/product_card.dart';
import 'package:cherry_mvp/features/products/product_viewmodel.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  bool _hasInitialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (!_hasInitialized) {
      _hasInitialized = true;

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }

        final blockedUsers = context.read<BlockedUsers?>();
        if (blockedUsers != null) {
          unawaited(blockedUsers.ensureHydrated());
        }
        unawaited(
          context.read<ProductViewModel>().hydrateLikedProducts(),
        );
        unawaited(
          context.read<ProductViewModel>().hydrateLikedCharities(),
        );
        unawaited(context.read<HomeViewModel>().fetchProducts());
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<HomeViewModel>(
      builder: (context, homeViewModel, _) {
        final navigator = Provider.of<NavigationProvider>(context, listen: false);
        final productViewModel = Provider.of<ProductViewModel>(context, listen: false);
        final products = homeViewModel.products;
        final status = homeViewModel.status;

        if (status.type == StatusType.loading) {
          return const SliverPadding(
            padding: EdgeInsets.all(12),
            sliver: SliverToBoxAdapter(child: DashboardLoadingWidget()),
          );
        }

        if (status.type == StatusType.failure) {
          return SliverPadding(
            padding: const EdgeInsets.all(12),
            sliver: SliverToBoxAdapter(
              child: DashboardErrorWidget(
                errorMessage: status.message,
                onRetry: () => homeViewModel.fetchProducts(),
              ),
            ),
          );
        }

        if (products.isEmpty) {
          final selectedCategory = homeViewModel.homeCategory;
          if (homeViewModel.isLoadingMore) {
            return const SliverPadding(
              padding: EdgeInsets.all(24),
              sliver: SliverToBoxAdapter(
                child: Center(child: CircularProgressIndicator()),
              ),
            );
          }
          if (homeViewModel.hasMore) {
            final loadMoreError = homeViewModel.homeLoadMoreError;
            return SliverPadding(
              padding: const EdgeInsets.all(12),
              sliver: SliverToBoxAdapter(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(40.0),
                    child: Column(
                      children: [
                        Icon(
                          loadMoreError != null
                              ? Icons.error_outline
                              : Icons.shopping_bag_outlined,
                          size: 48,
                          color: Colors.grey,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          loadMoreError ?? 'More listings are available to check.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 16,
                            color: Colors.grey,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextButton(
                          onPressed: () => homeViewModel.loadMoreProducts(ignoreBackoff: true),
                          child: Text(
                            loadMoreError != null
                                ? AppStrings.retry
                                : AppStrings.profileListingsLoadMore,
                          ),
                        ),
                        if (selectedCategory != null && !homeViewModel.homeFilters.active) ...[
                          const SizedBox(height: 4),
                          TextButton(
                            onPressed: () => homeViewModel.selectHomeCategory(null),
                            child: const Text('Show all items'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            );
          }
          if (homeViewModel.homeFilters.active) {
            return SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const Text('No items match your filters.', textAlign: TextAlign.center),
                    TextButton(
                      onPressed: () => homeViewModel.applyHomeFilters(const CatalogueFilter()),
                      child: const Text('Reset filters'),
                    ),
                  ],
                ),
              ),
            );
          }
          if (FeatureFlags.listingCategories && selectedCategory != null) {
            return SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const Text(
                      'Nothing available here at the moment. Perhaps you have something you could list? 🥺',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 12,
                      alignment: WrapAlignment.center,
                      children: [
                        ListInCategory(choice: ListingChoice(selectedCategory)),
                        TextButton(
                          onPressed: () => homeViewModel.selectHomeCategory(null),
                          child: const Text('Show all items'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }
          return SliverPadding(
            padding: const EdgeInsets.all(12),
            sliver: SliverToBoxAdapter(
              child: DashboardEmptyWidget(
                categoryName: selectedCategory?.name,
                onResetCategory: selectedCategory == null
                    ? null
                    : () => homeViewModel.selectHomeCategory(null),
              ),
            ),
          );
        }

        final size = MediaQuery.sizeOf(context);
        final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.4);

        final cardWidth = (size.width - 24 - 12) / 2;
        const imageAspectRatio = AppSpacing.imageContainerAspectRatio;
        final imageHeight = cardWidth / imageAspectRatio;

        final textHeight = 128.0 * textScale;
        final totalCardHeight = imageHeight + textHeight;

        final numProductRows = (products.length / 2).ceil();
        final numAds = FeatureFlags.showCharityAds ? (products.length / 6).floor() : 0;
        final loaderCount = homeViewModel.isLoadingMore ? 1 : 0;
        final totalCount = numProductRows + numAds + loaderCount;

        return SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                if (homeViewModel.isLoadingMore && index == totalCount - 1) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }

                // Insert adverts after every 3 product rows when the advert feature is ready.
                if (FeatureFlags.showCharityAds && (index + 1) % 4 == 0) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: AdExample(),
                  );
                }

                final productRowIndex = FeatureFlags.showCharityAds ? index - (index ~/ 4) : index;
                final firstProductInRowIndex = productRowIndex * 2;
                final secondProductInRowIndex = firstProductInRowIndex + 1;

                if (firstProductInRowIndex >= products.length) return null;

                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: SizedBox(
                    height: totalCardHeight,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: _buildProductItem(
                            context,
                            products[firstProductInRowIndex],
                            productViewModel,
                            navigator,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: secondProductInRowIndex < products.length
                              ? _buildProductItem(
                                  context,
                                  products[secondProductInRowIndex],
                                  productViewModel,
                                  navigator,
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  ),
                );
              },
              childCount: totalCount,
            ),
          ),
        );
      },
    );
  }

  Widget _buildProductItem(
    BuildContext context,
    Product product,
    ProductViewModel productViewModel,
    NavigationProvider navigator,
  ) {
    return GestureDetector(
      onTap: () {
        if (productViewModel.isProductHidden(product)) return;
        productViewModel.setProduct(product);
        navigator.navigateTo(AppRoutes.product, arguments: product);
      },
      child: ProductCard(
        key: ValueKey(product.id),
        product: product,
      ),
    );
  }
}
