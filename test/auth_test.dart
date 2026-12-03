import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loop_and_lace/main.dart';
import 'package:loop_and_lace/services/auth_service.dart';
import 'package:loop_and_lace/utils/auth_validators.dart';

class FakeUser extends Fake implements User {
  FakeUser({
    required this.uid,
    required this.email,
    this.displayName,
    this.onUpdated,
  });

  @override
  final String uid;

  @override
  final String? email;

  @override
  String? displayName;

  final void Function()? onUpdated;

  @override
  Future<void> updateDisplayName(String? value) async {
    displayName = value;
  }

  @override
  Future<void> reload() async {
    onUpdated?.call();
  }
}

class FakeUserCredential extends Fake implements UserCredential {
  FakeUserCredential(this.user);

  @override
  final User? user;
}

class FakeFirebaseAuth extends Fake implements FirebaseAuth {
  FakeFirebaseAuth({FakeUser? initialUser}) : _currentUser = initialUser;

  FakeUser? _currentUser;
  final StreamController<User?> _controller =
      StreamController<User?>.broadcast();

  final Map<String, ({String password, String? displayName})> _accounts = {};
  final List<String> resetEmailsSent = [];
  FirebaseAuthException? nextException;

  void seedAccount({
    required String email,
    required String password,
    String? displayName,
  }) {
    _accounts[email] = (password: password, displayName: displayName);
  }

  @override
  User? get currentUser => _currentUser;

  @override
  Stream<User?> userChanges() {
    return Stream<User?>.multi((listener) {
      listener.add(_currentUser);
      final sub = _controller.stream.listen(
        listener.add,
        onError: listener.addError,
      );
      listener.onCancel = sub.cancel;
    });
  }

  @override
  Future<UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    if (nextException != null) {
      final err = nextException!;
      nextException = null;
      throw err;
    }
    if (_accounts.containsKey(email)) {
      throw FirebaseAuthException(code: 'email-already-in-use');
    }
    _accounts[email] = (password: password, displayName: null);
    _currentUser = FakeUser(
      uid: 'uid-${_accounts.length}',
      email: email,
      onUpdated: () => _controller.add(_currentUser),
    );
    _controller.add(_currentUser);
    return FakeUserCredential(_currentUser);
  }

  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    if (nextException != null) {
      final err = nextException!;
      nextException = null;
      throw err;
    }
    final account = _accounts[email];
    if (account == null || account.password != password) {
      throw FirebaseAuthException(code: 'invalid-credential');
    }
    _currentUser = FakeUser(
      uid: 'uid-$email',
      email: email,
      displayName: account.displayName,
      onUpdated: () => _controller.add(_currentUser),
    );
    _controller.add(_currentUser);
    return FakeUserCredential(_currentUser);
  }

  @override
  Future<void> sendPasswordResetEmail({
    required String email,
    ActionCodeSettings? actionCodeSettings,
  }) async {
    if (nextException != null) {
      final err = nextException!;
      nextException = null;
      throw err;
    }
    resetEmailsSent.add(email);
  }

  @override
  Future<void> signOut() async {
    _currentUser = null;
    _controller.add(null);
  }
}

