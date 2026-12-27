import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../models/user_profile.dart';
import '../../services/auth_service.dart';
import '../../services/user_profile_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/screen_catalog.dart';
import '../../viewmodels/shell_viewmodels.dart';
import 'login_screen.dart';
import 'signup_screen.dart';
import 'welcome_screen.dart';

typedef AuthenticatedShellBuilder = Widget Function(
  BuildContext context,
  User user,
  UserProfile profile,
  VoidCallback onSignedOut,
);

/// Listens to Firebase Auth session state and Firestore `users/{uid}` profile
/// to route users automatically with their persisted role.
class AuthGate extends StatefulWidget {
  final AuthService? authService;
  final UserProfileService? userProfileService;
  final AuthenticatedShellBuilder authenticatedBuilder;

  const AuthGate({
    super.key,
    this.authService,
    this.userProfileService,
    required this.authenticatedBuilder,
  });

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late final AuthGateViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = AuthGateViewModel(
      authService: widget.authService,
      userProfileService: widget.userProfileService,
    );
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  void _handleAuthenticated(BuildContext context, AppRole _) {
    if (!mounted) return;
    _viewModel.markAuthenticated();
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  void _handleSignedOut() {
    if (!mounted) return;
    _viewModel.showLoginScreen();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        return StreamBuilder<User?>(
          stream: _viewModel.userChanges,
          builder: (context, authSnapshot) {
            if (authSnapshot.connectionState == ConnectionState.waiting) {
              return const _AuthLoadingScreen();
            }

            final user = authSnapshot.data;
            if (user != null) {
              return StreamBuilder<UserProfile>(
                stream: _viewModel.watchUserProfile(user),
                builder: (context, profileSnapshot) {
                  if (profileSnapshot.connectionState ==
                          ConnectionState.waiting &&
                      !profileSnapshot.hasData) {
                    return const _AuthLoadingScreen();
                  }

                  final profile = profileSnapshot.data ??
                      UserProfile(
                        uid: user.uid,
                        name: user.displayName?.trim() ?? '',
                        email: user.email?.trim() ?? '',
                        photoUrl: user.photoURL,
                        role: AppRole.customer,
                      );

                  if (profile.isBlocked) {
                    return _BlockedAccountScreen(
                      onSignOut: () async {
                        try {
                          await _viewModel.authService.signOut();
                          _handleSignedOut();
                        } on AuthException catch (e) {
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(e.message)),
                          );
                        }
                      },
                    );
                  }

                  return widget.authenticatedBuilder(
                    context,
                    user,
                    profile,
                    _handleSignedOut,
                  );
                },
              );
            }

            if (_viewModel.showLoginAfterLogout) {
              return LoginScreen(
                authService: _viewModel.authService,
                userProfileService: _viewModel.userProfileService,
                onLoginSuccess: () =>
                    _handleAuthenticated(context, AppRole.customer),
                onSwitchToSignUp: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (ctx) => SignUpScreen(
                        authService: _viewModel.authService,
                        userProfileService: _viewModel.userProfileService,
                        onSignUpSuccess: (role) =>
                            _handleAuthenticated(ctx, role),
                        onSwitchToLogin: () => Navigator.pop(ctx),
                        onBack: () => Navigator.pop(ctx),
                      ),
                    ),
                  );
                },
                onBack: _viewModel.showWelcomeScreen,
              );
            }

            return AuthFlowWrapper(
              authService: _viewModel.authService,
              userProfileService: _viewModel.userProfileService,
              onAuthenticated: (role) => _handleAuthenticated(context, role),
            );
          },
        );
      },
    );
  }
}

class _BlockedAccountScreen extends StatelessWidget {
  final VoidCallback onSignOut;

  const _BlockedAccountScreen({required this.onSignOut});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.block, size: 44, color: AppColors.primary),
              const SizedBox(height: 14),
              Text(
                'Your account is blocked',
                style: AppTypography.serif(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'An admin has blocked this account. Email care@loopandlace.pk if you think this is a mistake.',
                textAlign: TextAlign.center,
                style: AppTypography.sans(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: onSignOut,
                child: const Text('Sign out'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AuthLoadingScreen extends StatelessWidget {
  const _AuthLoadingScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Loop & Lace',
              style: AppTypography.serif(
                fontSize: 30,
                fontWeight: FontWeight.bold,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 18),
            const CircularProgressIndicator(
              color: AppColors.primary,
              strokeWidth: 2.6,
            ),
          ],
        ),
      ),
    );
  }
}

/// Coordinates Welcome -> Login <-> SignUp navigation without duplicate route code.
class AuthFlowWrapper extends StatelessWidget {
  final AuthService? authService;
  final UserProfileService? userProfileService;
  final Function(AppRole role)? onAuthenticated;

  const AuthFlowWrapper({
    super.key,
    this.authService,
    this.userProfileService,
    this.onAuthenticated,
  });

  AuthService get _resolvedAuthService => authService ?? AuthService.instance;
  UserProfileService get _resolvedProfileService =>
      userProfileService ?? UserProfileService.instance;

  void _finishAuth(BuildContext context, AppRole role) {
    if (onAuthenticated != null) {
      onAuthenticated!(role);
      return;
    }
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  void _openLogin(BuildContext context, {bool replace = false}) {
    final route = MaterialPageRoute(
      builder: (ctx) => LoginScreen(
        authService: _resolvedAuthService,
        userProfileService: _resolvedProfileService,
        onLoginSuccess: () => _finishAuth(ctx, AppRole.customer),
        onSwitchToSignUp: () => _openSignUp(ctx, replace: true),
        onBack: () => Navigator.pop(ctx),
      ),
    );
    if (replace) {
      Navigator.pushReplacement(context, route);
    } else {
      Navigator.push(context, route);
    }
  }

  void _openSignUp(BuildContext context, {bool replace = false}) {
    final route = MaterialPageRoute(
      builder: (ctx) => SignUpScreen(
        authService: _resolvedAuthService,
        userProfileService: _resolvedProfileService,
        onSignUpSuccess: (role) => _finishAuth(ctx, role),
        onSwitchToLogin: () => _openLogin(ctx, replace: true),
        onBack: () => Navigator.pop(ctx),
      ),
    );
    if (replace) {
      Navigator.pushReplacement(context, route);
    } else {
      Navigator.push(context, route);
    }
  }

  @override
  Widget build(BuildContext context) {
    return WelcomeScreen(
      onGetStarted: () => _openSignUp(context),
      onAlreadyHaveAccount: () => _openLogin(context),
    );
  }
}
