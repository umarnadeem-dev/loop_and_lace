import 'package:flutter/material.dart';

import '../../services/auth_service.dart';
import '../../services/user_profile_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/auth_validators.dart';
import '../../utils/screen_catalog.dart';
import '../../widgets/auth_message_banner.dart';
import '../../widgets/google_sign_in_button.dart';

class SignUpScreen extends StatefulWidget {
  final Function(AppRole) onSignUpSuccess;
  final VoidCallback onSwitchToLogin;
  final VoidCallback onBack;
  final AuthService? authService;
  final UserProfileService? userProfileService;

  const SignUpScreen({
    super.key,
    required this.onSignUpSuccess,
    required this.onSwitchToLogin,
    required this.onBack,
    this.authService,
    this.userProfileService,
  });

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isEmailLoading = false;
  bool _isGoogleLoading = false;
  String? _errorMessage;
  AppRole _selectedRole = AppRole.customer;

  bool get _isBusy => _isEmailLoading || _isGoogleLoading;
  AuthService get _authService => widget.authService ?? AuthService.instance;
  UserProfileService get _userProfileService =>
      widget.userProfileService ?? UserProfileService.instance;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submitSignUp() async {
    FocusScope.of(context).unfocus();
    setState(() => _errorMessage = null);

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    setState(() => _isEmailLoading = true);
    try {
      final credential = await _authService.signUp(
        fullName: _nameController.text.trim(),
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
      final applyAsVendor = _selectedRole == AppRole.vendor;
      if (credential.user != null) {
        await _userProfileService.ensureUserDocument(
          credential.user!,
          preferredName: _nameController.text.trim(),
          applyAsVendor: applyAsVendor,
        );
      }
      if (!mounted) return;
      if (applyAsVendor) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Account created! Your vendor application has been submitted for admin approval.',
            ),
            backgroundColor: AppColors.primary,
          ),
        );
      }
      widget.onSignUpSuccess(AppRole.customer);
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } on UserProfileException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } finally {
      if (mounted) {
        setState(() => _isEmailLoading = false);
      }
    }
  }

  Future<void> _submitGoogleSignUp() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _errorMessage = null;
      _isGoogleLoading = true;
    });
    try {
      final credential = await _authService.signInWithGoogle();
      if (credential == null) return;
      final applyAsVendor = _selectedRole == AppRole.vendor;
      if (credential.user != null) {
        await _userProfileService.ensureUserDocument(
          credential.user!,
          applyAsVendor: applyAsVendor,
        );
      }
      if (!mounted) return;
      if (applyAsVendor) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Signed in! Your vendor application has been submitted for admin approval.',
            ),
            backgroundColor: AppColors.primary,
          ),
        );
      }
      widget.onSignUpSuccess(AppRole.customer);
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } on UserProfileException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } finally {
      if (mounted) {
        setState(() => _isGoogleLoading = false);
      }
    }
  }

  void _clearError() {
    if (_errorMessage != null) {
      setState(() => _errorMessage = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Back Button
                IconButton(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  icon: const Icon(Icons.arrow_back_ios_new, size: 20),
                  onPressed: _isBusy ? null : widget.onBack,
                ),
                const SizedBox(height: 20),

                // Title and Subtitle
                Text(
                  'Create account',
                  style: AppTypography.serif(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Join as a customer or a vendor.',
                  style: AppTypography.sans(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 24),

                // Switch Tabs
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
                        child: InkWell(
                          onTap: _isBusy ? null : widget.onSwitchToLogin,
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Text(
                              'Log in',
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
                            'Sign up',
                            textAlign: TextAlign.center,
                            style: AppTypography.sans(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Full Name
                Text(
                  'Full name',
                  style: AppTypography.sans(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _nameController,
                  enabled: !_isBusy,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  validator: AuthValidators.validateFullName,
                  onChanged: (_) => _clearError(),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.person_outline, size: 20, color: AppColors.textMuted),
                    hintText: 'Enter your name',
                  ),
                ),
                const SizedBox(height: 16),

                // Email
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
                  enabled: !_isBusy,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  validator: AuthValidators.validateEmail,
                  onChanged: (_) => _clearError(),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.mail_outline, size: 20, color: AppColors.textMuted),
                    hintText: 'Enter your email',
                  ),
                ),
                const SizedBox(height: 16),

                // Password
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
                  enabled: !_isBusy,
                  obscureText: _obscurePassword,
                  textInputAction: TextInputAction.next,
                  validator: (val) =>
                      AuthValidators.validatePassword(val, isSignUp: true),
                  onChanged: (_) => _clearError(),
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
                    hintText: 'Create a password (min. 6 characters)',
                  ),
                ),
                const SizedBox(height: 16),

                // Confirm Password
                Text(
                  'Confirm password',
                  style: AppTypography.sans(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _confirmPasswordController,
                  enabled: !_isBusy,
                  obscureText: _obscureConfirmPassword,
                  textInputAction: TextInputAction.done,
                  validator: (val) => AuthValidators.validateConfirmPassword(
                    val,
                    _passwordController.text,
                  ),
                  onChanged: (_) => _clearError(),
                  onFieldSubmitted: (_) => _submitSignUp(),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.lock_outline, size: 20, color: AppColors.textMuted),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscureConfirmPassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 20,
                        color: AppColors.textMuted,
                      ),
                      onPressed: () {
                        setState(() {
                          _obscureConfirmPassword = !_obscureConfirmPassword;
                        });
                      },
                    ),
                    hintText: 'Re-enter your password',
                  ),
                ),
                const SizedBox(height: 20),

                // "I want to" selector
                Text(
                  'I want to',
                  style: AppTypography.sans(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _buildRoleCard(
                        role: AppRole.customer,
                        title: 'Customer',
                        subtitle: 'Browse & buy',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildRoleCard(
                        role: AppRole.vendor,
                        title: 'Vendor',
                        subtitle: 'Apply to sell',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                if (_errorMessage != null) ...[
                  AuthMessageBanner(message: _errorMessage!),
                  const SizedBox(height: 16),
                ],

                // Create Account Button
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _isBusy ? null : _submitSignUp,
                    child: _isEmailLoading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          )
                        : const Text('Create account'),
                  ),
                ),
                const SizedBox(height: 20),

                // Google Sign-In Button
                GoogleSignInButton(
                  onPressed: _isBusy ? null : _submitGoogleSignUp,
                  isLoading: _isGoogleLoading,
                ),
                const SizedBox(height: 16),

                // Terms disclaimer
                Center(
                  child: Text(
                    'By signing up you agree to our Terms & Privacy Policy',
                    textAlign: TextAlign.center,
                    style: AppTypography.sans(
                      fontSize: 11,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRoleCard({
    required AppRole role,
    required String title,
    required String subtitle,
  }) {
    final isSelected = _selectedRole == role;
    return GestureDetector(
      onTap: _isBusy
          ? null
          : () {
              setState(() {
                _selectedRole = role;
              });
            },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.blush.withValues(alpha: 0.4) : AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.border,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: AppTypography.sans(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: isSelected ? AppColors.primary : AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: AppTypography.sans(
                fontSize: 11,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
