import 'package:cherry_mvp/features/login/guest_login.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:provider/provider.dart';
import 'package:cherry_mvp/features/login/login_viewmodel.dart';
import 'package:cherry_mvp/core/config/config.dart';
import 'package:cherry_mvp/core/utils/utils.dart';
import 'package:cherry_mvp/core/router/router.dart';
import 'package:cherry_mvp/features/welcome/widgets/auth_form_shell.dart';
import 'package:cherry_mvp/features/shared_widgets/labeled_input_field.dart';
import 'package:cherry_mvp/features/welcome/widgets/button_style.dart';

class LoginForm extends StatefulWidget {
  const LoginForm({super.key});

  @override
  LoginFormState createState() {
    return LoginFormState();
  }
}

class LoginFormState extends State<LoginForm> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  final _scrollController = ScrollController();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  final _emailKey = GlobalKey();
  final _passwordKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _emailFocus.addListener(() => _onFocusChanged(_emailFocus, _emailKey));
    _passwordFocus.addListener(
      () => _onFocusChanged(_passwordFocus, _passwordKey),
    );
  }

  void _onFocusChanged(FocusNode node, GlobalKey key) {
    if (!node.hasFocus) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = key.currentContext;
      if (ctx == null) return;

      Scrollable.ensureVisible(
        ctx,
        alignment: 0.25,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    });
  }

  void _handleLoginSuccess(String? uid) {
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    GuestLogin.finish(context, uid);
  }

  Future<void> _signInWithGoogle(LoginViewModel viewModel) async {
    await viewModel.signInWithGoogle(
      onSuccess: _handleLoginSuccess,
    );
    if (!mounted || viewModel.status.type != StatusType.failure) return;
    Fluttertoast.showToast(
      msg: viewModel.status.message ?? 'Google sign-in failed.',
    );
  }

  Future<void> _signInWithApple(LoginViewModel viewModel) async {
    await viewModel.signInWithApple(
      onSuccess: _handleLoginSuccess,
    );
    if (!mounted || viewModel.status.type != StatusType.failure) return;
    Fluttertoast.showToast(
      msg: viewModel.status.message ?? 'Apple sign-in failed.',
    );
  }

  @override
  void dispose() {
    _emailFocus.dispose();
    _passwordFocus.dispose();
    _scrollController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final navigator = Provider.of<NavigationProvider>(context, listen: false);

    final intent = GuestLogin.from(context);
    return AuthFormShell(
      scrollController: _scrollController,
      child: Form(
        key: _formKey,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (intent?.productId != null || intent?.charity != null)
                Text(intent?.productId != null
                    ? 'Log in or sign up to like this item.'
                    : 'Log in or sign up to like this charity.'),
              const SizedBox(height: 16),

              Consumer<LoginViewModel>(
                builder: (context, viewModel, child) {
                  if (viewModel.status.type == StatusType.loading) {
                    return const SizedBox.shrink();
                  }
                  return Column(
                    children: [
                      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS)
                        SocialLoginButton(
                          label: AppStrings.continueWithApple,
                          iconAsset: AppImages.authAppleIcon,
                          onPressed: () => _signInWithApple(viewModel),
                        ),
                      if (!kIsWeb &&
                          defaultTargetPlatform == TargetPlatform.iOS)
                        const SizedBox(height: 10),
                      SocialLoginButton(
                        label: AppStrings.continueWithGoogle,
                        iconAsset: AppImages.authGoogleIcon,
                        onPressed: () => _signInWithGoogle(viewModel),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: Divider(
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Text(AppStrings.or),
                          ),
                          Expanded(
                            child: Divider(
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                    ],
                  );
                },
              ),

              // Email Field
              LabeledInputField(
                label: 'Email',
                hint: 'Enter your email',
                controller: _emailController,
                validator: validateEmail,
                prefixIcon: Icons.email,
                keyboardType: KeyboardType.emailAddress,
              ),

              const SizedBox(height: 16),

              // Password Field
              LabeledInputField(
                label: 'Password',
                hint: 'Enter your password',
                controller: _passwordController,
                validator: validatePassword,
                prefixIcon: Icons.lock,
                obscureText: true,
                isLastField: true,
              ),

              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  onPressed: () =>
                      navigator.navigateTo(AppRoutes.forgotPassword),
                  child: const Text(AppStrings.forgotPassword),
                ),
              ),

              Consumer<LoginViewModel>(
                builder: (context, viewModel, child) {
                  return Column(
                    children: [
                      viewModel.status.type == StatusType.loading
                          ? const Center(child: CircularProgressIndicator())
                          : SizedBox(
                              width: double.infinity,
                              child: FilledButton(
                                onPressed: () async {
                                  final trimmedEmail = _emailController.text
                                      .trim();

                                  _emailController.value = _emailController
                                      .value
                                      .copyWith(
                                        text: trimmedEmail,
                                        selection: TextSelection.collapsed(
                                          offset: trimmedEmail.length,
                                        ),
                                      );

                                  if (_formKey.currentState!.validate()) {
                                    await viewModel.login(
                                      trimmedEmail,
                                      _passwordController.text,
                                      onSuccess: _handleLoginSuccess,
                                    );
                                    if (viewModel.status.type ==
                                        StatusType.success) {
                                      Fluttertoast.showToast(
                                        msg: "Login Successful",
                                      );
                                    } else {
                                      Fluttertoast.showToast(
                                        msg: viewModel.status.message ?? "",
                                      );
                                    }
                                  }
                                },
                                child: const Text(AppStrings.login),
                              ),
                            ),
                    ],
                  );
                },
              ),

              const SizedBox(height: 8),

              Center(
                child: Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text(AppStrings.noAccountPrompt),
                    TextButton(
                      onPressed: () =>
                          navigator.replaceWith(AppRoutes.register, arguments: intent),
                      child: const Text(AppStrings.createOne),
                    ),
                  ],
                ),
              ),
              if (intent != null)
                Center(
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Continue browsing'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
