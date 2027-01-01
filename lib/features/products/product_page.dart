import 'dart:async';

import 'package:cherry_mvp/features/login/guest_login.dart';
import 'package:cherry_mvp/features/shared_widgets/bottom_cta.dart';
import 'package:cherry_mvp/features/products/blocked_users.dart';
import 'package:cherry_mvp/features/products/deleted_listings.dart';
import 'package:cherry_mvp/features/products/delete_listing_view_model.dart';
import 'package:cherry_mvp/features/products/request_listing_deletion.dart';
import 'package:cherry_mvp/features/products/request_listing_visibility.dart';
import 'package:cherry_mvp/features/products/widgets/listing_actions_menu.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cherry_mvp/core/config/feature_flags.dart';
import 'package:cherry_mvp/core/config/app_images.dart';
import 'package:cherry_mvp/core/config/app_strings.dart';
import 'package:cherry_mvp/core/models/product.dart';
import 'package:cherry_mvp/core/models/user_section.dart';
import 'package:cherry_mvp/core/router/nav_provider.dart';
import 'package:cherry_mvp/core/router/nav_routes.dart';
import 'package:cherry_mvp/core/utils/donor_discount_state_store.dart';
import 'package:cherry_mvp/core/utils/result.dart';
import 'package:cherry_mvp/features/checkout/checkout_view_model.dart';
import 'package:cherry_mvp/features/products/product_viewmodel.dart';
import 'package:cherry_mvp/features/products/edit_listing/edit_listing_page.dart';
import 'package:cherry_mvp/features/products/edit_listing/edit_listing_repository.dart';
import 'package:cherry_mvp/features/home/home_viewmodel.dart';
import 'package:cherry_mvp/features/profile/profile_listings_view_model.dart';
import 'package:cherry_mvp/features/products/widgets/product_charity_card.dart';
import 'package:cherry_mvp/features/products/widgets/product_highlight_title.dart';
import 'package:cherry_mvp/features/products/widgets/product_information.dart';
import 'package:cherry_mvp/features/products/widgets/product_safety_actions.dart';
import 'package:cherry_mvp/features/products/widgets/seller_information.dart';
import 'package:cherry_mvp/features/products/widgets/product_header_carousel.dart';
import 'package:cherry_mvp/features/products/widgets/sold_listing_banner.dart';
import 'package:cherry_mvp/features/profile/public_user_profile_repository.dart';

class ProductPage extends StatefulWidget {
  const ProductPage({super.key, this.product, this.productId, this.fromOwnListings = false});

  final Product? product;
  final String? productId;
  final bool fromOwnListings;

  @override
  State<ProductPage> createState() => _ProductPageState();
}

class _ProductPageState extends State<ProductPage> {
  Product? _initialSelectedProduct;
  Future<Result<Product>>? _productLoad;
  String? _requestedProductId;
  String? _hydratedDetailsRequestId;
  Product? _hydratedProduct;
  bool _hydratedListingUnavailable = false;
  bool _checkingDetails = false;
  bool _checkingCheckout = false;
  String? _sellerRequestId;
  Future<PublicUser?>? _sellerLoad;
  bool _sellerBlocked = false;
  int _productGeneration = 0;
  late int _accountVersion;

  bool _needsDetailHydration(Product? product) {
    if (product == null || product.id.trim().isEmpty) return false;
    if (product.charity == null && (product.charityId?.trim().isNotEmpty ?? false)) return true;
    // A fully populated buyer card can predate a hide on another device.
    return !product.isSold && product.status != 'unlisted' && !context.read<CheckoutViewModel>().isOwnProduct(product);
  }

