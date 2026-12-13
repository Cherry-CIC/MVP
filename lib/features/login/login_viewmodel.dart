import 'package:flutter/cupertino.dart';
import 'package:cherry_mvp/core/router/nav_provider.dart';
import 'package:cherry_mvp/core/services/safe_log.dart';
import 'package:cherry_mvp/core/utils/utils.dart';
import 'package:cherry_mvp/features/login/login_model.dart';
import 'package:cherry_mvp/features/login/login_repository.dart';

class LoginViewModel extends ChangeNotifier {
  final LoginRepository loginRepository;
  final NavigationProvider navigator;

  LoginViewModel({required this.loginRepository, required this.navigator});

  //private variable (not exposed)
  Status _status = Status.uninitialized;

  //public (exposed to loginpage)
  Status get status => _status;

  void clearStatus() {
    _status = Status.uninitialized;
    notifyListeners();
  }

  Future<void> login(String email, String password, {ValueChanged<String?>? onSuccess}) async {
    _status = Status.loading;
    notifyListeners();

    try {
      final result = await loginRepository.login(
        LoginRequest(email: email, password: password),
      );
      if (result.isSuccess) {
        _status = Status.success;
        if (onSuccess == null) {
          navigator.goBack();
        } else {
          onSuccess(result.value?.uid);
        }
      } else {
        _status = Status.failure(result.error ?? "");
        SafeLog.event(AppLogEvent.loginFailed, level: SafeLogLevel.warning);
      }
    } catch (e) {
      _status = Status.failure(e.toString());
    }

    notifyListeners();
  }

  Future<void> signInWithGoogle({ValueChanged<String?>? onSuccess}) async {
    _status = Status.loading;
    notifyListeners();

    try {
      final result = await loginRepository.signInWithSocial(
        SocialLoginType.google,
      );
      if (result.isSuccess) {
        _status = Status.success;
        onSuccess?.call(result.value?.uid);
      } else {
        _status = Status.failure(result.error ?? "");
        SafeLog.event(AppLogEvent.loginFailed, level: SafeLogLevel.warning);
      }
    } catch (_) {
      _status = Status.failure('Google sign-in failed. Please try again.');
      SafeLog.event(AppLogEvent.loginFailed, level: SafeLogLevel.warning);
    }

    notifyListeners();
  }

  Future<void> signInWithApple({ValueChanged<String?>? onSuccess}) async {
    _status = Status.loading;
    notifyListeners();

    try {
      final result = await loginRepository.signInWithSocial(
        SocialLoginType.apple,
      );

      if (result.isSuccess) {
        _status = Status.success;
        onSuccess?.call(result.value?.uid);
      } else {
        _status = Status.failure(result.error ?? "");
        SafeLog.event(AppLogEvent.loginFailed, level: SafeLogLevel.warning);
      }
    } catch (_) {
      _status = Status.failure('Apple sign-in failed. Please try again.');
      SafeLog.event(AppLogEvent.loginFailed, level: SafeLogLevel.warning);
    }

    notifyListeners();
  }

  void goBack() {
    navigator.goBack();
  }
}
