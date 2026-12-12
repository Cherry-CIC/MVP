import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cherry_mvp/core/services/push_notification_service.dart';
import 'package:cherry_mvp/features/home/home_page.dart';
import 'package:cherry_mvp/features/welcome/welcome_page.dart';
import 'package:cherry_mvp/features/welcome/widgets/post_auth_username_gate.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  static const String welcomeSeenPreferenceKey = 'welcome_seen';

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late Future<bool> _welcomeSeenFuture;
  bool _welcomeSeenPersisting = false;
  bool _welcomeSeenPersisted = false;

  @override
  void initState() {
    super.initState();
    _welcomeSeenFuture = _readWelcomeSeen();
  }

  Future<bool> _readWelcomeSeen() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getBool(AuthGate.welcomeSeenPreferenceKey) ?? false;
  }

  Future<void> _continueAsGuest() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(AuthGate.welcomeSeenPreferenceKey, true);
    _welcomeSeenPersisted = true;
    if (!mounted) return;
    setState(() {
      _welcomeSeenFuture = Future.value(true);
    });
  }

  Future<void> _markWelcomeSeen() async {
    if (_welcomeSeenPersisted || _welcomeSeenPersisting) return;
    _welcomeSeenPersisting = true;
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setBool(AuthGate.welcomeSeenPreferenceKey, true);
      _welcomeSeenPersisted = true;
      if (!mounted) return;
      setState(() {
        _welcomeSeenFuture = Future.value(true);
      });
    } finally {
      _welcomeSeenPersisting = false;
    }
  }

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
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold();
        }
        FlutterNativeSplash.remove();

        final user = snapshot.data;
        if (user != null) {
          unawaited(_markWelcomeSeen());
          // email verification removed. See https://github.com/Cherry-CIC/MVP/issues/428
          // If user is logged in and the email has been verified, then go to home page,
          // else show the check your email page
          // if (user.emailVerified) {
          return const PostAuthUsernameGate();
        }

        return FutureBuilder<bool>(
          future: _welcomeSeenFuture,
          builder: (context, welcomeSnapshot) {
            if (!welcomeSnapshot.hasData) return const Scaffold();
            if (welcomeSnapshot.data == true) return const HomePage();
            return WelcomePage(onContinueAsGuest: _continueAsGuest);
          },
        );
      },
    );
  }
}