  @override
  void initState() {
    super.initState();
    // Snapshot the active product for this route so navigating deeper
    // (e.g. Charity Profile -> another Product) cannot mutate this page on Back.
    if (widget.product == null && widget.productId == null) {
      _initialSelectedProduct = context.read<ProductViewModel>().product;
    }
    final blockedUsers = context.read<BlockedUsers?>();
    if (context.read<FirebaseAuth?>()?.currentUser != null &&
        blockedUsers != null &&
        !blockedUsers.isHydrated) {
      unawaited(blockedUsers.ensureHydrated());
    }
    _loadProduct();
  }

  @override
  void didUpdateWidget(covariant ProductPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.productId != widget.productId || oldWidget.product != widget.product) {
      _productGeneration++;
      _sellerBlocked = false;
      _loadProduct();
    }
  }

  Future<Result<Product>> _fetchProductDetails(String productId) async {
    final model = context.read<ProductViewModel>();
    final reconcileCounts = model.beginProductCountRefresh();
    final generation = _productGeneration;
    final result = await model.productRepository.fetchProduct(productId);
    final product = result.value;
    if (mounted &&
        generation == _productGeneration &&
        result.isSuccess &&
        product != null &&
        product.id == productId &&
        !model.isProductHidden(product)) {
      reconcileCounts([product]);
    }
    return result;
  }

  void _loadProduct({String? reloadId}) {
    final products = context.read<ProductViewModel>();
    _accountVersion = products.accountStateVersion;
    final productId = reloadId ?? widget.productId;
    _requestedProductId = productId;
    _hydratedDetailsRequestId = null;
    _hydratedProduct = null;
    _hydratedListingUnavailable = false;
    _checkingDetails = false;
    _checkingCheckout = false;
    if (productId != null) {
      _productLoad = _fetchProductDetails(productId);
      return;
    }
    _productLoad = null;
    _hydrateProductDetailsIfNeeded(
      widget.product ?? _initialSelectedProduct,
      deletedListings: context.read<DeletedListings?>(),
      blockedUsers: context.read<BlockedUsers?>(),
    );
  }

  void _hydrateProductDetailsIfNeeded(
    Product? product, {
    required DeletedListings? deletedListings,
    required BlockedUsers? blockedUsers,
  }) {
    if (!_needsDetailHydration(product)) {
      return;
    }
    final requestedId = product!.id.trim();
    if (_hydratedDetailsRequestId == requestedId) {
      return;
    }
    if (deletedListings?.contains(requestedId) == true) {
      return;
    }
    final sellerId = NavigationProvider.publicProfileUserId(product.userId);
    if (sellerId != null && blockedUsers?.contains(sellerId) == true) {
      return;
    }
    _hydratedDetailsRequestId = requestedId;
    _checkingDetails = true;
    final generation = _productGeneration;
    unawaited(_runDetailHydration(requestedId, generation));
  }

  Future<void> _runDetailHydration(
    String requestedId,
    int generation,
  ) async {
    final result = await _fetchProductDetails(requestedId);
    if (!mounted ||
        generation != _productGeneration ||
        _hydratedDetailsRequestId != requestedId) {
      return;
    }
    setState(() {
      _checkingDetails = false;
      if (result.statusCode == 404 || result.errorCode == 'LISTING_NOT_FOUND') {
        _hydratedListingUnavailable = true;
      } else if (result.isSuccess && result.value?.id == requestedId) {
        _hydratedProduct = result.value;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final productViewModel = context.watch<ProductViewModel>();
    final baseFallbackProduct = widget.product ?? _initialSelectedProduct ?? productViewModel.product;
    // A guest snapshot cannot authorise buyer actions after sign-in. Wait for
    // the new session's details and block list, even for a route opened by card.
    if (_accountVersion != productViewModel.accountStateVersion) {
      _productGeneration++;
      _sellerBlocked = false;
      _sellerLoad = null;
      _loadProduct(reloadId: widget.productId ?? baseFallbackProduct?.id);
    }
    final deleted = context.watch<DeletedListings?>();
    final blockedUsers = context.watch<BlockedUsers?>();
    if (_productLoad == null) {
      _hydrateProductDetailsIfNeeded(
        baseFallbackProduct,
        deletedListings: deleted,
        blockedUsers: blockedUsers,
      );
    }
    final fallbackProduct = (_hydratedProduct != null && _hydratedProduct!.id == baseFallbackProduct?.id)
        ? _hydratedProduct
        : baseFallbackProduct;
    final id = widget.productId ?? fallbackProduct?.id;
    final fallbackSellerId = NavigationProvider.publicProfileUserId(fallbackProduct?.userId);
    if ((id != null && deleted?.contains(id) == true) ||
        _sellerBlocked ||
        _hydratedListingUnavailable ||
        (_productLoad == null && fallbackSellerId != null && blockedUsers?.contains(fallbackSellerId) == true)) {
      return _buildUnavailableScaffold();
    }
    if (_productLoad == null) {
      return _buildDetails(
        context,
        fallbackProduct,
        blockedUsers: blockedUsers,
      );
    }

    // Keep a Profile request local to this route so Back cannot change the
    // selected Home product when a pending request finishes.
    return FutureBuilder<Result<Product>>(
      future: _productLoad,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: CircularProgressIndicator()),
          );
        }

        final result = snapshot.data;
        if (result?.statusCode == 404 || result?.errorCode == 'LISTING_NOT_FOUND') {
          return _buildUnavailableScaffold();
        }
        if (snapshot.hasError || result == null || !result.isSuccess || result.value == null) {
          return Scaffold(
            appBar: AppBar(),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      AppStrings.productPageLoadFailed,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () => _refreshProduct(_requestedProductId!),
                      child: const Text(AppStrings.retry),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        return _buildDetails(context, result.value, blockedUsers: blockedUsers);
      },
    );
  }

  Widget _buildUnavailableScaffold() {
    return Scaffold(
      appBar: AppBar(),
      body: const Center(child: Text('This listing is no longer available.')),
    );
  }

  Widget _buildDetails(BuildContext context, Product? product, {BlockedUsers? blockedUsers}) {
    if (product == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('No product selected')),
      );
    }

    final sellerId = NavigationProvider.publicProfileUserId(product.userId);
    if (_sellerBlocked || (sellerId != null && blockedUsers?.contains(sellerId) == true)) {
      return _buildUnavailableScaffold();
    }

    final checkoutViewModel = context.watch<CheckoutViewModel>();
    final displayedProduct = product;
    final isOwnListing = checkoutViewModel.isOwnProduct(displayedProduct);
    final listings = context.read<DeletedListings?>();
    if (!isOwnListing && displayedProduct.hiddenFromPublic(listings)) {
      return _buildUnavailableScaffold();
    }
    // A second route can change the visibility of this retained owner snapshot.
    final hidden =
        isOwnListing &&
        (displayedProduct.status == 'active' || displayedProduct.status == 'unlisted') &&
        (listings?.isUnlisted(displayedProduct.id) ?? displayedProduct.status == 'unlisted');
    final canBuy = !isOwnListing && !displayedProduct.isSold;
    final deletion = context.watch<DeleteListingViewModel?>();
    final actionSession = deletion?.session;
    final canEdit =
        isOwnListing &&
        !displayedProduct.isSold &&
        (context.read<IEditListingRepository?>()?.canEdit(displayedProduct) ?? false);
    final knownSold = displayedProduct.status?.toLowerCase() == 'sold' || displayedProduct.number <= 0;
    final canDelete =
        deletion?.canDelete(displayedProduct.id, ownerId: displayedProduct.userId, knownSold: knownSold) ?? false;
    final hasOptionalProductHighlights =
        !displayedProduct.isSold &&
        (FeatureFlags.showDonorDiscounts || (canBuy && FeatureFlags.showOtherCharityRequests));
    final sellerLoad = _sellerFuture(context, sellerId);
    final canUseSafetyActions = !isOwnListing && sellerId != null && sellerId.isNotEmpty;
    final isGuest = context.read<FirebaseAuth?>()?.currentUser == null;

    return Scaffold(
      bottomNavigationBar: !canBuy
          ? null
          : BottomCta(
              enabled: !_checkingDetails && !_checkingCheckout,
              loading: _checkingCheckout,
              text: AppStrings.productPageBuyNow,
              textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              onPressed: () => _buy(displayedProduct),
            ),
      body: CustomScrollView(
        slivers: [
          ProductHeaderCarousel(
            displayedProduct,
            canLike: !isOwnListing,
            onLike: isGuest ? () => GuestLogin.show(context, productId: displayedProduct.id) : null,
            ownerActions: canEdit || canDelete
                ? ListingActionsMenu(
                    listingName: displayedProduct.name,
                    busy: deletion?.isPending(displayedProduct.id) ?? false,
                    onEdit: canEdit ? () => _editListing(displayedProduct) : null,
                    hidden: hidden,
                    onChangeVisibility: canEdit && canDelete
                        ? () => requestListingVisibility(
                            context,
                            productId: displayedProduct.id,
                            ownerId: displayedProduct.userId!,
                            hidden: !hidden,
                            actionSession: actionSession!,
                            onRefreshDetails: () => _refreshProduct(displayedProduct.id),
                          )
                        : null,
                    onDelete: canDelete
                        ? () => requestListingDeletion(
                            context,
                            productId: displayedProduct.id,
                            ownerId: displayedProduct.userId!,
                            knownSold: knownSold,
                            actionSession: actionSession!,
                            onRemoved: _leaveDeletedListing,
                            onRefreshDetails: () => _refreshProduct(displayedProduct.id),
                          )
                        : null,
                  )
                : null,
            showSafetyActions: canUseSafetyActions,
            onSafetyActionSelected: (action) => _handleSafetyAction(
              context,
              action,
              displayedProduct,
              sellerId!,
            ),
          ),
          SliverList.list(
            children: [
              if (displayedProduct.isSold) SoldListingBanner(showSellerMessage: isOwnListing),
              if (hidden)
                ColoredBox(
                  color: Theme.of(context).colorScheme.secondaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      'Hidden · Only you can see this listing.',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSecondaryContainer,
                      ),
                    ),
                  ),
                ),
              FutureBuilder<PublicUser?>(
                future: sellerLoad,
                builder: (context, snapshot) {
                  final resolvedUsername = snapshot.data?.username.trim();
                  final sellerUsername = (resolvedUsername != null && resolvedUsername.isNotEmpty)
                      ? resolvedUsername
                      : 'User';
                  final profileImageUrl = snapshot.data?.profileImageUrl;

                  return SellerInformation(
                    onViewProfile: sellerId == null
                        ? null
                        : () => context.read<NavigationProvider>().openPublicUserProfile(sellerId),
                    profileImage: profileImageUrl == null ? null : NetworkImage(profileImageUrl),
                    showAskSeller: canBuy,
                    onAskSeller: isGuest ? () => _openLogin(context) : null,
                    user: UserInformation(
                      username: sellerUsername,
                      location: '',
                      reviewsCount: 0,
                      followersCount: 0,
                      followingCount: 0,
                      rating: 0,
                      awards: 0,
                      hasBuyerDiscounts: false,
                    ),
                    padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
                  );
                },
              ),
              const Divider(thickness: 8),
              ProductInformation(
                product: displayedProduct,
                padding: const EdgeInsets.all(16),
              ),
              if (displayedProduct.charity != null)
                ProductCharityCard(charity: displayedProduct.charity!),
              const Divider(thickness: 8),
              ListTile(
                title: Text(AppStrings.productPageDescription),
                titleTextStyle: Theme.of(context).textTheme.titleSmall,
                subtitle: Text(displayedProduct.description),
                subtitleTextStyle: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              if (hasOptionalProductHighlights) ...[
                const Divider(thickness: 8),
                Column(
                  children: [
                    if (FeatureFlags.showDonorDiscounts)
                      FutureBuilder<bool?>(
                        future: DonorDiscountStateStore.getDonorDiscountState(
                          displayedProduct.id,
                        ),
                        builder: (context, snapshot) {
                          final bool isDonorDiscountActive = snapshot.data ?? false;
                          final donorDiscountLabel = isDonorDiscountActive
                              ? AppStrings.productPageBuyerDiscountActive
                              : AppStrings.productPageDonorDiscountInactive;
                          final donorDiscountDetail = isDonorDiscountActive
                              ? AppStrings.productPageBuy2Get1HalfPrice
                              : AppStrings.productPageDonorDiscountInactiveDetail;

                          return ProductHighlightTile(
                            onTap: () {},
                            leadingText: donorDiscountLabel,
                            trailingText: donorDiscountDetail,
                            trailingIcon: Image.asset(
                              AppImages.sale,
                              height: 24,
                              width: 24,
                            ),
                          );
                        },
                      ),
                    if (canBuy && FeatureFlags.showOtherCharityRequests)
                      ProductHighlightTile(
                        onTap: () {},
                        leadingText: AppStrings.productPageOpenToOtherCharities,
                        trailingText: AppStrings.productPageRequestOtherCharity,
                        trailingIcon: const Icon(Icons.arrow_forward),
                      ),
                  ],
                ),
              ],
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    if (canBuy && FeatureFlags.showOffers) ...[
                      Expanded(
                        child: SizedBox(
                          height: 56,
                          child: OutlinedButton(
                            onPressed: () {},
                            child: Text(
                              AppStrings.productPageMakeOffer,
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                    ],
                  ],
                ),
              ),
              SizedBox(height: MediaQuery.of(context).padding.bottom),
            ],
          ),
        ],
      ),
    );
  }

  Future<PublicUser?> _sellerFuture(BuildContext context, String? userId) {
    if (_sellerRequestId != userId || _sellerLoad == null) {
      _sellerRequestId = userId;
      _sellerLoad = _loadPublicSeller(context, userId);
    }
    return _sellerLoad!;
  }

  void _openLogin(BuildContext context) {
    GuestLogin.show(context);
  }

  Future<void> _buy(Product displayed) async {
    if (_checkingDetails || _checkingCheckout) return;
    final auth = context.read<FirebaseAuth?>();
    final uid = auth?.currentUser?.uid;
    if (uid == null) {
      _openLogin(context);
      return;
    }

    // The seller may have hidden the item while this page was open.
    final products = context.read<ProductViewModel>();
    final generation = _productGeneration;
    final account = _accountVersion;
    if (!products.isAccountStateCurrent(account)) return;
    setState(() => _checkingCheckout = true);
    final result = await products.productRepository.fetchPublicProduct(displayed.id);
    if (!mounted || generation != _productGeneration) return;
    setState(() => _checkingCheckout = false);
    if (ModalRoute.of(context)?.isCurrent != true ||
        auth?.currentUser?.uid != uid ||
        !products.isAccountStateCurrent(account)) {
      return;
    }

    final fresh = result.value;
    if (result.statusCode == 404 || result.errorCode == 'LISTING_NOT_FOUND') {
      setState(() => _hydratedListingUnavailable = true);
      return;
    }
    if (!result.isSuccess || fresh == null || fresh.id != displayed.id) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('We couldn’t check this listing. Please try again.')),
      );
      return;
    }
    final checkout = context.read<CheckoutViewModel>();
    if (fresh.status != 'active' ||
        fresh.number <= 0 ||
        checkout.isOwnProduct(fresh) ||
        products.isProductHidden(fresh)) {
      setState(() => _hydratedListingUnavailable = true);
      return;
    }
    checkout.clearBasket();
    if (checkout.addItem(fresh)) context.read<NavigationProvider>().navigateTo(AppRoutes.checkout);
  }

  void _refreshProduct(String productId) {
    if (!mounted) return;
    setState(() {
      _productGeneration++;
      _loadProduct(reloadId: productId);
    });
  }

  void _leaveDeletedListing() {
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    final navigator = Navigator.of(context);
    if (widget.fromOwnListings && navigator.canPop()) {
      navigator.pop();
    } else {
      context.read<NavigationProvider>().replaceWith(AppRoutes.myListings);
    }
  }

  Future<void> _editListing(Product product) async {
    final actions = context.read<DeleteListingViewModel?>();
    final session = actions?.session;
    final result = await context.read<NavigationProvider>().navigateTo(
      AppRoutes.editListing,
      arguments: {'productId': product.id},
    );
    if (!mounted || (session != null && !actions!.isCurrent(session)) || result is! EditListingResult) return;
    if (result.product != null) {
      context.read<ProductViewModel>().applyListingUpdate(result.product!);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Listing updated')),
      );
    }
    await Future.wait([
      context.read<HomeViewModel>().refreshAfterListingEdit(),
      context.read<ProfileListingsViewModel>().refreshAfterListingEdit(),
    ]);
    if (mounted) _refreshProduct(product.id);
  }

  Future<PublicUser?> _loadPublicSeller(BuildContext context, String? userId) async {
    if (userId == null) return null;
    final repository = context.read<IPublicUserProfileRepository?>();
    if (repository == null) return null;
    try {
      final result = await repository.fetchUser(userId);
      return result.isSuccess ? result.value : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> _handleSafetyAction(
    BuildContext context,
    ProductSafetyMenuAction action,
    Product product,
    String sellerId,
  ) async {
    if (context.read<FirebaseAuth?>()?.currentUser == null) {
      _openLogin(context);
      return;
    }
    switch (action) {
      case ProductSafetyMenuAction.reportProduct:
        await _submitReport(
          context,
          title: AppStrings.productPageReportProductTitle,
          submit: (viewModel, draft) => viewModel.reportProduct(
            product,
            reason: draft.reason,
            message: draft.message,
          ),
        );
        break;
      case ProductSafetyMenuAction.reportSeller:
        await _submitReport(
          context,
          title: AppStrings.productPageReportSellerTitle,
          submit: (viewModel, draft) => viewModel.reportSeller(
            sellerId,
            reason: draft.reason,
            message: draft.message,
          ),
        );
        break;
      case ProductSafetyMenuAction.blockSeller:
        await _blockSeller(context, sellerId);
        break;
    }
  }

  Future<void> _submitReport(
    BuildContext context, {
    required String title,
    required Future<Result<void>> Function(
      ProductViewModel viewModel,
      ReportDraft draft,
    )
    submit,
  }) async {
    final draft = await showReportProductSheet(context, title: title);
    if (draft == null || !context.mounted) {
      return;
    }

    final result = await submit(context.read<ProductViewModel>(), draft);
    if (!context.mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.isSuccess ? AppStrings.productPageReportSubmitted : result.error ?? AppStrings.productPageReportFailed,
        ),
      ),
    );
  }

  Future<void> _blockSeller(BuildContext context, String sellerId) async {
    final generation = _productGeneration;
    final confirmed = await showBlockSellerDialog(context);
    if (!confirmed || !context.mounted || generation != _productGeneration) {
      return;
    }

    final result = await context.read<ProductViewModel>().blockSeller(sellerId);
    if (!context.mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.isSuccess
              ? AppStrings.productPageBlockSellerSuccess
              : result.error ?? AppStrings.productPageBlockSellerFailed,
        ),
      ),
    );
    if (result.isSuccess && generation == _productGeneration) {
      setState(() => _sellerBlocked = true);
      leaveBlockedSellerRoutes(context, sellerId);
    }
  }
}
