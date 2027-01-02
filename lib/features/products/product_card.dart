import 'package:cherry_mvp/features/categories/listing_choice.dart';
import 'package:cherry_mvp/features/products/widgets/product_quality_label.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cherry_mvp/core/config/app_colors.dart';
import 'package:cherry_mvp/core/config/app_images.dart';
import 'package:cherry_mvp/core/config/app_strings.dart';
import 'package:cherry_mvp/core/config/app_spacing.dart';
import 'package:cherry_mvp/core/models/model.dart';
import 'package:cherry_mvp/core/router/nav_provider.dart';
import 'package:cherry_mvp/features/login/guest_login.dart';
import 'package:cherry_mvp/core/utils/image_provider_helper.dart';
import 'package:cherry_mvp/core/utils/security_fee.dart';
import 'package:cherry_mvp/features/charity_page/charity_profile_args.dart';
import 'package:cherry_mvp/features/charity_page/widgets/charity_logo.dart';
import 'package:cherry_mvp/features/products/product_viewmodel.dart';
import 'package:cherry_mvp/features/products/widgets/sold_listing_banner.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ProductCard extends StatelessWidget {
  final Product product;
  final VoidCallback? onTap;
  final VoidCallback? onLikePressed;
  final VoidCallback? onCharityTap;
  final bool enableCharityTap;

  const ProductCard({
    super.key,
    required this.product,
    this.onTap,
    this.onLikePressed,
    this.onCharityTap,
    this.enableCharityTap = true,
  });

  static const _sizeAbbreviations = {
    'extra small': 'XS',
    'x-small': 'XS',
    'xsmall': 'XS',
    'small': 'S',
    'medium': 'M',
    'large': 'L',
    'extra large': 'XL',
    'x-large': 'XL',
    'xlarge': 'XL',
    'extra extra large': 'XXL',
    'xx-large': 'XXL',
    'xxlarge': 'XXL',
    'one size': 'OS',
  };

  String _formatSizeLabel(String size) {
    if (size.isEmpty) return '';

    final normalized = size.trim().toLowerCase();

    if (_sizeAbbreviations.containsKey(normalized)) {
      return _sizeAbbreviations[normalized]!;
    }

    final result = size.trim();
    return result.length > 6 ? result.substring(0, 6) : result;
  }

  Future<void> _toggleLike(BuildContext context, ProductViewModel model) async {
    if (model.isLikeUpdatePending(product.id)) return;
    final account = model.accountStateVersion;
    final result = await model.toggleLike(product);
    if (!result.isSuccess && context.mounted && model.isAccountStateCurrent(account)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Couldn’t update your like. Please try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ProductViewModel>(
      builder: (context, viewModel, child) {
        final bool isLiked = viewModel.isProductLiked(product.id);
        final int displayLikes = viewModel.getLikesCount(product);
        final Color donationColor = AppColors.donationPrice(context);
        final bool isGuest = context.read<FirebaseAuth?>()?.currentUser == null;

        return Material(
          type: MaterialType.transparency,
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AspectRatio(
                  aspectRatio: AppSpacing.imageContainerAspectRatio,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Ink(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              width: 8,
                              color: Theme.of(
                                context,
                              ).colorScheme.surfaceContainerHighest,
                            ),
                          ),
                          child: Ink(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              image: DecorationImage(
                                image: ImageProviderHelper.getImageProvider(
                                  product.productImages.isNotEmpty
                                      ? product.productImages.first
                                      : AppImages.emptyStateBg,
                                ),
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (!viewModel.isOwnProduct(product))
                        Positioned(
                          top: product.isSold ? 16 : null,
                          bottom: product.isSold ? null : 16,
                          right: 16,
                          child: Semantics(
                            key: ValueKey('product-like-${product.id}'),
                            button: true,
                            label: isLiked ? AppStrings.unlikeProduct : AppStrings.likeProduct,
                            child: GestureDetector(
                              onTap: onLikePressed ??
                                  (isGuest
                                      ? () => GuestLogin.show(context, productId: product.id)
                                      : () => _toggleLike(context, viewModel)),
                              child: Material(
                                borderRadius: BorderRadius.circular(4),
                                elevation: 2,
                                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                                type: MaterialType.button,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 4,
                                  ),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.center,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      isLiked
                                          ? Image.asset(
                                              AppImages.likeHeart,
                                              height: 16,
                                              fit: BoxFit.contain,
                                              color: Colors.red,
                                            )
                                          : Icon(
                                              Icons.favorite_outline,
                                              size: 16,
                                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                                            ),
                                      const SizedBox(width: 4),
                                      Text(
                                        displayLikes.toString(),
                                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                          fontWeight: FontWeight.bold,
                                          color: isLiked ? Colors.red : Theme.of(context).colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (product.isSold)
                        const Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: SoldListingBanner(),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  product.name,
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  style:
                      Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(
                        fontFamily: 'InstrumentSansPricing',
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: [
                    if (product.isBundle)
                      const Flexible(
                        child: Padding(padding: EdgeInsets.only(right: 8), child: Text('Bundle')),
                      ),
                    if (product.displaySize.isNotEmpty) ...[
                      Flexible(
                        child: Text(
                          product.subcategoryId == null ? _formatSizeLabel(product.displaySize) : product.displaySize,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(
                            context,
                          ).textTheme.bodySmall?.copyWith(fontSize: 14),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8.0),
                        child: Text("-"),
                      ),
                    ],
                    Expanded(
                      flex: 2,
                      child: ProductQualityLabel(
                        product.quality,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(
                          context,
                        ).textTheme.bodySmall?.copyWith(fontSize: 14),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      flex: 5,
                      child: GestureDetector(
                        onTap: viewModel.showPurchaseSecurity,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 5,
                              runSpacing: 2,
                              children: [
                                Text(
                                  '£${product.donation.toStringAsFixed(2)}',
                                  style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                                    color: donationColor,
                                    fontSize: 18,
                                  ),
                                ),
                                Image.asset(
                                  AppImages.donationHeart,
                                  key: ValueKey('product-card-donation-heart-${product.id}'),
                                  width: 15,
                                  height: 15,
                                  color: donationColor,
                                  excludeFromSemantics: true,
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 4,
                              runSpacing: 2,
                              children: [
                                Text(
                                  '£${product.priceIncludingSecurityFee.toStringAsFixed(2)}',
                                  style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                                    color: Theme.of(context).colorScheme.primary,
                                    fontSize: 16,
                                  ),
                                ),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        AppStrings.productIncl,
                                        style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                                          color: Theme.of(context).colorScheme.primary,
                                          fontSize: 16,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 3.5),
                                    Image.asset(AppImages.shieldTick, width: 16, height: 16),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (product.charityImage.isNotEmpty) Flexible(flex: 2, child: _buildCharityLogo(context)),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCharityLogo(BuildContext context) {
    final logo = CharityLogo.product(imagePath: product.charityImage);

    final charityName = product.charity?.name.trim() ?? '';
    final hasCharityTarget = CharityProfileArgs.safeIdentifier(product.charityId) != null || charityName.isNotEmpty;
    if (!enableCharityTap || (!hasCharityTarget && onCharityTap == null)) {
      return logo;
    }

    return Semantics(
      button: true,
      label: charityName.isEmpty ? AppStrings.charityProfileViewButton : charityName,
      child: GestureDetector(
        key: ValueKey('product-card-charity-logo-${product.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: onCharityTap ?? () => _openCharityProfile(context),
        child: logo,
      ),
    );
  }

  void _openCharityProfile(BuildContext context) {
    NavigationProvider.openCharityProfileFromContext(
      context,
      CharityProfileArgs(
        charity: product.charity,
        charityId: product.charityId,
        charityName: product.charity?.name,
        charityImageUrl: product.charityImage,
      ),
    );
  }
}
