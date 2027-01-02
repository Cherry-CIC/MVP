import 'package:cherry_mvp/core/router/nav_routes.dart';
import 'package:cherry_mvp/features/auth/auth_view_model.dart';
import 'package:cherry_mvp/features/auth/username_setup_page.dart';
import 'package:cherry_mvp/features/charity_page/charity_model.dart';
import 'package:cherry_mvp/features/products/product_viewmodel.dart';
import 'package:cherry_mvp/features/welcome/widgets/post_auth_username_gate.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// The route owns the request. Back discards it, including during registration.
class GuestLogin {
  const GuestLogin({this.productId, this.charity});

  final String? productId;
  final Charity? charity;

  static GuestLogin? from(BuildContext context) {
    final args = ModalRoute.of(context)?.settings.arguments;
    return args is GuestLogin ? args : null;
  }

  static void show(BuildContext context, {String? productId, Charity? charity}) {
    if (ModalRoute.of(context)?.isCurrent != true) return;
    Navigator.of(context, rootNavigator: true).pushNamed(
      AppRoutes.login,
      arguments: GuestLogin(productId: productId, charity: charity),
    );
  }

  static void finish(BuildContext context, String? uid) {
    final intent = from(context);
    final navigator = Navigator.of(context);
    if (intent == null) {
      navigator.pop();
      return;
    }

    final auth = context.read<FirebaseAuth>();
    // The active account may have changed while the login profile was loading.
    if (uid == null || auth.currentUser?.uid != uid) {
      navigator.pop();
      return;
    }

    // The root username check is covered when signing in from a detail page.
    // Complete it here before revealing that page or saving a like.
    var started = false;
    void resume(BuildContext page) {
      if (started) return;
      started = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!page.mounted || ModalRoute.of(page)?.isCurrent != true) return;
        final message = await intent._saveLike(page, auth, uid);
        if (!page.mounted || ModalRoute.of(page)?.isCurrent != true) return;
        if (message != null && auth.currentUser?.uid == uid) {
          ScaffoldMessenger.of(page).showSnackBar(SnackBar(content: Text(message)));
        }
        navigator.pop();
      });
      WidgetsBinding.instance.ensureVisualUpdate();
    }

    navigator.pushReplacement(
      MaterialPageRoute<void>(
        builder: (context) => PostAuthUsernameGate(
          firebaseAuth: auth,
          signOutHandler: () => context.read<AuthViewModel>().logout(context),
          usernameSetupBuilder: (page) => UsernameSetupPage(onSaved: () => resume(page)),
          homeBuilder: (page) {
            resume(page);
            return const Scaffold(body: Center(child: CircularProgressIndicator()));
          },
        ),
      ),
    );
  }

  Future<String?> _saveLike(BuildContext context, FirebaseAuth auth, String uid) async {
    if (auth.currentUser?.uid != uid || (productId == null && charity == null)) return null;
    final products = context.read<ProductViewModel>();
    final version = products.accountStateVersion;
    const failed = 'We couldn’t save your like. Please try again.';
    if (charity != null) {
      final result = await products.setCharityLiked(charity!, true);
      return result.isSuccess ? null : failed;
    }

    final loaded = await products.productRepository.fetchPublicProduct(productId!);
    if (!context.mounted ||
        ModalRoute.of(context)?.isCurrent != true ||
        auth.currentUser?.uid != uid ||
        !products.isAccountStateCurrent(version)) {
      return null;
    }
    final product = loaded.value;
    if (product == null && loaded.statusCode != 404 && loaded.errorCode != 'LISTING_NOT_FOUND') {
      return failed;
    }
    if (product == null || product.isSold || product.number <= 0 || products.isProductHidden(product)) {
      return 'This listing is no longer available.';
    }
    if (products.isOwnProduct(product)) return 'You can’t like your own listing.';
    if (products.isProductLiked(product.id)) return null;
    // Explicitly like, never toggle. Repeating this cannot remove an existing like.
    final saved = await products.setProductLiked(product, true);
    return saved.isSuccess ? null : failed;
  }
}
