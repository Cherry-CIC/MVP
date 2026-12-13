import 'dart:io';

import 'package:cherry_mvp/features/login/guest_login.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cherry_mvp/features/register/verify_email_page.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:cherry_mvp/core/config/config.dart';
import 'package:cherry_mvp/core/router/router.dart';
import 'package:cherry_mvp/core/utils/utils.dart';
import 'package:cherry_mvp/features/register/register_viewmodel.dart';
import 'package:cherry_mvp/features/shared_widgets/labeled_input_field.dart';
import 'package:cherry_mvp/features/welcome/widgets/auth_form_shell.dart';

class RegisterForm extends StatefulWidget {
  const RegisterForm({super.key});

  @override
  State<RegisterForm> createState() => _RegisterFormState();
}

class _RegisterFormState extends State<RegisterForm> {
  bool isUsernameChecking = false;
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _userNameController = TextEditingController();
  final TextEditingController _firstNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneNumberController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController = TextEditingController();

  final _scrollController = ScrollController();
  final _userNameFocus = FocusNode();
  final _firstNameFocus = FocusNode();
  final _emailFocus = FocusNode();
  final _phoneFocus = FocusNode();
  final _passwordFocus = FocusNode();
  final _confirmPasswordFocus = FocusNode();

  final _userNameKey = GlobalKey();
  final _firstNameKey = GlobalKey();
  final _emailKey = GlobalKey();
  final _phoneKey = GlobalKey();
  final _passwordKey = GlobalKey();
  final _confirmPasswordKey = GlobalKey();

  // Image picker controller
  final ImagePicker _picker = ImagePicker();
  File? _selectedImage;
  bool _isPickingImage = false;

