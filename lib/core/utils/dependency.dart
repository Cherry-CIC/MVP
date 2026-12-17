import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cherry_mvp/core/router/router.dart';
import 'package:cherry_mvp/core/services/app_info_provider.dart';
import 'package:cherry_mvp/core/services/services.dart';
import 'package:cherry_mvp/core/theme/theme_notifier.dart';
import 'package:cherry_mvp/features/auth/auth_view_model.dart';
import 'package:cherry_mvp/features/categories/category_repository.dart';
import 'package:cherry_mvp/features/categories/category_view_model.dart';
import 'package:cherry_mvp/features/charity_page/charity_profile_repository.dart';
import 'package:cherry_mvp/features/charity_page/charity_repository.dart';
import 'package:cherry_mvp/features/charity_page/charity_viewmodel.dart';
import 'package:cherry_mvp/features/checkout/checkout_repository.dart';
import 'package:cherry_mvp/features/checkout/checkout_view_model.dart';
import 'package:cherry_mvp/features/discover/discover_repository.dart';
import 'package:cherry_mvp/features/discover/discover_viewmodel.dart';
import 'package:cherry_mvp/features/donation/donation_repository.dart';
import 'package:cherry_mvp/features/donation/donation_view_model.dart';
import 'package:cherry_mvp/features/home/home_repository.dart';
import 'package:cherry_mvp/features/home/home_viewmodel.dart';
import 'package:cherry_mvp/features/login/login_repository.dart';
import 'package:cherry_mvp/features/login/login_viewmodel.dart';
import 'package:cherry_mvp/features/forgot_password/forgot_password_repository.dart';
import 'package:cherry_mvp/features/forgot_password/forgot_password_viewmodel.dart';
import 'package:cherry_mvp/features/impact/impact_repository.dart';
import 'package:cherry_mvp/features/impact/impact_view_model.dart';
import 'package:cherry_mvp/features/orders/orders_repository.dart';
import 'package:cherry_mvp/features/orders/orders_view_model.dart';
import 'package:cherry_mvp/features/sales/sales_repository.dart';
import 'package:cherry_mvp/features/sales/sales_view_model.dart';
import 'package:cherry_mvp/features/notifications/notifications_repository.dart';
import 'package:cherry_mvp/features/notifications/notifications_view_model.dart';
import 'package:cherry_mvp/features/products/blocked_users.dart';
import 'package:cherry_mvp/features/products/product_repository.dart';
import 'package:cherry_mvp/features/products/deleted_listings.dart';
import 'package:cherry_mvp/features/products/delete_listing_view_model.dart';
import 'package:cherry_mvp/features/products/edit_listing/edit_listing_repository.dart';
import 'package:cherry_mvp/features/products/product_viewmodel.dart';
import 'package:cherry_mvp/features/products/safety_repository.dart';
import 'package:cherry_mvp/features/profile/edit_profile_repository.dart';
import 'package:cherry_mvp/features/profile/edit_profile_view_model.dart';
import 'package:cherry_mvp/features/profile/profile_listings_repository.dart';
import 'package:cherry_mvp/features/profile/profile_listings_view_model.dart';
import 'package:cherry_mvp/features/profile/public_user_profile_repository.dart';
import 'package:cherry_mvp/features/register/register_repository.dart';
import 'package:cherry_mvp/features/register/register_viewmodel.dart';
import 'package:cherry_mvp/features/search/charity_search.dart';
import 'package:cherry_mvp/features/search/recent_searches_store.dart';
import 'package:cherry_mvp/features/search/search_repository.dart';
import 'package:cherry_mvp/features/search/search_viewmodel.dart';

