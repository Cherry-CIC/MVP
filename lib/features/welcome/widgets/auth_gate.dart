import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:provider/provider.dart';
import 'package:cherry_mvp/core/services/push_notification_service.dart';
import 'package:cherry_mvp/features/welcome/welcome_page.dart';
import 'package:cherry_mvp/features/welcome/widgets/post_auth_username_gate.dart';
import 'package:cherry_mvp/features/home/home_page.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final pushNotifications = context.read<PushNotificationService?>();
    if (pushNotifications != null) {
      unawaited(pushNotifications.initialise());
    }
    final firebaseAuth = context.read<FirebaseAuth>();

    return StreamBuilder<User?>(
      stream: firebaseAuth.userChanges(),
      builder: (context, snapshot) {
        // Show splash while checking auth status
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold();
        }
        FlutterNativeSplash.remove();

        final user = snapshot.data;
        if (user != null) {
          // email verification removed. See https://github.com/Cherry-CIC/MVP/issues/428
          // If user is logged in and the email has been verified, then go to home page,
          // else show the check your email page
          // if (user.emailVerified) {
          return const PostAuthUsernameGate();
          // } else {
          //   return const VerifyEmailPage();
          // }
        }

        // Guests can browse public home content; protected actions still route
        // to login from the home navigation and product actions.
        return const HomePage();
      },
    );
  }
}
