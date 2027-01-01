import 'dart:async';

import 'package:cherry_mvp/features/login/guest_login.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:cherry_mvp/features/discover/discover_page.dart';
import 'package:cherry_mvp/features/categories/category_picker.dart';
import 'package:cherry_mvp/features/home/home_viewmodel.dart';
import 'package:cherry_mvp/features/search/widgets/search.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cherry_mvp/core/config/feature_flags.dart';
import 'package:cherry_mvp/core/router/nav_provider.dart';
import 'package:cherry_mvp/features/donation/donation_page.dart';
import 'package:cherry_mvp/features/home/widgets/bottom_nav_bar.dart';
import 'package:cherry_mvp/features/home/widgets/home_screen.dart';
import 'package:cherry_mvp/features/notifications/notifications_page.dart';
import 'package:cherry_mvp/features/notifications/models/notification_item.dart';
import 'package:cherry_mvp/features/notifications/notifications_view_model.dart';
import 'package:cherry_mvp/features/orders/orders_page.dart';
import 'package:cherry_mvp/features/sales/sales_page.dart';
import 'package:cherry_mvp/features/sales/sales_view_model.dart';
import 'package:cherry_mvp/features/orders/widgets/delivery_reminder_host.dart';
import 'package:cherry_mvp/features/profile/profile_page.dart';
import 'package:cherry_mvp/features/profile/profile_listings_view_model.dart';
import 'package:cherry_mvp/core/services/push_notification_service.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, this.deliveryTimer});

  final Widget? deliveryTimer;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const int _homePageIndex = 0;
  static const int _discoverPageIndex = 1;
  static const int _inboxPageIndex = 2;
  static const int _profilePageIndex = FeatureFlags.showInbox ? 3 : 2;

  int _selectedIndex = CherryNavIndices.home;
  int _lastPublicPageIndex = _homePageIndex;
  bool _showOrders = false;
  bool _showSales = false;
  final _discoverNavigator = GlobalKey<NavigatorState>();
  final PageController _pageController = PageController();
  final GlobalKey<HomeScreenState> _homeScreenKey =
      GlobalKey<HomeScreenState>();
  NavigationProvider? _navigationProvider;
  PushNotificationService? _pushNotificationService;
  StreamSubscription<RemoteMessage>? _notificationTapSubscription;
  StreamSubscription<RemoteMessage>? _foregroundNotificationSubscription;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nextNavigator = context.read<NavigationProvider?>();
    if (_navigationProvider != nextNavigator) {
      _navigationProvider?.unregisterMainTabSelector(_onItemTapped);
      _navigationProvider = nextNavigator;
      _navigationProvider?.registerMainTabSelector(_onItemTapped);
    }

    final nextPushNotifications = context.read<PushNotificationService?>();
    if (_pushNotificationService != nextPushNotifications) {
      _notificationTapSubscription?.cancel();
      _foregroundNotificationSubscription?.cancel();
      _pushNotificationService = nextPushNotifications;
      if (nextPushNotifications != null) {
        _notificationTapSubscription = nextPushNotifications.notificationTaps.listen(_handleNotificationMessage);
        _foregroundNotificationSubscription = nextPushNotifications.foregroundMessages.listen(
          _showForegroundNotification,
        );
        final pendingMessage = nextPushNotifications.takePendingInitialMessage();
        if (pendingMessage != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _handleNotificationMessage(pendingMessage);
          });
        }
      }
    }
  }

  void _handleNotificationMessage(RemoteMessage message) {
    if (!mounted || context.read<FirebaseAuth>().currentUser == null) return;
    _openNotificationDestination(message.data);
  }

  void _showForegroundNotification(RemoteMessage message) {
    if (!mounted || context.read<FirebaseAuth>().currentUser == null) return;
    final notifications = context.read<NotificationsViewModel?>();
    if (notifications != null) unawaited(notifications.loadNotifications());
    final notification = message.notification;
    final title = notification?.title ?? message.data['title']?.toString() ?? 'New notification';
    final body = notification?.body ?? message.data['body']?.toString() ?? '';
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(body.isEmpty ? title : '$title\n$body'),
        action: SnackBarAction(
          label: 'View',
          onPressed: () => _openNotificationDestination(message.data),
        ),
      ),
    );
  }

  void _handleInboxNotificationTap(NotificationItem notification) {
    _openNotificationDestination(notification.data);
  }

  void _openNotificationDestination(Map<String, dynamic> data) {
    final orderId = data['orderId']?.toString();
    if (orderId != null && orderId.isNotEmpty) {
      _onItemTapped(CherryNavIndices.profile);
      _openOrders();
      return;
    }
    if (FeatureFlags.showInbox) {
      _onItemTapped(CherryNavIndices.inbox);
    }
  }

  void _openOrders() {
    setState(() {
      _showOrders = true;
      _showSales = false;
    });
  }

  void _openSales() {
    setState(() {
      _showSales = true;
      _showOrders = false;
    });
  }

  void _showProfileRoot() {
    if (_showOrders || _showSales) {
      setState(() {
        _showOrders = false;
        _showSales = false;
      });
    }
  }

  void _onItemTapped(int index) async {
    final isGuest = context.read<FirebaseAuth>().currentUser == null;
    final protectedTab =
        index == CherryNavIndices.give ||
        index == CherryNavIndices.profile ||
        (FeatureFlags.showInbox && index == CherryNavIndices.inbox);
    if (isGuest && protectedTab) {
      if (mounted) GuestLogin.show(context);
      return;
    }
    if (index == CherryNavIndices.home) {
      _showProfileRoot();
      _pageController.jumpToPage(_homePageIndex);
      unawaited(context.read<HomeViewModel>().selectHomeCategory(null));
      _homeScreenKey.currentState?.scrollToTop();
      DeliveryReminderHost.setHomeSelected(context, true);
      return;
    }

    if (index == CherryNavIndices.discover) {
      _showProfileRoot();
      DeliveryReminderHost.setHomeSelected(context, false);
      _pageController.jumpToPage(_discoverPageIndex);
      return;
    }

    if (FeatureFlags.showInbox && index == CherryNavIndices.inbox) {
      _showProfileRoot();
      DeliveryReminderHost.setHomeSelected(context, false);
      _pageController.jumpToPage(_inboxPageIndex);
      return;
    }

    if (index == CherryNavIndices.give) {
      final posted = await showDialog<bool>(
        context: context,
        builder: (context) => Dialog.fullscreen(child: DonationPage()),
      );
      if (posted == true && mounted) {
        _onItemTapped(CherryNavIndices.profile);
      }
      return;
    }

    if (FeatureFlags.showSearchNavigation && index == CherryNavIndices.search) {
      openSearch(context);
      return;
    }

    if (index == CherryNavIndices.profile) {
      if (_showOrders || _showSales) {
        _showProfileRoot();
      }
      if (_selectedIndex == CherryNavIndices.profile) {
        context.read<ProfileListingsViewModel>().refreshListings();
      }
      DeliveryReminderHost.setHomeSelected(context, false);
      _pageController.jumpToPage(_profilePageIndex);
    }
  }

  void _onPageChanged(int index) {
    final isProtectedPage =
        index == _profilePageIndex ||
        (FeatureFlags.showInbox && index == _inboxPageIndex);
    final isGuest = context.read<FirebaseAuth>().currentUser == null;
    if (isGuest && isProtectedPage) {
      _restorePublicPageAndPrompt();
      return;
    }

    if (_selectedIndex == CherryNavIndices.discover && index != _discoverPageIndex) {
      // Search is shared with Home. Close results but keep the category trail.
      _discoverNavigator.currentState?.popUntil(
        (route) => route.isFirst || route.settings.name == discoverCategoryRoute,
      );
    }

    var nextSelectedIndex = CherryNavIndices.home;
    if (index == _discoverPageIndex) {
      nextSelectedIndex = CherryNavIndices.discover;
      _lastPublicPageIndex = _discoverPageIndex;
    } else if (index == _homePageIndex) {
      _lastPublicPageIndex = _homePageIndex;
    } else if (index == _profilePageIndex) {
      nextSelectedIndex = CherryNavIndices.profile;
      context.read<ProfileListingsViewModel>().refreshListings();
    } else if (FeatureFlags.showInbox && index == _inboxPageIndex) {
      nextSelectedIndex = CherryNavIndices.inbox;
    }

    setState(() {
      _selectedIndex = nextSelectedIndex;
      if (index != _profilePageIndex) {
        _showOrders = false;
        _showSales = false;
      }
    });
    DeliveryReminderHost.setHomeSelected(context, index == _homePageIndex);
  }

  Future<void> _restorePublicPageAndPrompt() async {
    final publicPageIndex = _lastPublicPageIndex;
    if (_pageController.hasClients && _pageController.page != publicPageIndex) {
      _pageController.jumpToPage(publicPageIndex);
    }
    if (mounted) {
      GuestLogin.show(context);
    }
  }

  @override
  void dispose() {
    _notificationTapSubscription?.cancel();
    _foregroundNotificationSubscription?.cancel();
    _navigationProvider?.unregisterMainTabSelector(_onItemTapped);
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isGuest = context.read<FirebaseAuth>().currentUser == null;
    return PopScope(
      canPop: !_showOrders && !_showSales,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && (_showOrders || _showSales)) {
          _showProfileRoot();
        }
      },
      child: Scaffold(
        body: PageView(
          controller: _pageController,
          onPageChanged: _onPageChanged,
          children: [
            HomeScreen(
              key: _homeScreenKey,
              onOpenDiscover: () => _onItemTapped(CherryNavIndices.discover),
            ),
            if (FeatureFlags.listingCategories)
              DiscoverTab(active: _selectedIndex == CherryNavIndices.discover, navigatorKey: _discoverNavigator)
            else
              const DiscoverPage(showBackButton: false),
            if (FeatureFlags.showInbox)
              if (isGuest)
                const _GuestProtectedTabPage()
              else
                NotificationsPage(onNotificationTap: _handleInboxNotificationTap),
            if (isGuest)
              const _GuestProtectedTabPage()
            else
              Stack(
              fit: StackFit.expand,
              children: [
                Offstage(
                  offstage: _showOrders || _showSales,
                  child: TickerMode(
                    enabled: !_showOrders && !_showSales,
                    child: ProfilePage(
                      onOrdersPressed: _openOrders,
                      onSalesPressed: _openSales,
                      onTabSelected: _onItemTapped,
                    ),
                  ),
                ),
                if (_showOrders) MyOrdersPage(onBack: _showProfileRoot),
                if (_showSales)
                  ChangeNotifierProvider.value(
                    value: context.read<SalesViewModel>(),
                    child: SalesPage(onBack: _showProfileRoot),
                  ),
              ],
            ),
          ],
        ),
        floatingActionButton: _selectedIndex == CherryNavIndices.home
            ? widget.deliveryTimer
            : null,
        bottomNavigationBar: CherryBottomNavBar(
          selectedIndex: _selectedIndex,
          onItemSelected: _onItemTapped,
          selectedColor: Theme.of(context).colorScheme.primary,
          unselectedColor: Theme.of(context).colorScheme.secondary,
        ),
      ),
    );
  }
}

class _GuestProtectedTabPage extends StatelessWidget {
  const _GuestProtectedTabPage();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: SizedBox.shrink(),
    );
  }
}
