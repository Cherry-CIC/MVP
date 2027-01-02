import 'package:cherry_mvp/features/donation/donation_page.dart';
import 'package:cherry_mvp/features/login/guest_login.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cherry_mvp/features/home/home_viewmodel.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'category_picker.dart';
import 'listing_choice.dart';

class ListInCategory extends StatelessWidget {
  const ListInCategory({super.key, required this.choice});
  final ListingChoice choice;

  @override
  Widget build(BuildContext context) {
    final model = context.read<HomeViewModel>();
    if (choice.sellingHold case final hold?) return Text(hold);
    return FilledButton(
      onPressed: () async {
        if (context.read<FirebaseAuth?>()?.currentUser == null) {
          GuestLogin.show(context);
          return;
        }
        final selected = choice.approved
            ? (await confirmListing(context, choice) ? choice : null)
            : await pickCategory(context, selling: true, start: choice.root == 'designer' ? null : choice);
        if (!context.mounted || selected == null) return;
        final posted = await showDialog<bool>(
          context: context,
          builder: (_) => Dialog.fullscreen(child: DonationPage(initialItem: selected)),
        );
        if (context.mounted && posted == true) await model.refreshAfterListingEdit();
      },
      child: const Text('List an item'),
    );
  }
}
