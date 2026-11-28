import 'dart:async';

import 'package:cherry_mvp/core/router/router.dart';
import 'package:cherry_mvp/features/home/home_viewmodel.dart';
import 'package:cherry_mvp/features/products/delete_listing_view_model.dart';
import 'package:cherry_mvp/features/profile/profile_listings_view_model.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Capture shared state before awaiting: removing a card can dispose its context.
Future<void> requestListingDeletion(
  BuildContext context, {
  required String productId,
  required String ownerId,
  required bool knownSold,
  required ListingActionSession actionSession,
  VoidCallback? onRemoved,
  VoidCallback? onRefreshDetails,
}) async {
  final vm = context.read<DeleteListingViewModel>();
  if (!vm.isCurrent(actionSession) || !vm.canDelete(productId, ownerId: ownerId, knownSold: knownSold)) return;
  final messenger = ScaffoldMessenger.of(context);
  final navigation = context.read<NavigationProvider>();
  final profile = context.read<ProfileListingsViewModel>();
  final home = context.read<HomeViewModel>();
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final colours = Theme.of(dialogContext).colorScheme;
      void close(bool confirm) {
        if (ModalRoute.of(dialogContext)?.isCurrent == true) Navigator.pop(dialogContext, confirm);
      }

      return AlertDialog(
        scrollable: true,
        title: const Text('Delete this listing?'),
        content: const Text('This will remove your listing from cherry. You cannot undo this action.'),
        actions: [
          TextButton(onPressed: () => close(false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: colours.error, foregroundColor: colours.onError),
            onPressed: () => close(true),
            child: const Text('Delete listing'),
          ),
        ],
      );
    },
  );
  if (confirmed != true || !context.mounted) return;
  final outcome = await vm.delete(productId, ownerId: ownerId, knownSold: knownSold, actionSession: actionSession);
  if (!vm.isCurrent(actionSession)) return;
  if (outcome.removed) {
    onRemoved?.call();
    unawaited(Future.wait([profile.refreshListings(), home.refreshAfterListingDeletion()]));
  } else if (outcome == DeleteListingOutcome.notOwner) {
    onRefreshDetails?.call();
    unawaited(profile.refreshListings());
  }
  if (!messenger.mounted) return;
  messenger.showSnackBar(
    SnackBar(
      content: Text(outcome.message),
      action: outcome == DeleteListingOutcome.unauthenticated
          ? SnackBarAction(
              label: 'Sign in',
              onPressed: () {
                if (vm.isCurrent(actionSession)) navigation.navigateTo(AppRoutes.login);
              },
            )
          : null,
    ),
  );
}
