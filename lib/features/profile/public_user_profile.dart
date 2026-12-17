import 'dart:async';

import 'package:cherry_mvp/features/login/guest_login.dart';
import 'package:cherry_mvp/core/config/app_strings.dart';
import 'package:cherry_mvp/core/config/feature_flags.dart';
import 'package:cherry_mvp/core/router/nav_provider.dart';
import 'package:cherry_mvp/core/router/nav_routes.dart';
import 'package:cherry_mvp/core/utils/result.dart';
import 'package:cherry_mvp/features/donation/donation_page.dart';
import 'package:cherry_mvp/features/home/home_viewmodel.dart';
import 'package:cherry_mvp/features/home/widgets/bottom_nav_bar.dart';
import 'package:cherry_mvp/features/impact/impact_repository.dart';
import 'package:cherry_mvp/features/impact/impact_view_model.dart';
import 'package:cherry_mvp/features/impact/widgets/impact_section.dart';
import 'package:cherry_mvp/features/products/blocked_users.dart';
import 'package:cherry_mvp/features/products/product_viewmodel.dart';
import 'package:cherry_mvp/features/products/deleted_listings.dart';
import 'package:cherry_mvp/features/products/widgets/product_safety_actions.dart';
import 'package:cherry_mvp/features/profile/models/seller_listing.dart';
import 'package:cherry_mvp/features/profile/profile_listings_view_model.dart';
import 'package:cherry_mvp/features/profile/public_user_profile_repository.dart';
import 'package:cherry_mvp/features/profile/public_user_profile_view_model.dart';
import 'package:cherry_mvp/features/profile/widgets/seller_listing_card.dart';
import 'package:cherry_mvp/features/search/widgets/search.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

enum _PublicProfileSafetyAction { reportUser, blockUser }

class PublicUserProfile extends StatefulWidget {
  final String userId;
  final bool? showImpactTracker;

  const PublicUserProfile({
    super.key,
    required this.userId,
    this.showImpactTracker,
  });

  @override
  State<PublicUserProfile> createState() => _PublicUserProfileState();
}

class _PublicUserProfileState extends State<PublicUserProfile> {
  late PublicUserProfileViewModel _viewModel;
  ImpactViewModel? _impactViewModel;

  bool get _showImpactTracker =>
      widget.showImpactTracker ?? FeatureFlags.showImpactTracker;

  @override
  void initState() {
    super.initState();
    _createViewModel();
  }

  void _createViewModel() {
    _viewModel = PublicUserProfileViewModel(
      beginProductLoad: context.read<ProductViewModel?>()?.beginProductCountRefresh,
      deletedListings: context.read<DeletedListings?>(),
      blockedUsers: context.read<BlockedUsers?>(),
      userId: widget.userId,
      repository: context.read<IPublicUserProfileRepository>(),
    )..loadProfile();

    final impactRepository = context.read<IImpactRepository?>();
    _impactViewModel = _showImpactTracker && impactRepository != null
        ? ImpactViewModel.forUser(
            repository: impactRepository,
            userId: widget.userId,
          )
        : null;
  }