  @override
  void initState() {
    super.initState();
    _userNameFocus.addListener(
      () => _onFocusChanged(_userNameFocus, _userNameKey),
    );
    _firstNameFocus.addListener(
      () => _onFocusChanged(_firstNameFocus, _firstNameKey),
    );
    _emailFocus.addListener(() => _onFocusChanged(_emailFocus, _emailKey));
    _phoneFocus.addListener(() => _onFocusChanged(_phoneFocus, _phoneKey));
    _passwordFocus.addListener(
      () => _onFocusChanged(_passwordFocus, _passwordKey),
    );
    _confirmPasswordFocus.addListener(
      () => _onFocusChanged(_confirmPasswordFocus, _confirmPasswordKey),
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

  @override
  void dispose() {
    _userNameFocus.dispose();
    _firstNameFocus.dispose();
    _emailFocus.dispose();
    _phoneFocus.dispose();
    _passwordFocus.dispose();
    _confirmPasswordFocus.dispose();
    _scrollController.dispose();
    _userNameController.dispose();
    _firstNameController.dispose();
    _emailController.dispose();
    _phoneNumberController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    if (_isPickingImage) return;
    _isPickingImage = true;
    try {
      final XFile? pickedFile = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
        requestFullMetadata: false,
      );
      if (!mounted || pickedFile == null) return;
      setState(() {
        _selectedImage = File(pickedFile.path);
      });
    } on PlatformException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${AppStrings.errorPickingImage}: ${error.message ?? error.code}')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${AppStrings.errorPickingImage}: $e')),
        );
      }
    } finally {
      _isPickingImage = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final navigator = Provider.of<NavigationProvider>(context, listen: false);

    return AuthFormShell(
      scrollController: _scrollController,
      child: Form(
        key: _formKey,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Image Picker
              Center(
                child: GestureDetector(
                  onTap: _pickImage,
                  child: _selectedImage == null
                      ? Container(
                          height: 100,
                          width: 100,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          child: Center(
                            child: Icon(
                              Icons.camera_alt,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                        )
                      : Image.file(
                          _selectedImage!,
                          height: 100,
                          width: 100,
                          fit: BoxFit.cover,
                        ),
                ),
              ),
              const SizedBox(height: 20),

              // Username Field
              LabeledInputField(
                label: 'Username',
                hint: 'Enter your username',
                controller: _userNameController,
                validator: validateUsername,
                prefixIcon: Icons.person,
              ),
              const SizedBox(height: 20),

              // FirstName Field
              LabeledInputField(
                label: 'First name (optional)',
                hint: 'Enter your first name',
                controller: _firstNameController,
                validator: (value) => (value ?? '').trim().isEmpty ? null : validateFirstName(value),
                prefixIcon: Icons.person,
              ),
              const SizedBox(height: 20),

              // Email Field
              LabeledInputField(
                label: 'Email',
                hint: 'Enter your email',
                controller: _emailController,
                validator: validateEmail,
                prefixIcon: Icons.email,
                keyboardType: KeyboardType.emailAddress,
              ),
              const SizedBox(height: 20),

              // Phone Number
              LabeledInputField(
                label: 'Phone Number',
                hint: 'Enter your phone number',
                controller: _phoneNumberController,
                validator: validatePhoneNumber,
                prefixIcon: Icons.phone,
                keyboardType: KeyboardType.phoneNo,
              ),
              const SizedBox(height: 20),

              // Password Field
              LabeledInputField(
                label: 'Password',
                hint: 'Enter your password',
                controller: _passwordController,
                validator: validatePassword,
                prefixIcon: Icons.lock,
                obscureText: true,
              ),
              const SizedBox(height: 20),

              // Confirm Password Field
              LabeledInputField(
                label: 'Confirm Password',
                hint: 'Confirm your password',
                controller: _confirmPasswordController,
                validator: (value) => validateConfirmPassword(value, _passwordController.text),
                prefixIcon: Icons.lock,
                obscureText: true,
                isLastField: true,
              ),
              const SizedBox(height: 20),

              const _LegalAcceptanceField(),
              const SizedBox(height: 20),

              Consumer<RegisterViewModel>(
                builder: (context, viewModel, child) {
                  return Column(
                    children: [
                      viewModel.status.type == StatusType.loading
                          ? const Center(child: CircularProgressIndicator())
                          : SizedBox(
                              width: double.infinity,
                              child: FilledButton(
                                onPressed: () async {
                                  if (_formKey.currentState!.validate()) {
                                    final email = _emailController.text.trim();
                                    final account = await viewModel.register(
                                      _firstNameController.text.trim(),
                                      email,
                                      _userNameController.text,
                                      _phoneNumberController.text,
                                      _passwordController.text,
                                      _selectedImage,
                                    );
                                    if (!context.mounted || ModalRoute.isCurrentOf(context) != true) return;
                                    final uid = account?.uid;
                                    if (uid != null) {
                                      Navigator.of(context).pushReplacement(
                                        MaterialPageRoute<void>(
                                          settings: RouteSettings(arguments: GuestLogin.from(context)),
                                          builder: (_) => VerifyEmailPage(uid: uid, email: account?.email ?? email),
                                        ),
                                      );
                                    } else if (viewModel.status.type == StatusType.failure) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            viewModel.status.message ?? 'Registration failed. Please try again.',
                                          ),
                                        ),
                                      );
                                    }
                                  }
                                },
                                child: const Text("Submit"),
                              ),
                            ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 20),
              // Login Navigation
              GestureDetector(
                onTap: () {
                  navigator.replaceWith(AppRoutes.login, arguments: GuestLogin.from(context));
                },
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text("Already have an account? "),
                    Text(
                      "Login",
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LegalAcceptanceField extends StatelessWidget {
  const _LegalAcceptanceField();

  @override
  Widget build(BuildContext context) {
    final navigator = Provider.of<NavigationProvider>(context, listen: false);

    return FormField<bool>(
      initialValue: false,
      validator: (value) => value == true ? null : AppStrings.legalAcceptanceRequiredText,
      builder: (field) {
        final colourScheme = Theme.of(context).colorScheme;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Checkbox(
                  value: field.value ?? false,
                  onChanged: (value) => field.didChange(value ?? false),
                  semanticLabel: AppStrings.legalAcceptanceRequiredText,
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 4,
                      children: [
                        Text(AppStrings.legalAcceptanceIntroText),
                        _LegalDocumentLink(
                          label: AppStrings.termsAndConditionsText,
                          onTap: () => navigator.navigateTo(AppRoutes.termsAndConditionsPage),
                        ),
                        Text(AppStrings.legalAcceptanceAndText),
                        _LegalDocumentLink(
                          label: AppStrings.communityRulesText,
                          onTap: () => navigator.navigateTo(AppRoutes.communityRulesPage),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            if (field.hasError)
              Padding(
                padding: const EdgeInsets.only(left: 12, top: 4),
                child: Text(
                  field.errorText!,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colourScheme.error),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _LegalDocumentLink extends StatelessWidget {
  const _LegalDocumentLink({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 2),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Text(
        label,
        style: const TextStyle(decoration: TextDecoration.underline),
      ),
    );
  }
}
