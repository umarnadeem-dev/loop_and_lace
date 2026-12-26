import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../models/user_profile.dart';
import '../../services/auth_service.dart';
import '../../services/user_profile_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/screen_catalog.dart';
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
  bool _showLoginAfterLogout = false;

  AuthService get _authService => widget.authService ?? AuthService.instance;
  UserProfileService get _userProfileService =>
      widget.userProfileService ?? UserProfileService.instance;

  void _handleAuthenticated(BuildContext context, AppRole _) {
    if (!mounted) return;
    setState(() {
      _showLoginAfterLogout = false;
    });
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  void _handleSignedOut() {
    if (!mounted) return;
    setState(() {
      _showLoginAfterLogout = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: _authService.userChanges,
      builder: (context, authSnapshot) {
        if (authSnapshot.connectionState == ConnectionState.waiting) {
          return const _AuthLoadingScreen();
        }

        final user = authSnapshot.data;
        if (user != null) {
          return StreamBuilder<UserProfile>(
            stream: _userProfileService.watchUserProfile(user),
            builder: (context, profileSnapshot) {
              if (profileSnapshot.connectionState == ConnectionState.waiting &&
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

              return widget.authenticatedBuilder(
                context,
                user,
                profile,
                _handleSignedOut,
              );
            },
          );
        }

        if (_showLoginAfterLogout) {
          return LoginScreen(
            authService: _authService,
            userProfileService: _userProfileService,
            onLoginSuccess: () =>
                _handleAuthenticated(context, AppRole.customer),
            onSwitchToSignUp: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (ctx) => SignUpScreen(
                    authService: _authService,
                    userProfileService: _userProfileService,
                    onSignUpSuccess: (role) => _handleAuthenticated(ctx, role),
                    onSwitchToLogin: () => Navigator.pop(ctx),
                    onBack: () => Navigator.pop(ctx),
                  ),
                ),
              );
            },
            onBack: () {
              setState(() => _showLoginAfterLogout = false);
            },
          );
        }

        return AuthFlowWrapper(
          authService: _authService,
          userProfileService: _userProfileService,
          onAuthenticated: (role) => _handleAuthenticated(context, role),
        );
      },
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
