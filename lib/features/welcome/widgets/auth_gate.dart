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
  late final Stream<User?> _users;
  bool _welcomeSeenPersisted = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _welcomeSeenFuture = _readWelcomeSeen();
    _users = context.read<FirebaseAuth>().userChanges().map((user) {
      if (user != null) {
        _welcomeSeenFuture = Future.value(true);
        unawaited(_markWelcomeSeen());
      }
      return user;
    });
  }

  Future<bool> _readWelcomeSeen() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(AuthGate.welcomeSeenPreferenceKey) ?? false;
    } catch (_) {
      return false;
    }
  }

  // Retry a failed write on the next user event, never on every build.
  Future<void> _markWelcomeSeen() async {
    if (_welcomeSeenPersisted || _saving) return;
    _saving = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      _welcomeSeenPersisted = await prefs.setBool(AuthGate.welcomeSeenPreferenceKey, true);
    } catch (_) {
      // Browsing still works for this session without local storage.
    } finally {
      _saving = false;
    }
  }

  void _continueAsGuest() {
    setState(() {
      _welcomeSeenFuture = Future.value(true);
    });
    unawaited(_markWelcomeSeen());
  }

  @override
  Widget build(BuildContext context) {
    final pushNotifications = context.read<PushNotificationService?>();
    if (pushNotifications != null) {
      unawaited(pushNotifications.initialise());
    }

    return StreamBuilder<User?>(
      stream: _users,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold();
        }
        FlutterNativeSplash.remove();

        final user = snapshot.data;
        if (user != null) {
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
