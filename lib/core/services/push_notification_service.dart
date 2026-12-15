import 'dart:async';
import 'dart:io' show Platform;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:cherry_mvp/core/services/network/api_endpoints.dart';
import 'package:cherry_mvp/core/services/network/api_service.dart';
import 'package:cherry_mvp/core/services/safe_log.dart';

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
  Timer? _tokenRetryTimer;
  final StreamController<RemoteMessage> _notificationTapController = StreamController<RemoteMessage>.broadcast();
  RemoteMessage? _pendingInitialMessage;
  String? _registeredToken;
  String? _registeredUserId;
  Future<void>? _registrationInFlight;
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

    try {
      await _messaging.setAutoInitEnabled(true);
      await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );
    } catch (_) {
      _initialised = false;
      SafeLog.event(AppLogEvent.pushNotificationSetupFailed, level: SafeLogLevel.warning);
      return;
    }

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

    try {
      final token = await _messaging.getToken();
      if (token != null) {
        await _registerToken(token);
      }
    } catch (_) {
      SafeLog.event(AppLogEvent.pushNotificationTokenUnavailable, level: SafeLogLevel.warning);
      _scheduleTokenRetry();
    }
  }

  Future<void> _registerToken(String token) async {
    final inFlight = _registrationInFlight;
    if (inFlight != null) {
      await inFlight;
      if (_registeredUserId == _firebaseAuth.currentUser?.uid && _registeredToken == token) return;
    }
    final user = _firebaseAuth.currentUser;
    if (user == null || token.isEmpty) return;
    if (_registeredUserId == user.uid && _registeredToken == token) return;

    final future = _registerTokenInternal(user.uid, token);
    _registrationInFlight = future;
    try {
      await future;
    } finally {
      if (identical(_registrationInFlight, future)) _registrationInFlight = null;
    }
  }

  Future<void> _registerTokenInternal(String userId, String token) async {
    final result = await _apiService.post<Map<String, dynamic>>(
      ApiEndpoints.notificationDevices,
      data: {
        'token': token,
        'platform': Platform.isIOS ? 'ios' : 'android',
      },
    );

    if (result.isSuccess) {
      _registeredToken = token;
      _registeredUserId = userId;
    }
  }

  Future<void> _removeRegisteredToken() async {
    final inFlight = _registrationInFlight;
    if (inFlight != null) await inFlight;
    final token = _registeredToken;
    if (token == null) return;

    final result = await _apiService.delete<Map<String, dynamic>>(
      ApiEndpoints.notificationDevices,
      data: {'token': token},
    );

    if (result.isSuccess) {
      _registeredToken = null;
      _registeredUserId = null;
    }
  }

  void _scheduleTokenRetry() {
    _tokenRetryTimer?.cancel();
    _tokenRetryTimer = Timer(const Duration(seconds: 2), () {
      if (_firebaseAuth.currentUser != null) {
        _onAuthChanged(_firebaseAuth.currentUser).catchError((_) {
          SafeLog.event(AppLogEvent.pushNotificationTokenRetryFailed, level: SafeLogLevel.warning);
        });
      }
    });
  }

  /// Removes the current token while Firebase authentication is still active.
  /// Call this before signing the user out so the backend request is authorized.
  Future<void> unregisterCurrentToken() => _removeRegisteredToken();

  Future<void> dispose() async {
    _tokenRetryTimer?.cancel();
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
