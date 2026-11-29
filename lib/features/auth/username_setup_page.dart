import 'package:cherry_mvp/features/notifications/collection_push_controller.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cherry_mvp/core/config/config.dart';
import 'package:cherry_mvp/core/router/router.dart';
import 'package:cherry_mvp/core/services/services.dart';
import 'package:cherry_mvp/core/utils/utils.dart';

class UsernameSetupPage extends StatefulWidget {
  const UsernameSetupPage({super.key});

  @override
  State<UsernameSetupPage> createState() => _UsernameSetupPageState();
}

class _UsernameSetupPageState extends State<UsernameSetupPage> {
  final TextEditingController _usernameController = TextEditingController();

  bool _isSubmitting = false;
  String? _errorText;

  @override
  void dispose() {
    _usernameController.dispose();
    super.dispose();
  }

  String? _validateUsername() {
    return validateUsername(_usernameController.text.trim());
  }

  Future<void> _handleBack() async {
    final push = context.read<CollectionPushController?>();
    await push?.beforeSignOut();
    try {
      await FirebaseAuth.instance.signOut();
    } finally {
      push?.afterSignOutAttempt();
    }
    if (!mounted) return;

    context.read<NavigationProvider>().navigateToAndRemoveUntil(
      AppRoutes.welcome,
      (route) => false,
    );
  }

  Future<void> _saveUsername() async {
    final validationError = _validateUsername();
    if (validationError != null) {
      setState(() => _errorText = validationError);
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      await _handleBack();
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorText = null;
    });

    final username = _usernameController.text.trim();
    final isTakenResult = await UsernameService.isUsernameTaken(
      username,
      excludeUid: user.uid,
    );

    if (!mounted) return;

    if (!isTakenResult.isSuccess) {
      setState(() {
        _isSubmitting = false;
        _errorText = isTakenResult.error ?? AppStrings.usernameSaveFailed;
      });
      return;
    }

    if (isTakenResult.value == true) {
      setState(() {
        _isSubmitting = false;
        _errorText = AppStrings.usernameTakenError;
      });
      return;
    }

    final saveResult = await UsernameService.saveUsername(user.uid, username);

    if (!mounted) return;

    if (!saveResult.isSuccess) {
      setState(() {
        _isSubmitting = false;
        _errorText = saveResult.error ?? AppStrings.usernameSaveFailed;
      });
      return;
    }

    setState(() => _isSubmitting = false);
    context.read<NavigationProvider>().replaceWith(AppRoutes.home);
  }

  @override
  Widget build(BuildContext context) {
    final validationError = _validateUsername();
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        await _handleBack();
      },
      child: Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: _isSubmitting ? null : _handleBack,
                      icon: Image.asset(
                        AppImages.backIcon,
                        width: 24,
                        height: 24,
                      ),
                    ),
                    const Spacer(),
                    Image.asset(AppImages.cherryLogo, width: 86),
                  ],
                ),
                const SizedBox(height: 22),
                Text(
                  AppStrings.usernameSetupTitle,
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  AppStrings.usernameSetupSubtitle,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 22),
                TextField(
                  controller: _usernameController,
                  enabled: !_isSubmitting,
                  onChanged: (_) {
                    setState(() {
                      _errorText = null;
                    });
                  },
                  decoration: InputDecoration(
                    hintText: AppStrings.usernameSetupHint,
                    prefixIcon: const Icon(Icons.person_outline),
                    helperText: 'Use 3 to 20 characters. Letters A to Z, numbers and underscores are allowed.',
                    helperMaxLines: 4,
                    errorText: _errorText ??
                        (_usernameController.text.isEmpty ? null : validationError),
                    errorMaxLines: 12,
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: _isSubmitting
                      ? const Center(child: CircularProgressIndicator())
                      : FilledButton(
                          onPressed: validationError == null ? _saveUsername : null,
                          child: const Text(AppStrings.nextButton),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
