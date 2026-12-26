import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loop_and_lace/main.dart';
import 'package:loop_and_lace/services/auth_service.dart';
import 'package:loop_and_lace/services/user_profile_service.dart';

import 'user_profile_test.dart';

class _TestUser extends Fake implements User {
  _TestUser({
    required this.uid,
    required this.email,
    this.displayName,
  });

  @override
  final String uid;

  @override
  final String? email;

  @override
  String? displayName;

  @override
  String? get photoURL => null;

  @override
  Future<void> updateDisplayName(String? value) async {
    displayName = value;
  }

  @override
  Future<void> reload() async {}
}

class _TestFirebaseAuth extends Fake implements FirebaseAuth {
  _TestFirebaseAuth({User? initialUser}) : _currentUser = initialUser;

  User? _currentUser;
  final StreamController<User?> _controller =
      StreamController<User?>.broadcast();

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
  Future<void> signOut() async {
    _currentUser = null;
    _controller.add(null);
  }
}

void main() {
  testWidgets('Shows Welcome screen when no user is signed in',
      (WidgetTester tester) async {
    final authService = AuthService(firebaseAuth: _TestFirebaseAuth());
    final profileService = UserProfileService(
      store: InMemoryUserProfileStore(),
      useServerTimestamps: false,
    );
    await tester.pumpWidget(
      LoopAndLaceApp(
        authService: authService,
        userProfileService: profileService,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Loop & Lace'), findsOneWidget);
    expect(find.text('Get started'), findsOneWidget);
    expect(find.text('I already have an account'), findsOneWidget);
  });

  testWidgets('Automatically shows Home screen when user session exists',
      (WidgetTester tester) async {
    final authService = AuthService(
      firebaseAuth: _TestFirebaseAuth(
        initialUser: _TestUser(
          uid: 'user-1',
          email: 'umar@example.com',
          displayName: 'Umar Nadeem',
        ),
      ),
    );
    final profileService = UserProfileService(
      store: InMemoryUserProfileStore(),
      useServerTimestamps: false,
    );
    await tester.pumpWidget(
      LoopAndLaceApp(
        authService: authService,
        userProfileService: profileService,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Hello, Umar'), findsOneWidget);
    expect(find.text('Trending handmade'), findsOneWidget);
  });
}
