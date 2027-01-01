import 'dart:async';

import 'package:cherry_mvp/core/config/app_colors.dart';
import 'package:cherry_mvp/core/router/router.dart';
import 'package:cherry_mvp/features/home/home_viewmodel.dart';
import 'package:cherry_mvp/features/products/delete_listing_view_model.dart';
import 'package:cherry_mvp/features/profile/profile_listings_view_model.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

Future<void> requestListingVisibility(
  BuildContext context, {
  required String productId,
  required String ownerId,
  required bool hidden,
  required ListingActionSession actionSession,
  VoidCallback? onRefreshDetails,
}) async {
  final actions = context.read<DeleteListingViewModel>();
  if (!actions.isCurrent(actionSession) || !actions.owns(ownerId) || actions.isPending(productId)) return;
  final profile = context.read<ProfileListingsViewModel>();
  final home = context.read<HomeViewModel>();
  final messenger = ScaffoldMessenger.of(context);
  final navigation = context.read<NavigationProvider>();
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialog) {
      void close(bool confirm) {
        if (ModalRoute.of(dialog)?.isCurrent == true) Navigator.pop(dialog, confirm);
      }

      return AlertDialog(
        scrollable: true,
        title: Text(hidden ? 'Hide this listing?' : 'Restore this listing?'),
        content: Text(
          hidden
              ? 'Only you will be able to see this listing. You can restore it from your profile.'
              : 'Everyone will be able to see and buy this item again.',
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.onSurface(dialog)),
            onPressed: () => close(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.primaryAction, foregroundColor: AppColors.white),
            onPressed: () => close(true),
            child: Text(hidden ? 'Hide listing' : 'Restore listing'),
          ),
        ],
      );
    },
  );
  if (confirmed != true || !context.mounted) return;
  final result = await actions.setHidden(productId, ownerId: ownerId, hidden: hidden, actionSession: actionSession);
  if (result == null || !actions.isCurrent(actionSession)) return;

  var restoredOnReadback = false;
  if (result.isSuccess) {
    unawaited(profile.applyListingVisibility(productId, hidden: hidden));
    unawaited(home.refreshAfterListingEdit());
    onRefreshDetails?.call();
  } else if (result.statusCode != 401) {
    // A timeout may follow a committed write. Read back instead of retrying it.
    final refresh = profile.refreshListings();
    onRefreshDetails?.call();
    if (!hidden && (result.statusCode == null || result.statusCode == 408 || result.statusCode! >= 500)) {
      await refresh;
      if (!actions.isCurrent(actionSession)) return;
      restoredOnReadback =
          !profile.hasRefreshError &&
          !profile.isRefreshing &&
          !actions.deletedListings.hiddenFromPublic(productId) &&
          profile.listings.any((item) => item.id == productId && item.userId == ownerId && item.status == 'active');
      if (restoredOnReadback) unawaited(home.refreshAfterListingEdit());
    }
  }

  if (!messenger.mounted) return;
  final message = switch ((result.isSuccess || restoredOnReadback, result.statusCode, result.errorCode)) {
    (true, _, _) => hidden ? 'Listing hidden' : 'Listing restored',
    (_, 401, _) => 'Please sign in again to change this listing.',
    (_, 403, _) => 'Only the owner can change this listing.',
    (_, 404, _) => 'This listing is no longer available.',
    (_, 409, 'LISTING_PAYMENT_PENDING') => 'A payment is in progress. Try again once it has finished.',
    (_, 409, _) =>
      hidden ? 'This listing cannot be hidden at the moment.' : 'This listing cannot be restored at the moment.',
    _ => 'We couldn’t confirm the change. Refresh your listings to check.',
  };
  messenger.showSnackBar(
    SnackBar(
      content: Text(message),
      action: result.statusCode == 401
          ? SnackBarAction(
              label: 'Sign in',
              onPressed: () {
                if (actions.isCurrent(actionSession)) navigation.navigateTo(AppRoutes.login);
              },
            )
          : null,
    ),
  );
}
