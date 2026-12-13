import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cherry_mvp/features/products/product_viewmodel.dart';
import 'package:cherry_mvp/features/profile/profile_page.dart';
import 'package:cherry_mvp/core/config/app_strings.dart';
import 'package:cherry_mvp/core/models/product.dart';
import 'package:cherry_mvp/core/router/nav_provider.dart';
import 'package:cherry_mvp/features/charity_page/charity_model.dart';
import 'package:cherry_mvp/features/charity_page/charity_page.dart';
import 'package:cherry_mvp/features/charity_page/charity_profile_args.dart';
import 'package:cherry_mvp/features/charity_page/charity_profile_page.dart';
import 'package:cherry_mvp/features/checkout/checkout_complete_page.dart';
import 'package:cherry_mvp/features/checkout/checkout_page.dart';
import 'package:cherry_mvp/features/checkout/pickup_point_selection_page.dart';
import 'package:cherry_mvp/features/donation/donation_page.dart';
import 'package:cherry_mvp/features/donation/postage_size_page.dart';
import 'package:cherry_mvp/features/donation/successful_upload_page.dart';
import 'package:cherry_mvp/features/discover/discover_page.dart';
import 'package:cherry_mvp/features/liked_items/liked_items_page.dart';
import 'package:cherry_mvp/features/login/guest_login.dart';
import 'package:cherry_mvp/features/login/login_page.dart';
import 'package:cherry_mvp/features/forgot_password/forgot_password_page.dart';
import 'package:cherry_mvp/features/products/product_page.dart';
import 'package:cherry_mvp/features/products/edit_listing/edit_listing_page.dart';
import 'package:cherry_mvp/features/profile/public_user_profile.dart';
import 'package:cherry_mvp/features/profile/edit_profile_page.dart';
import 'package:cherry_mvp/features/register/register_page.dart';
import 'package:cherry_mvp/features/search/widgets/category_page/category_page.dart';
import 'package:cherry_mvp/features/settings/community_rules_page.dart';
import 'package:cherry_mvp/features/settings/faq_page.dart';
import 'package:cherry_mvp/features/settings/legal_information_page.dart';
import 'package:cherry_mvp/features/settings/privacy_policy_page.dart';
import 'package:cherry_mvp/features/settings/settings_page.dart';
import 'package:cherry_mvp/features/settings/terms_and_conditions_page.dart';
import 'package:cherry_mvp/features/welcome/widgets/auth_gate.dart';
import 'package:cherry_mvp/features/welcome/widgets/post_auth_username_gate.dart';

class AppRoutes {
  static const String welcome = '/welcome';
  static const String login = '/login';
  static const String register = '/register';
  static const String forgotPassword = '/forgotPassword';
  static const String home = '/home';
  static const String chat = '/chat';
  static const String discover = '/discover';
  static const String product = '/product';
  static const String publicUserProfile = '/public-user-profile';
  static const String settingspage = '/settings';
  static const String donations = '/donations';
  static const String checkout = '/checkout';
  static const String checkoutComplete = '/checkoutComplete';
  static const String donationSuccess = '/donationSuccess';
  static const String faqsPage = '/faq';
  static const String legalInformationPage = '/legal-information';
  static const String privacyPolicyPage = '/privacy-policy';
  static const String termsAndConditionsPage = '/terms-and-conditions';
  static const String communityRulesPage = '/community-rules';
  static const String category = '/category';
  static const String charity = '/charity';
  static const String charityProfile = '/charity-profile';
  static const String postageSize = '/postageSize';
  static const String pickupPointSelector = '/pickupPointSelector';
  static const String likedItems = '/liked-items';
  static const String editProfile = '/editProfile';
  static const String editListing = '/edit-listing';
  static const String myListings = '/my-listings';

  // Seller and charity pagination cursors belong to the current session.
  static Key _sessionKey(BuildContext context) =>
      ValueKey(context.select<ProductViewModel?, int?>((model) => model?.accountStateVersion));

  static const _protected = {
    chat, settingspage, donations, checkout, checkoutComplete, donationSuccess,
    postageSize, pickupPointSelector, likedItems, editProfile, editListing, myListings,
  };

