import 'package:flutter/material.dart';

import '../../services/auth_service.dart';
import '../../services/user_profile_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/auth_validators.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../widgets/auth_message_banner.dart';
import '../../widgets/google_sign_in_button.dart';
import 'forgot_password_screen.dart';

class LoginScreen extends StatefulWidget {
  final VoidCallback onLoginSuccess;
  final VoidCallback onSwitchToSignUp;
  final VoidCallback? onBack;
  final AuthService? authService;
  final UserProfileService? userProfileService;
  final AuthViewModel? viewModel;

  const LoginScreen({
    super.key,
    required this.onLoginSuccess,
    required this.onSwitchToSignUp,
    this.onBack,
    this.authService,
    this.userProfileService,
    this.viewModel,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _obscurePassword = true;
  late final AuthViewModel _viewModel;
  late final bool _ownsViewModel;

  @override
  void initState() {
    super.initState();
    _ownsViewModel = widget.viewModel == null;
    _viewModel = widget.viewModel ??
        AuthViewModel(
          authService: widget.authService,
          userProfileService: widget.userProfileService,
        );
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    if (_ownsViewModel) {
      _viewModel.dispose();
    }
    super.dispose();
  }

  Future<void> _submitLogin() async {
    FocusScope.of(context).unfocus();
    _viewModel.clearMessages();

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    final success = await _viewModel.login(
      email: _emailController.text,
      password: _passwordController.text,
    );
    if (success && mounted) {
      widget.onLoginSuccess();
    }
  }

  Future<void> _submitGoogleSignIn() async {
    FocusScope.of(context).unfocus();
    final success = await _viewModel.signInWithGoogle();
    if (success && mounted) {
      widget.onLoginSuccess();
    }
  }

  void _openForgotPassword() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ForgotPasswordScreen(
          initialEmail: _emailController.text.trim(),
          authService: _viewModel.authService,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _viewModel,
          builder: (context, _) {
            final isBusy = _viewModel.isBusy;
            final errorMessage = _viewModel.errorMessage;
            return SingleChildScrollView(
              padding:
                  const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (widget.onBack != null) ...[
                      IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        icon: const Icon(Icons.arrow_back_ios_new, size: 20),
                        onPressed: isBusy ? null : widget.onBack,
                      ),
                      const SizedBox(height: 20),
                    ] else
                      const SizedBox(height: 12),

                // Title and Subtitle
                Text(
                  'Welcome back',
                  style: AppTypography.serif(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Log in to continue your crochet journey.',
                  style: AppTypography.sans(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 24),

                // Log in / Sign up Switch Tabs
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceWarm,
                    borderRadius: BorderRadius.circular(25),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.05),
                                blurRadius: 4,
                                offset: const Offset(0, 1),
                              ),
                            ],
                          ),
                          child: Text(
                            'Log in',
                            textAlign: TextAlign.center,
                            style: AppTypography.sans(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: InkWell(
                          onTap: isBusy ? null : widget.onSwitchToSignUp,
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Text(
                              'Sign up',
                              textAlign: TextAlign.center,
                              style: AppTypography.sans(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),

                // Email Field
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
                  enabled: !isBusy,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  validator: AuthValidators.validateEmail,
                  onChanged: (_) => _viewModel.clearMessages(),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.mail_outline, size: 20, color: AppColors.textMuted),
                    hintText: 'Enter your email',
                  ),
                ),
                const SizedBox(height: 18),

                // Password Field
                Text(
                  'Password',
                  style: AppTypography.sans(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _passwordController,
                  enabled: !isBusy,
                  obscureText: _obscurePassword,
                  textInputAction: TextInputAction.done,
                  validator: (val) => AuthValidators.validatePassword(val),
                  onChanged: (_) => _viewModel.clearMessages(),
                  onFieldSubmitted: (_) => _submitLogin(),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.lock_outline, size: 20, color: AppColors.textMuted),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                        size: 20,
                        color: AppColors.textMuted,
                      ),
                      onPressed: () {
                        setState(() {
                          _obscurePassword = !_obscurePassword;
                        });
                      },
                    ),
                    hintText: 'Enter your password',
                  ),
                ),
                const SizedBox(height: 10),

                // Forgot Password Link
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: isBusy ? null : _openForgotPassword,
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      'Forgot password?',
                      style: AppTypography.sans(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),

                if (errorMessage != null) ...[
                  AuthMessageBanner(message: errorMessage),
                  const SizedBox(height: 16),
                ],

                // Log in Button
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: isBusy ? null : _submitLogin,
                    child: _viewModel.isEmailLoading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          )
                        : const Text('Log in'),
                  ),
                ),
                const SizedBox(height: 20),

                // Google Sign-In Button
                GoogleSignInButton(
                  onPressed: isBusy ? null : _submitGoogleSignIn,
                  isLoading: _viewModel.isGoogleLoading,
                ),
                const SizedBox(height: 28),

                // New to Loop & Lace? Sign up
                Center(
                  child: GestureDetector(
                    onTap: isBusy ? null : widget.onSwitchToSignUp,
                    child: RichText(
                      text: TextSpan(
                        text: 'New to Loop & Lace? ',
                        style: AppTypography.sans(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                        children: [
                          TextSpan(
                            text: 'Sign up',
                            style: AppTypography.sans(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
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
