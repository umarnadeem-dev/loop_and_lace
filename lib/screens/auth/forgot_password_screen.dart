import 'package:flutter/material.dart';

import '../../services/auth_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/auth_validators.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../widgets/auth_message_banner.dart';

class ForgotPasswordScreen extends StatefulWidget {
  final String initialEmail;
  final AuthService? authService;
  final AuthViewModel? viewModel;
  final VoidCallback? onBack;

  const ForgotPasswordScreen({
    super.key,
    this.initialEmail = '',
    this.authService,
    this.viewModel,
    this.onBack,
  });

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _emailController;
  late final AuthViewModel _viewModel;
  late final bool _ownsViewModel;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.initialEmail);
    _ownsViewModel = widget.viewModel == null;
    _viewModel = widget.viewModel ??
        AuthViewModel(authService: widget.authService);
  }

  @override
  void dispose() {
    _emailController.dispose();
    if (_ownsViewModel) {
      _viewModel.dispose();
    }
    super.dispose();
  }

  Future<void> _submitReset() async {
    FocusScope.of(context).unfocus();
    _viewModel.clearMessages();

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    await _viewModel.sendPasswordReset(email: _emailController.text);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _viewModel,
          builder: (context, _) {
            final isLoading = _viewModel.isResetLoading;
            final errorMessage = _viewModel.errorMessage;
            final emailSent = _viewModel.emailSent;
            return SingleChildScrollView(
              padding:
                  const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      icon: const Icon(Icons.arrow_back_ios_new, size: 20),
                      onPressed: isLoading
                          ? null
                          : (widget.onBack ?? () => Navigator.pop(context)),
                    ),
                    const SizedBox(height: 20),

                    Text(
                      'Forgot password?',
                      style: AppTypography.serif(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Enter the email linked to your Loop & Lace account and we will send you a password reset link.',
                      style: AppTypography.sans(
                        fontSize: 14,
                        color: AppColors.textSecondary,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 28),

                    Text(
                      'Email',
                      style: AppTypography.sans(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _emailController,
                      enabled: !isLoading,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.done,
                      validator: AuthValidators.validateEmail,
                      onChanged: (_) => _viewModel.clearMessages(),
                      onFieldSubmitted: (_) => _submitReset(),
                      decoration: const InputDecoration(
                        prefixIcon: Icon(
                          Icons.mail_outline,
                          size: 20,
                          color: AppColors.textMuted,
                        ),
                        hintText: 'Enter your email',
                      ),
                    ),
                    const SizedBox(height: 20),

                    if (errorMessage != null) ...[
                      AuthMessageBanner(message: errorMessage),
                      const SizedBox(height: 18),
                    ],
                    if (emailSent) ...[
                      AuthMessageBanner(
                        message:
                            'Password reset link sent to ${_emailController.text.trim()}. Please check your inbox and spam folder.',
                        isSuccess: true,
                      ),
                      const SizedBox(height: 18),
                    ],

                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        onPressed: isLoading ? null : _submitReset,
                        child: isLoading
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  valueColor:
                                      AlwaysStoppedAnimation<Color>(Colors.white),
                                ),
                              )
                            : const Text('Send reset link'),
                      ),
                    ),
                    const SizedBox(height: 16),

                    Center(
                      child: TextButton(
                        onPressed: isLoading
                            ? null
                            : (widget.onBack ?? () => Navigator.pop(context)),
                        child: Text(
                          'Back to Log in',
                          style: AppTypography.sans(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
