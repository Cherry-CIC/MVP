import 'dart:async';
import 'dart:io' show Platform;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:cherry_mvp/core/services/network/api_endpoints.dart';
import 'package:cherry_mvp/core/services/network/api_service.dart';

/// Handles the device-side lifecycle of an FCM token.
///
/// Notification history and delivery are owned by the backend. This service
/// only requests permission, keeps the current token registered, and exposes
/// received messages to the app.
class PushNotificationService {
  final ApiService _apiService;
  final FirebaseAuth _firebaseAuth;
  final FirebaseMessaging _messaging;

  StreamSubscription<User?>? _authSubscription;
  StreamSubscription<String>? _tokenSubscription;
  StreamSubscription<RemoteMessage>? _tapSubscription;
  final StreamController<RemoteMessage> _notificationTapController = StreamController<RemoteMessage>.broadcast();
  RemoteMessage? _pendingInitialMessage;
  String? _registeredToken;
  bool _initialised = false;

  PushNotificationService({
    required this._apiService,
    required this._firebaseAuth,
    FirebaseMessaging? messaging,
  }) : _messaging = messaging ?? FirebaseMessaging.instance;

  Stream<RemoteMessage> get foregroundMessages => FirebaseMessaging.onMessage;
  Stream<RemoteMessage> get notificationTaps => _notificationTapController.stream;

  /// Returns the launch notification once, covering the case where the auth
  /// gate initialises this service before the home shell starts listening.
  RemoteMessage? takePendingInitialMessage() {
    final message = _pendingInitialMessage;
    _pendingInitialMessage = null;
    return message;
  }

  Future<void> initialise() async {
    if (_initialised || kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) {
      return;
    }
    _initialised = true;

    await _messaging.setAutoInitEnabled(true);
    await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );

    _authSubscription = _firebaseAuth.userChanges().listen(_onAuthChanged);
    _tokenSubscription = _messaging.onTokenRefresh.listen(_registerToken);
    _tapSubscription = FirebaseMessaging.onMessageOpenedApp.listen(
      _notificationTapController.add,
    );

    final initialMessage = await _messaging.getInitialMessage();
    if (initialMessage != null) {
      _pendingInitialMessage = initialMessage;
      _notificationTapController.add(initialMessage);
    }
  }

  Future<void> _onAuthChanged(User? user) async {
    if (user == null) {
      await _removeRegisteredToken();
      return;
    }

    final token = await _messaging.getToken();
    if (token != null) {
      await _registerToken(token);
    }
  }

  Future<void> _registerToken(String token) async {
    if (_firebaseAuth.currentUser == null || token.isEmpty) return;
    if (_registeredToken == token) return;

    final result = await _apiService.post<Map<String, dynamic>>(
      ApiEndpoints.notificationDevices,
      data: {
        'token': token,
        'platform': Platform.isIOS ? 'ios' : 'android',
      },
    );

    if (result.isSuccess) {
      _registeredToken = token;
    }
  }

  Future<void> _removeRegisteredToken() async {
    final token = _registeredToken;
    if (token == null) return;

    final result = await _apiService.delete<Map<String, dynamic>>(
      ApiEndpoints.notificationDevices,
      data: {'token': token},
    );

    if (result.isSuccess) {
      _registeredToken = null;
    }
  }

  /// Removes the current token while Firebase authentication is still active.
  /// Call this before signing the user out so the backend request is authorized.
  Future<void> unregisterCurrentToken() => _removeRegisteredToken();

  Future<void> dispose() async {
    await _authSubscription?.cancel();
    await _tokenSubscription?.cancel();
    await _tapSubscription?.cancel();
    await _notificationTapController.close();
  }
}

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // FCM displays notification messages automatically while the app is in the
  // background. Data-message handling will be added with tap destinations.
}