  static Route<dynamic> generateRoute(RouteSettings settings, {bool isGuest = false}) {
    if (isGuest && _protected.contains(settings.name)) {
      return MaterialPageRoute(
        settings: const RouteSettings(name: login, arguments: GuestLogin()),
        builder: (_) => const LoginPage(),
      );
    }

    switch (settings.name) {
      case welcome:
        // Keep listening for authentication changes after a navigation reset.
        return MaterialPageRoute(builder: (_) => const AuthGate());
      case login:
        return MaterialPageRoute(settings: settings, builder: (_) => const LoginPage());
      case forgotPassword:
        return MaterialPageRoute(builder: (_) => const ForgotPasswordPage());
      case register:
        return MaterialPageRoute(settings: settings, builder: (_) => const RegisterPage());
      case product:
        final productArgument = settings.arguments;
        final productArgs = productArgument is Map<String, dynamic> ? productArgument : null;
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => ProductPage(
            product: productArgument is Product ? productArgument : null,
            productId: productArgs?['productId'] as String?,
            fromOwnListings: productArgs?['fromOwnListings'] == true,
          ),
        );
      case publicUserProfile:
        final profileArgument = settings.arguments;
        final userId = NavigationProvider.publicProfileUserId(
          profileArgument is String ? profileArgument : null,
        );
        return MaterialPageRoute(
          settings: settings,
          builder: (context) => userId == null
              ? Scaffold(
                  appBar: AppBar(
                    title: const Text(AppStrings.publicProfileFallbackTitle),
                  ),
                  body: const Center(
                    child: Text(AppStrings.publicProfileUnavailable),
                  ),
                )
              : PublicUserProfile(key: _sessionKey(context), userId: userId),
        );
      case myListings:
        return MaterialPageRoute(settings: settings, builder: (_) => const ProfilePage());
      case editListing:
        final args = settings.arguments;
        final productId = args is Map ? args['productId'] : null;
        return MaterialPageRoute(
          builder: (_) => EditListingPage(productId: productId is String ? productId : ''),
        );
      case home:
        return MaterialPageRoute(builder: (_) => isGuest ? const AuthGate() : const PostAuthUsernameGate());
      case discover:
        return MaterialPageRoute(builder: (_) => DiscoverPage());
      case likedItems:
        return MaterialPageRoute(builder: (_) => const LikedItemsPage());
      case editProfile:
        return MaterialPageRoute(builder: (_) => const EditProfilePage());
      case settingspage:
        return MaterialPageRoute(builder: (_) => SettingsPage());
      case donations:
        final initialCharity = settings.arguments is Charity
            ? settings.arguments as Charity
            : null;
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => DonationPage(initialCharity: initialCharity),
        );
      case faqsPage:
        return MaterialPageRoute(builder: (_) => FaqPage());
      case legalInformationPage:
        return MaterialPageRoute(builder: (_) => const LegalInformationPage());
      case privacyPolicyPage:
        return MaterialPageRoute(builder: (_) => const PrivacyPolicyPage());
      case termsAndConditionsPage:
        return MaterialPageRoute(
          builder: (_) => const TermsAndConditionsPage(),
        );
      case communityRulesPage:
        return MaterialPageRoute(builder: (_) => const CommunityRulesPage());
      case checkout:
        return MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => CheckoutPage(),
        );
      case checkoutComplete:
        return MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => const CheckoutCompletePage(),
        );
      case donationSuccess:
        return MaterialPageRoute(builder: (_) => const SuccessfulUploadPage());
      case category:
        final args = settings.arguments as Map<String, dynamic>?;
        return MaterialPageRoute(
          builder: (_) => CategoryPage(
            selectionMode: args?['selectionMode'] ?? false,
            initialCategoryId: args?['initialCategoryId'],
          ),
        );
      case charity:
        final args = settings.arguments as Map<String, dynamic>?;
        return MaterialPageRoute(
          builder: (_) => CharityPage(
            selectionMode: args?['selectionMode'] ?? false,
            initialCharityId: args?['initialCharityId'],
          ),
        );
      case charityProfile:
        final args = CharityProfileArgs.fromRouteArgument(settings.arguments);
        return MaterialPageRoute(
          settings: settings,
          builder: (context) => args == null
              ? Scaffold(
                  appBar: AppBar(
                    title: const Text(AppStrings.charityProfileTitle),
                  ),
                  body: const Center(
                    child: Text(AppStrings.charityProfileUnavailable),
                  ),
                )
              : CharityProfilePage(key: _sessionKey(context), args: args),
        );
      case postageSize:
        final args = settings.arguments;
        final mapArgs = args is Map<String, dynamic> ? args : null;
        return MaterialPageRoute(
          builder: (_) => PostageSizePage(
            initialPostageSize: mapArgs?['initialPostageSize'],
          ),
        );
      case pickupPointSelector:
        return MaterialPageRoute(
          builder: (_) => const PickupPointSelectionPage(),
        );
      default:
        return MaterialPageRoute(
          builder: (_) => Scaffold(
            body: Center(child: Text('No route defined for ${settings.name}')),
          ),
        );
    }
  }
}
