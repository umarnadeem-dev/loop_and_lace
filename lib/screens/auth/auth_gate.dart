import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../services/auth_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/screen_catalog.dart';
import 'login_screen.dart';
import 'signup_screen.dart';
import 'welcome_screen.dart';

typedef AuthenticatedShellBuilder = Widget Function(
  BuildContext context,
  User user,
  AppRole role,
  VoidCallback onSignedOut,
);

/// Listens to Firebase Auth session state and routes users automatically
/// between the authenticated app and the onboarding/login flow.
class AuthGate extends StatefulWidget {
  final AuthService? authService;
  final AuthenticatedShellBuilder authenticatedBuilder;

  const AuthGate({
    super.key,
    this.authService,
    required this.authenticatedBuilder,
  });

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool _showLoginAfterLogout = false;
  AppRole _activeRole = AppRole.customer;

  AuthService get _authService => widget.authService ?? AuthService.instance;

  void _handleAuthenticated(BuildContext context, AppRole role) {
    if (!mounted) return;
    setState(() {
      _activeRole = role;
      _showLoginAfterLogout = false;
    });
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  void _handleSignedOut() {
    if (!mounted) return;
    setState(() {
      _activeRole = AppRole.customer;
      _showLoginAfterLogout = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: _authService.userChanges,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _AuthLoadingScreen();
        }

        final user = snapshot.data;
        if (user != null) {
          return widget.authenticatedBuilder(
            context,
            user,
            _activeRole,
            _handleSignedOut,
          );
        }

        if (_showLoginAfterLogout) {
          return LoginScreen(
            authService: _authService,
            onLoginSuccess: () =>
                _handleAuthenticated(context, AppRole.customer),
            onSwitchToSignUp: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (ctx) => SignUpScreen(
                    authService: _authService,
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
  final Function(AppRole role)? onAuthenticated;

  const AuthFlowWrapper({
    super.key,
    this.authService,
    this.onAuthenticated,
  });

  AuthService get _resolvedAuthService => authService ?? AuthService.instance;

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