  @override
  void didUpdateWidget(covariant PublicUserProfile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId ||
        oldWidget.showImpactTracker != widget.showImpactTracker) {
      _viewModel.dispose();
      _impactViewModel?.dispose();
      _createViewModel();
    }
  }

  @override
  void dispose() {
    _viewModel.dispose();
    _impactViewModel?.dispose();
    super.dispose();
  }

  Future<void> _refreshProfile() async {
    final impactViewModel = _impactViewModel;
    await Future.wait<void>([
      _viewModel.loadProfile(),
      if (impactViewModel != null) impactViewModel.loadImpact(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          title: const Text(AppStrings.publicProfileTitle),
          actions: _buildAppBarActions(context),
        ),
        body: SafeArea(
          child: RefreshIndicator(
            onRefresh: _refreshProfile,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: _buildContent(context),
            ),
          ),
        ),
        bottomNavigationBar: CherryBottomNavBar(
          selectedIndex: null,
          onItemSelected: (index) => _handleFooterTap(context, index),
          selectedColor: Theme.of(context).colorScheme.primary,
          unselectedColor: Theme.of(context).colorScheme.secondary,
        ),
      ),
    );
  }

  Future<void> _handleFooterTap(BuildContext context, int index) async {
    final protectedTab = index == CherryNavIndices.give ||
        index == CherryNavIndices.profile ||
        (FeatureFlags.showInbox && index == CherryNavIndices.inbox);
    if (protectedTab && context.read<FirebaseAuth?>()?.currentUser == null) {
      GuestLogin.show(context);
      return;
    }
    if (index == CherryNavIndices.give) {
      final posted = await showDialog<bool>(
        context: context,
        builder: (context) => const Dialog.fullscreen(child: DonationPage()),
      );
      if (posted == true && context.mounted) {
        context.read<ProfileListingsViewModel?>()?.refreshListings();
        _navigateToMainTab(context, CherryNavIndices.profile);
      }
      return;
    }

    if (FeatureFlags.showSearchNavigation && index == CherryNavIndices.search) {
      openSearch(context);
      return;
    }

    _navigateToMainTab(context, index);
  }

  void _navigateToMainTab(BuildContext context, int index) {
    final navigator = context.read<NavigationProvider?>();
    final routeNavigator = Navigator.maybeOf(context);
    if (navigator != null && navigator.selectMainTab(index, navigatorState: routeNavigator)) {
      return;
    }
    if (navigator != null && navigator.navigatorKey.currentState != null) {
      if (index == CherryNavIndices.discover) {
        navigator.navigateTo(AppRoutes.discover);
      } else if (index == CherryNavIndices.profile) {
        navigator.navigateTo(AppRoutes.myListings);
      } else {
        if (index == CherryNavIndices.home) {
          final homeViewModel = context.read<HomeViewModel?>();
          if (homeViewModel != null) {
            unawaited(homeViewModel.selectHomeCategory(null));
          }
        }
        navigator.navigateToAndRemoveUntil(AppRoutes.home, (_) => false);
      }
      return;
    }
    routeNavigator?.popUntil((route) => route.isFirst);
  }

  List<Widget> _buildAppBarActions(BuildContext context) {
    if (_viewModel.status == PublicProfileStatus.unavailable) {
      return const [];
    }
    final currentUserId = context.read<FirebaseAuth>().currentUser?.uid.trim();
    final isOwnProfile = currentUserId != null && currentUserId.isNotEmpty && currentUserId == widget.userId.trim();
    if (isOwnProfile) {
      return const [];
    }

    return [
      PopupMenuButton<_PublicProfileSafetyAction>(
        tooltip: AppStrings.productPageMoreActions,
        onSelected: (action) => _handleSafetyAction(context, action),
        itemBuilder: (context) => const [
          PopupMenuItem(
            value: _PublicProfileSafetyAction.reportUser,
            child: _PublicProfileSafetyMenuItem(
              icon: Icons.person_off_outlined,
              label: AppStrings.productPageReportSeller,
            ),
          ),
          PopupMenuItem(
            value: _PublicProfileSafetyAction.blockUser,
            child: _PublicProfileSafetyMenuItem(
              icon: Icons.block,
              label: AppStrings.productPageBlockSeller,
            ),
          ),
        ],
      ),
    ];
  }

  List<Widget> _buildContent(BuildContext context) {
    switch (_viewModel.status) {
      case PublicProfileStatus.loading:
        return const [
          Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator(semanticsLabel: AppStrings.publicProfileLoading)),
          ),
        ];
      case PublicProfileStatus.unavailable:
        return const [
          _ProfileMessage(
            icon: Icons.person_off_outlined,
            message: AppStrings.publicProfileUnavailable,
          ),
        ];
      case PublicProfileStatus.error:
        return [
          _ProfileMessage(
            icon: Icons.error_outline,
            message: AppStrings.publicProfileLoadFailed,
            onRetry: _viewModel.loadProfile,
          ),
        ];
      case PublicProfileStatus.ready:
        final user = _viewModel.user!;
        final currentUserId = context.read<FirebaseAuth?>()?.currentUser?.uid.trim();
        final isOwnProfile =
            currentUserId != null &&
            currentUserId.isNotEmpty &&
            currentUserId == widget.userId.trim();
        final ownImpactHidden =
            isOwnProfile &&
            (context.watch<ImpactViewModel?>()?.visibleOnProfile == false);
        final publicImpactViewModel = _impactViewModel;
        return [
          Center(
            child: ExcludeSemantics(
              child: ClipOval(
                child: SizedBox.square(
                  dimension: 72,
                  child: user.profileImageUrl == null
                      ? const _AvatarPlaceholder()
                      : Image.network(
                          user.profileImageUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const _AvatarPlaceholder(),
                        ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Semantics(
            header: true,
            child: Text(user.username, textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall),
          ),
          const SizedBox(height: 24),
          if (publicImpactViewModel != null && !ownImpactHidden)
            ImpactSection.publicUser(
              viewModel: publicImpactViewModel,
              title: '${user.username}\'s Donation Impact',
              padding: const EdgeInsets.only(bottom: 24),
            ),
          Semantics(
            header: true,
            child: Text(AppStrings.publicProfileListingsTitle, style: Theme.of(context).textTheme.titleMedium),
          ),
          const SizedBox(height: 12),
          if (_viewModel.products.isEmpty)
            const _ProfileMessage(
              icon: Icons.inventory_2_outlined,
              message: AppStrings.publicProfileListingsEmpty,
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                const spacing = 12.0;
                final largeText = MediaQuery.textScalerOf(context).scale(14) > 22;
                final columns = constraints.maxWidth < 300 || largeText ? 1 : 2;
                final cardWidth = (constraints.maxWidth - spacing * (columns - 1)) / columns;
                return Wrap(
                  spacing: spacing,
                  runSpacing: 16,
                  children: [
                    for (final product in _viewModel.products)
                      SizedBox(
                        key: ValueKey('public-listing-${product.id}'),
                        width: cardWidth,
                        child: SellerListingCard(
                          listing: SellerListing(
                            id: product.id,
                            name: product.name,
                            imageUrls: product.productImages,
                            price: product.price,
                          ),
                          onTap: () => context.read<ProductViewModel>().goToProductPage(product),
                        ),
                      ),
                  ],
                );
              },
            ),
          if (_viewModel.isLoadingMore)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: CircularProgressIndicator(semanticsLabel: AppStrings.publicProfileListingsLoadingMore),
              ),
            )
          else if (_viewModel.loadMoreFailed)
            _ProfileMessage(
              icon: Icons.error_outline,
              message: AppStrings.publicProfileListingsLoadMoreFailed,
              onRetry: _viewModel.loadMore,
            )
          else if (_viewModel.hasMore)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: TextButton(
                onPressed: _viewModel.loadMore,
                child: const Text(AppStrings.profileListingsLoadMore),
              ),
            ),
        ];
    }
  }

  Future<void> _handleSafetyAction(
    BuildContext context,
    _PublicProfileSafetyAction action,
  ) async {
    if (context.read<FirebaseAuth?>()?.currentUser == null) {
      GuestLogin.show(context);
      return;
    }

    switch (action) {
      case _PublicProfileSafetyAction.reportUser:
        await _submitReport(context);
        break;
      case _PublicProfileSafetyAction.blockUser:
        await _blockUser(context);
        break;
    }
  }

  Future<void> _submitReport(BuildContext context) async {
    final draft = await showReportProductSheet(
      context,
      title: AppStrings.productPageReportSellerTitle,
    );
    if (draft == null || !context.mounted) {
      return;
    }

    final result = await context.read<ProductViewModel>().reportSeller(
      widget.userId,
      reason: draft.reason,
      message: draft.message,
    );
    if (!context.mounted) {
      return;
    }

    _showSafetyResult(
      context,
      result,
      successMessage: AppStrings.productPageReportSubmitted,
      fallbackError: AppStrings.productPageReportFailed,
    );
  }

  Future<void> _blockUser(BuildContext context) async {
    final confirmed = await showBlockSellerDialog(context);
    if (!confirmed || !context.mounted) {
      return;
    }

    final result = await context.read<ProductViewModel>().blockSeller(widget.userId);
    if (!context.mounted) {
      return;
    }

    _showSafetyResult(
      context,
      result,
      successMessage: AppStrings.productPageBlockSellerSuccess,
      fallbackError: AppStrings.productPageBlockSellerFailed,
    );
    if (result.isSuccess) {
      _viewModel.markUnavailable();
      leaveBlockedSellerRoutes(context, widget.userId);
    }
  }

  void _showSafetyResult(
    BuildContext context,
    Result<void> result, {
    required String successMessage,
    required String fallbackError,
  }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result.isSuccess ? successMessage : result.error ?? fallbackError),
      ),
    );
  }
}

class _PublicProfileSafetyMenuItem extends StatelessWidget {
  const _PublicProfileSafetyMenuItem({
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 20),
      const SizedBox(width: 12),
      Text(label),
    ],
  );
}

class _AvatarPlaceholder extends StatelessWidget {
  const _AvatarPlaceholder();

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Theme.of(context).colorScheme.surfaceContainerHighest,
    child: const Icon(Icons.person_outline, size: 40),
  );
}

class _ProfileMessage extends StatelessWidget {
  final IconData icon;
  final String message;
  final VoidCallback? onRetry;

  const _ProfileMessage({required this.icon, required this.message, this.onRetry});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 24),
    child: Column(
      children: [
        ExcludeSemantics(child: Icon(icon)),
        const SizedBox(height: 12),
        Text(message, textAlign: TextAlign.center),
        if (onRetry != null) TextButton(onPressed: onRetry, child: const Text(AppStrings.retry)),
      ],
    ),
  );
}
