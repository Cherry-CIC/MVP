import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cherry_mvp/core/config/config.dart';
import 'package:cherry_mvp/core/models/user_section.dart';
import 'package:cherry_mvp/core/router/router.dart';
import 'package:cherry_mvp/features/home/widgets/bottom_nav_bar.dart';
import 'package:cherry_mvp/features/profile/profile_listings_view_model.dart';
import 'package:cherry_mvp/features/profile/widgets/donation_impact_tracker.dart';
import 'package:cherry_mvp/features/profile/widgets/profile_listings_section.dart';
import 'package:cherry_mvp/features/profile/widgets/user_activity_cards.dart';
import 'package:cherry_mvp/features/profile/widgets/user_information_section.dart';
import 'package:cherry_mvp/features/profile/widgets/user_order_details.dart';
import 'package:cherry_mvp/features/impact/impact_view_model.dart';
import 'package:cherry_mvp/features/impact/widgets/impact_section.dart';
import 'package:cherry_mvp/features/sales/sales_view_model.dart';

import '../auth/auth_view_model.dart';

class ProfilePage extends StatefulWidget {
  final VoidCallback? onOrdersPressed;
  final VoidCallback? onSalesPressed;
  final ValueChanged<int>? onTabSelected;
  final bool? showImpactTracker;

  const ProfilePage({
    super.key,
    this.onOrdersPressed,
    this.onSalesPressed,
    this.onTabSelected,
    this.showImpactTracker,
  });

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  bool get _showImpactTracker =>
      widget.showImpactTracker ?? FeatureFlags.showImpactTracker;
  final ScrollController _scrollController = ScrollController();
  ProfileListingsViewModel? _listingsViewModel;
  SalesViewModel? _salesViewModel;
  bool _hasInitialisedListings = false;
  bool _hasInitialisedSales = false;

  final List<Color> charityColors = [
    Colors.red,
    Colors.blue,
    Colors.green,
    Colors.orange,
  ];

  final List<double> charityValues = [40, 30, 20, 10];

  final List<String> charityLabels = [
    'Charity A',
    'Charity B',
    'Charity C',
    'Charity D',
  ];

  final Map<String, dynamic> userInfoMap = {
    'username': AppStrings.profileUserInfoUsername,
    'location': AppStrings.profileUserInfoLocation,
    'reviewsCount': 0,
    'followersCount': 0,
    'followingCount': 0,
    'rating': 0.0,
    'awards': 0,
    'hasBuyerDiscounts': FeatureFlags.showDonorDiscounts,
  };
  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_loadMoreListingsNearEnd);

    Future.microtask(() async {
      if (mounted) {
        await context.read<AuthViewModel>().loadCurrentUser();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _listingsViewModel = context.read<ProfileListingsViewModel>();
    _salesViewModel = context.read<SalesViewModel?>();

    if (!_hasInitialisedListings) {
      _hasInitialisedListings = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _listingsViewModel?.loadInitialListings();
        }
      });
    }

    if (!_hasInitialisedSales) {
      _hasInitialisedSales = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _salesViewModel?.loadSales();
        }
      });
    }
  }

  void _loadMoreListingsNearEnd() {
    if (!_scrollController.hasClients) {
      return;
    }

    const loadMoreThreshold = 240.0;
    if (_scrollController.position.extentAfter < loadMoreThreshold) {
      _listingsViewModel?.loadMoreListings();
    }
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_loadMoreListingsNearEnd)
      ..dispose();
    _listingsViewModel?.clearListings(notify: false);
    super.dispose();
  }

  Future<void> _refreshProfile() async {
    final impactViewModel =
        _showImpactTracker ? context.read<ImpactViewModel?>() : null;
    await Future.wait<void>([
      context.read<ProfileListingsViewModel>().refreshListings(),
      if (impactViewModel != null) impactViewModel.loadImpact(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    void navigateToSettings() {
      final navigator = Provider.of<NavigationProvider>(context, listen: false);
      navigator.navigateTo(AppRoutes.settingspage);
    }

    Future<void> navigateToLikedItems() async {
      final navigator = Provider.of<NavigationProvider>(context, listen: false);
      final selectedTab = await navigator.navigateTo(AppRoutes.likedItems);
      if (selectedTab is int && mounted) {
        if (widget.onTabSelected != null) {
          widget.onTabSelected!(selectedTab);
        } else if (selectedTab == CherryNavIndices.discover) {
          navigator.navigateTo(AppRoutes.discover);
        }
      }
    }

    void navigateToEditProfile() {
      final navigator = Provider.of<NavigationProvider>(context, listen: false);
      navigator.navigateTo(AppRoutes.editProfile);
    }

    return Scaffold(
      //profile header
      appBar: AppBar(
        centerTitle: true,
        title: Text(AppStrings.profileUserInfoTitle),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refreshProfile,
          child: SingleChildScrollView(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                //user information section
                UserInformationSection(
                  userInformationSection: UserInformation.fromJson(userInfoMap),
                  onSettingsPressed: () {
                    navigateToSettings();
                  },
                  onProfilePressed: navigateToEditProfile,
                ),
                if (FeatureFlags.showProfileShortcutCards || FeatureFlags.showDonorDiscounts)
                  Consumer<SalesViewModel?>(
                    builder: (context, salesViewModel, _) => UserOrderDetails(
                      onOrdersPressed: widget.onOrdersPressed,
                      onSalesPressed: widget.onSalesPressed,
                      onLikedPressed: navigateToLikedItems,
                      showSales: salesViewModel?.sales.isNotEmpty ?? false,
                    ),
                  ),
                ProfileListingsSection(
                  onCreateListing: () async {
                    final posted = await context.read<NavigationProvider>().navigateTo(
                      AppRoutes.donations,
                    );
                    if (posted == true && mounted) {
                      _listingsViewModel?.refreshListings();
                    }
                  },
                ),
                if (_showImpactTracker) ...[
                  const SizedBox(height: 16),
                  const ImpactSection(),
                  const SizedBox(height: 24),
                ],
                if (FeatureFlags.showImpactSummaries) ...[
                  SizedBox(height: 16),
                  DonationChart(
                    totalAmount: 365.00,
                    donations: {
                      'BHF': 183,
                      'Samaritans': 92,
                      'Cancer Research': 47,
                      'RNLI': 43,
                    },
                    colors: {
                      'BHF': AppColors.red,
                      'Samaritans': AppColors.pink,
                      'Cancer Research': AppColors.green, //pink
                      'RNLI': AppColors.purple, //blue
                    },
                  ),
                  SizedBox(height: 24),
                ],
                if (FeatureFlags.showProfileStats) ...[
                  SizedBox(
                    height: 96,
                    child: Row(
                      children: [
                        Expanded(
                          child: UserActivityCards(
                            title: AppStrings.profileUserActivityBought,
                            value: '0',
                          ),
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: UserActivityCards(
                            title: AppStrings.profileUserActivitySold,
                            value: '0',
                          ),
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: UserActivityCards(
                            title: AppStrings.profileUserActivityTotal,
                            value: '0',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
                if (FeatureFlags.showDeferredControls)
                  SizedBox(
                    height: 56,
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () {},
                      child: Text(AppStrings.share),
                    ),
                  ),
                SizedBox(height: MediaQuery.of(context).padding.bottom + 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