void main() {
  group('AuthValidators', () {
    test('validates full name properly', () {
      expect(AuthValidators.validateFullName(''), isNotNull);
      expect(AuthValidators.validateFullName('A'), isNotNull);
      expect(AuthValidators.validateFullName('Arbab Jabeen'), isNull);
    });

    test('validates email properly', () {
      expect(AuthValidators.validateEmail(''), isNotNull);
      expect(AuthValidators.validateEmail('invalid-email'), isNotNull);
      expect(AuthValidators.validateEmail('user@example.com'), isNull);
    });

    test('validates password and confirm password', () {
      expect(AuthValidators.validatePassword(''), isNotNull);
      expect(
        AuthValidators.validatePassword('12345', isSignUp: true),
        isNotNull,
      );
      expect(
        AuthValidators.validatePassword('123456', isSignUp: true),
        isNull,
      );
      expect(
        AuthValidators.validateConfirmPassword('', '123456'),
        isNotNull,
      );
      expect(
        AuthValidators.validateConfirmPassword('654321', '123456'),
        isNotNull,
      );
      expect(
        AuthValidators.validateConfirmPassword('123456', '123456'),
        isNull,
      );
    });
  });

  group('AuthService', () {
    test('signUp creates user, sets displayName, and maps duplicate error',
        () async {
      final fakeAuth = FakeFirebaseAuth();
      final authService = AuthService(firebaseAuth: fakeAuth);

      await authService.signUp(
        fullName: 'Sara Khan',
        email: 'sara@example.com',
        password: 'password123',
      );

      expect(authService.currentUser?.displayName, 'Sara Khan');
      expect(authService.currentUser?.email, 'sara@example.com');

      await expectLater(
        authService.signUp(
          fullName: 'Sara Khan',
          email: 'sara@example.com',
          password: 'password123',
        ),
        throwsA(
          isA<AuthException>().having(
            (e) => e.message,
            'message',
            'An account already exists with this email address.',
          ),
        ),
      );
    });

    test('signIn maps invalid credentials and sendPasswordResetEmail succeeds',
        () async {
      final fakeAuth = FakeFirebaseAuth()
        ..seedAccount(
          email: 'maker@example.com',
          password: 'secret123',
          displayName: 'Amina Tariq',
        );
      final authService = AuthService(firebaseAuth: fakeAuth);

      await expectLater(
        authService.signIn(email: 'maker@example.com', password: 'wrong'),
        throwsA(isA<AuthException>()),
      );

      await authService.signIn(
        email: 'maker@example.com',
        password: 'secret123',
      );
      expect(authService.currentUser?.displayName, 'Amina Tariq');

      await authService.sendPasswordResetEmail(email: 'maker@example.com');
      expect(fakeAuth.resetEmailsSent, ['maker@example.com']);
    });
  });

  group('End-to-end Authentication UI Flow', () {
    testWidgets(
        'Signup validation, signup success, home greeting, and logout to LoginScreen',
        (WidgetTester tester) async {
      final fakeAuth = FakeFirebaseAuth();
      final authService = AuthService(firebaseAuth: fakeAuth);

      await tester.pumpWidget(LoopAndLaceApp(authService: authService));
      await tester.pumpAndSettle();

      // Navigate from Welcome -> Sign Up
      await tester.tap(find.text('Get started'));
      await tester.pumpAndSettle();

      expect(find.text('Create account'), findsWidgets);

      // Submit empty form to verify validation errors
      final createAccountBtn =
          find.widgetWithText(ElevatedButton, 'Create account');
      await tester.ensureVisible(createAccountBtn);
      await tester.tap(createAccountBtn);
      await tester.pumpAndSettle();

      expect(find.text('Please enter your full name'), findsOneWidget);
      expect(find.text('Please enter your email address'), findsOneWidget);
      expect(find.text('Please enter your password'), findsOneWidget);
      expect(find.text('Please confirm your password'), findsOneWidget);

      // Fill valid signup details with mismatched confirm password first
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Zainab Ali');
      await tester.enterText(fields.at(1), 'zainab@example.com');
      await tester.enterText(fields.at(2), 'crochet123');
      await tester.enterText(fields.at(3), 'different123');

      await tester.ensureVisible(createAccountBtn);
      await tester.tap(createAccountBtn);
      await tester.pumpAndSettle();
      expect(find.text('Passwords do not match'), findsOneWidget);

      // Fix confirm password and submit
      await tester.enterText(fields.at(3), 'crochet123');
      await tester.ensureVisible(createAccountBtn);
      await tester.tap(createAccountBtn);
      await tester.pumpAndSettle();

      // Home screen should display logged-in user's name
      expect(find.text('Hello, Zainab'), findsOneWidget);

      // Navigate to Profile (Me) tab and verify full name + email
      await tester.tap(find.text('Me'));
      await tester.pumpAndSettle();
      expect(find.text('Zainab Ali'), findsOneWidget);
      expect(find.text('zainab@example.com'), findsOneWidget);

      // Tap Logout -> signs out and returns to LoginScreen
      final logoutItem = find.text('Logout');
      await tester.ensureVisible(logoutItem);
      await tester.tap(logoutItem);
      await tester.pumpAndSettle();

      expect(find.text('Welcome back'), findsOneWidget);
      expect(authService.currentUser, isNull);
    });

    testWidgets('Login error handling, forgot password flow, and login success',
        (WidgetTester tester) async {
      final fakeAuth = FakeFirebaseAuth()
        ..seedAccount(
          email: 'arbab@example.com',
          password: 'password123',
          displayName: 'Arbab Jabeen',
        );
      final authService = AuthService(firebaseAuth: fakeAuth);

      await tester.pumpWidget(LoopAndLaceApp(authService: authService));
      await tester.pumpAndSettle();

      // Welcome -> Login
      await tester.tap(find.text('I already have an account'));
      await tester.pumpAndSettle();

      // Forgot password flow
      await tester.tap(find.text('Forgot password?'));
      await tester.pumpAndSettle();

      expect(find.text('Forgot password?'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField), 'arbab@example.com');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Send reset link'));
      await tester.pumpAndSettle();

      expect(fakeAuth.resetEmailsSent, ['arbab@example.com']);
      expect(find.textContaining('Password reset link sent'), findsOneWidget);

      // Return to LoginScreen
      await tester.tap(find.text('Back to Log in'));
      await tester.pumpAndSettle();

      // Try wrong password first
      final loginFields = find.byType(TextFormField);
      await tester.enterText(loginFields.at(0), 'arbab@example.com');
      await tester.enterText(loginFields.at(1), 'wrongpass');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Log in'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Invalid email or password. Please check your credentials and try again.',
        ),
        findsOneWidget,
      );

      // Enter valid password and log in
      await tester.enterText(loginFields.at(1), 'password123');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Log in'));
      await tester.pumpAndSettle();

      expect(find.text('Hello, Arbab'), findsOneWidget);
    });
  });
}