List<SingleChildWidget> buildProviders(SharedPreferences prefs) {
  // Configuration flag - reads from environment variable
  final bool useMockData = dotenv.env['USE_MOCK_DATA'] == 'true';
  return [
    Provider<FirebaseAuth>(create: (_) => FirebaseAuth.instance),
    Provider<FirebaseFirestore>(create: (_) => FirebaseFirestore.instance),
    Provider(create: (_) => NavigationProvider()),
    ChangeNotifierProvider(create: (_) => ThemeNotifier(prefs)),

    ChangeNotifierProvider(create: (_) => DeletedListings()),

    // Add API Service
    Provider<ApiService>(
      create: (context) => DioApiService(
        firebaseAuth: Provider.of<FirebaseAuth>(context, listen: false),
      ),
    ),
    Provider<PushNotificationService>(
      create: (context) => PushNotificationService(
        apiService: context.read<ApiService>(),
        firebaseAuth: context.read<FirebaseAuth>(),
      ),
      dispose: (_, service) => service.dispose(),
    ),
    Provider<SafetyRepository>(
      create: (context) =>
          SafetyRepository(Provider.of<ApiService>(context, listen: false)),
    ),
    ChangeNotifierProvider<BlockedUsers>(
      create: (context) {
        final safetyRepository = context.read<SafetyRepository>();
        final firebaseAuth = context.read<FirebaseAuth>();
        return BlockedUsers(
          fetchBlockedUsers: safetyRepository.fetchBlockedUsers,
          currentUserIdProvider: () => firebaseAuth.currentUser?.uid,
        );
      },
    ),

    Provider<FirebaseAuthService>(
      create: (context) => FirebaseAuthService(
        firebaseAuth: Provider.of<FirebaseAuth>(context, listen: false),
      ),
    ),
    Provider<FirestoreService>(
      create: (context) => FirestoreService(
        firebaseFirestore: Provider.of<FirebaseFirestore>(
          context,
          listen: false,
        ),
        prefs: prefs,
        firebaseAuth: FirebaseAuth.instance,
      ),
    ),
    Provider<StorageProvider>(
      create: (_) => StorageProvider(firebaseStorage: FirebaseStorage.instance),
    ),
    Provider<LoginRepository>(
      create: (context) => LoginRepository(
        Provider.of<FirebaseAuthService>(context, listen: false),
        Provider.of<FirestoreService>(context, listen: false),
      ),
    ),
    Provider<ForgotPasswordRepository>(
      create: (context) => ForgotPasswordRepository(
        Provider.of<FirebaseAuthService>(context, listen: false),
      ),
    ),
    Provider<RegisterRepository>(
      create: (context) => RegisterRepository(
        Provider.of<FirebaseAuthService>(context, listen: false),
        Provider.of<FirestoreService>(context, listen: false),
        Provider.of<StorageProvider>(context, listen: false),
      ),
    ),

    Provider<IHomeRepository>(
      create: (context) {
        final firebaseAuth = Provider.of<FirebaseAuth>(context, listen: false);
        if (useMockData) {
          return HomeRepositoryMock(
            currentUserIdProvider: () => firebaseAuth.currentUser?.uid,
          );
        } else {
          return HomeRepository(
            Provider.of<ApiService>(context, listen: false),
            currentUserIdProvider: () => firebaseAuth.currentUser?.uid,
            guestBrowsingEnabled: true,
          );
        }
      },
    ),
    Provider<DiscoverRepository>(create: (context) => DiscoverRepository()),
    Provider<CharitySearch>(
      create: (context) =>
          CharitySearch(discoverRepository: context.read<DiscoverRepository>()),
    ),
    Provider<ProductRepository>(
      create: (context) => ProductRepository(
        context.read<ApiService>(),
        deletedListings: context.read<DeletedListings>(),
        blockedUsers: context.read<BlockedUsers>(),
        firebaseAuth: context.read<FirebaseAuth>(),
        guestBrowsingEnabled: true,
      ),
    ),
    Provider<IEditListingRepository>(
      create: (context) => EditListingRepository(
        apiService: context.read<ApiService>(),
        productRepository: context.read<ProductRepository>(),
        storageProvider: context.read<StorageProvider>(),
        currentUserId: () => context.read<FirebaseAuth>().currentUser?.uid,
      ),
    ),
    Provider<IDonationRepository>(
      create: (context) {
        if (useMockData) {
          return MockDonationRepository();
        } else {
          return DonationRepository(
            apiService: Provider.of<ApiService>(context, listen: false),
            storageProvider: Provider.of<StorageProvider>(
              context,
              listen: false,
            ),
            firebaseAuth: Provider.of<FirebaseAuth>(context, listen: false),
          );
        }
      },
    ),
    Provider<ICategoryRepository>(
      create: (context) {
        return CategoryRepository(
          Provider.of<ApiService>(context, listen: false),
        );
      },
    ),
    Provider<ICheckoutRepository>(
      create: (context) {
        return CheckoutRepository(
          Provider.of<ApiService>(context, listen: false),
        );
      },
    ),
    Provider<IOrdersRepository>(
      create: (context) =>
          OrdersRepository(Provider.of<ApiService>(context, listen: false)),
    ),
    Provider<ISalesRepository>(
      create: (context) => SalesRepository(Provider.of<ApiService>(context, listen: false)),
    ),
    Provider<IImpactRepository>(
      create: (context) => ImpactRepository(Provider.of<ApiService>(context, listen: false)),
    ),
    Provider<IProfileListingsRepository>(
      create: (context) => ProfileListingsRepository(
        Provider.of<ApiService>(context, listen: false),
      ),
    ),
    Provider<IPublicUserProfileRepository>(
      create: (context) => PublicUserProfileRepository(
        Provider.of<ApiService>(context, listen: false),
        blockedUsers: context.read<BlockedUsers>(),
      ),
    ),
    Provider<IEditProfileRepository>(
      create: (context) => EditProfileRepository(
        context.read<ApiService>(),
        context.read<StorageProvider>(),
        context.read<FirebaseAuth>(),
        context.read<FirebaseFirestore>(),
      ),
    ),
    Provider<ICharityRepository>(
      create: (context) {
        if (useMockData) {
          return CharityRepositoryMock();
        } else {
          return CharityRepository(
            Provider.of<ApiService>(context, listen: false),
          );
        }
      },
    ),
    Provider<ICharityProfileRepository>(
      create: (context) => CharityProfileRepository(
        Provider.of<ApiService>(context, listen: false),
        firebaseAuth: Provider.of<FirebaseAuth>(context, listen: false),
        guestBrowsingEnabled: true,
      ),
    ),
    ChangeNotifierProvider<LoginViewModel>(
      create: (context) => LoginViewModel(
        loginRepository: Provider.of<LoginRepository>(context, listen: false),
        navigator: Provider.of<NavigationProvider>(context, listen: false),
      ),
    ),
    ChangeNotifierProvider<ForgotPasswordViewModel>(
      create: (context) => ForgotPasswordViewModel(
        forgotPasswordRepository: Provider.of<ForgotPasswordRepository>(
          context,
          listen: false,
        ),
        navigator: Provider.of<NavigationProvider>(context, listen: false),
      ),
    ),
    ChangeNotifierProvider<RegisterViewModel>(
      create: (context) => RegisterViewModel(
        registerRepository: Provider.of<RegisterRepository>(
          context,
          listen: false,
        ),
        navigator: Provider.of<NavigationProvider>(context, listen: false),
      ),
    ),
    ChangeNotifierProvider<ProductViewModel>(
      create: (context) => ProductViewModel(
        deletedListings: context.read<DeletedListings>(),
        blockedUsers: context.read<BlockedUsers>(),
        productRepository: Provider.of<ProductRepository>(
          context,
          listen: false,
        ),
        safetyRepository: Provider.of<SafetyRepository>(context, listen: false),
        navigator: Provider.of<NavigationProvider>(context, listen: false),
        currentUserIdProvider: () =>
            Provider.of<FirebaseAuth>(context, listen: false).currentUser?.uid,
      ),
    ),
    ChangeNotifierProvider<HomeViewModel>(
      create: (context) {
        final productViewModel = Provider.of<ProductViewModel>(
          context,
          listen: false,
        );
        final firebaseAuth = Provider.of<FirebaseAuth>(context, listen: false);
        return HomeViewModel(
          deletedListings: context.read<DeletedListings>(),
          blockedUsers: context.read<BlockedUsers>(),
          homeRepository: Provider.of<IHomeRepository>(context, listen: false),
          beginProductLoad: productViewModel.beginProductCountRefresh,
          recentSearchesStore: RecentSearchesStore(
            prefs: prefs,
            currentUserIdProvider: () => firebaseAuth.currentUser?.uid,
          ),
        );
      },
    ),
    Provider<SearchRepository>(create: (context) => SearchRepository()),
    ChangeNotifierProvider<SearchViewModel>(
      create: (context) => SearchViewModel(
        searchRepository: Provider.of<SearchRepository>(context, listen: false),
      ),
    ),
    ChangeNotifierProvider<DiscoverViewModel>(
      create: (context) => DiscoverViewModel(
        discoverRepository: Provider.of<DiscoverRepository>(
          context,
          listen: false,
        ),
      ),
    ),
    ChangeNotifierProvider<DonationViewModel>(
      create: (context) => DonationViewModel(
        donationRepository: Provider.of<IDonationRepository>(
          context,
          listen: false,
        ),
        navigator: Provider.of<NavigationProvider>(context, listen: false),
      ),
    ),
    ChangeNotifierProvider<CategoryViewModel>(
      create: (context) => CategoryViewModel(
        categoryRepository: Provider.of<ICategoryRepository>(
          context,
          listen: false,
        ),
        navigator: Provider.of<NavigationProvider>(context, listen: false),
      ),
    ),

    ChangeNotifierProvider<CheckoutViewModel>(
      create: (context) => CheckoutViewModel(
        checkoutRepository: Provider.of<ICheckoutRepository>(
          context,
          listen: false,
        ),
        navigator: Provider.of<NavigationProvider>(context, listen: false),
        donationRepository: Provider.of<IDonationRepository>(
          context,
          listen: false,
        ),
        currentUserIdProvider: () =>
            Provider.of<FirebaseAuth>(context, listen: false).currentUser?.uid,
      ),
    ),
    ChangeNotifierProvider<CharityViewModel>(
      create: (context) => CharityViewModel(
        charityRepository: Provider.of<ICharityRepository>(
          context,
          listen: false,
        ),
        navigator: Provider.of<NavigationProvider>(context, listen: false),
      ),
    ),
    ChangeNotifierProvider<OrdersViewModel>(
      create: (context) => OrdersViewModel(
        repository: Provider.of<IOrdersRepository>(context, listen: false),
      ),
    ),
    ChangeNotifierProvider<ImpactViewModel>(
      create: (context) => ImpactViewModel(
        repository: Provider.of<IImpactRepository>(context, listen: false),
        orderUpdates: Provider.of<OrdersViewModel>(
          context,
          listen: false,
        ).resolvedOrders,
      ),
    ),
    ChangeNotifierProvider<SalesViewModel>(
      create: (context) => SalesViewModel(
        repository: Provider.of<ISalesRepository>(context, listen: false),
      ),
    ),
    Provider<INotificationsRepository>(
      create: (context) => NotificationsRepository(context.read<ApiService>()),
    ),
    ChangeNotifierProvider<NotificationsViewModel>(
      create: (context) => NotificationsViewModel(
        repository: context.read<INotificationsRepository>(),
      ),
    ),
    ChangeNotifierProvider<ProfileListingsViewModel>(
      create: (context) => ProfileListingsViewModel(
        deletedListings: context.read<DeletedListings>(),
        currentUserIdProvider: () =>
            context.read<FirebaseAuth>().currentUser?.uid,
        repository: Provider.of<IProfileListingsRepository>(
          context,
          listen: false,
        ),
      ),
    ),
    ChangeNotifierProvider<DeleteListingViewModel>(
      lazy: false,
      create: (context) {
        final auth = context.read<FirebaseAuth>();
        final profile = context.read<ProfileListingsViewModel>();
        final products = context.read<ProductViewModel>();
        final home = context.read<HomeViewModel>();
        final blockedUsers = context.read<BlockedUsers>();
        final notifications = context.read<NotificationsViewModel>();
        final impact = context.read<ImpactViewModel>();
        return DeleteListingViewModel(
          repository: context.read<ProductRepository>(),
          deletedListings: context.read<DeletedListings>(),
          currentUserId: () => auth.currentUser?.uid,
          accountChanges: auth
              .authStateChanges()
              .map((user) => user?.uid)
              .distinct(),
          onAccountChanged: () {
            // Invalidate even if the user switched away and back before this
            // notification: those earlier requests still belong to an old session.
            profile.clearListings();
            profile.updateCurrentAccount();
            products.clearUserState();
            blockedUsers.clear();
            home.clearForAccountChange();
            notifications.clearForAccountChange();
            impact.clear();
            if (auth.currentUser != null) {
              unawaited(blockedUsers.ensureHydrated());
              unawaited(profile.loadInitialListings());
              if (impact.hasMountedSections) {
                unawaited(impact.loadImpact());
              }
            }
          },
        );
      },
    ),
    ChangeNotifierProvider<EditProfileViewModel>(
      create: (context) => EditProfileViewModel(
        repository: Provider.of<IEditProfileRepository>(context, listen: false),
      ),
    ),
    // Logout provider
    ChangeNotifierProvider<AuthViewModel>(
      create: (context) => AuthViewModel(
        loginRepository: Provider.of<LoginRepository>(context, listen: false),
        navigator: Provider.of<NavigationProvider>(context, listen: false),
        firebaseAuth: Provider.of<FirebaseAuth>(context, listen: false),
        firestore: Provider.of<FirebaseFirestore>(context, listen: false),
        apiService: Provider.of<ApiService>(context, listen: false),
        pushNotificationService: Provider.of<PushNotificationService>(context, listen: false),
        clearUserState: () {
          Provider.of<ProductViewModel>(
            context,
            listen: false,
          ).clearUserState();
          Provider.of<BlockedUsers>(context, listen: false).clear();
          Provider.of<HomeViewModel>(context, listen: false).clearForAccountChange();
          Provider.of<NotificationsViewModel>(context, listen: false).clearForAccountChange();
          Provider.of<ImpactViewModel>(context, listen: false).clear();
        },
      ),
    ),
    ChangeNotifierProvider<AppInfoProvider>(create: (_) => AppInfoProvider()),
  ];
}
