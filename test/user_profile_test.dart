import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loop_and_lace/main.dart';
import 'package:loop_and_lace/models/user_profile.dart';
import 'package:loop_and_lace/screens/auth/signup_screen.dart';
import 'package:loop_and_lace/services/auth_service.dart';
import 'package:loop_and_lace/services/user_profile_service.dart';
import 'package:loop_and_lace/utils/screen_catalog.dart';

class InMemoryUserProfileStore implements UserProfileStore {
  final Map<String, Map<String, dynamic>> users = {};
  final Map<String, Map<String, dynamic>> vendors = {};
  final bool enforceSecurityRules;
  final Duration artificialDelay;
  final StreamController<String> _userChanges =
      StreamController<String>.broadcast();
  final StreamController<String> _vendorChanges =
      StreamController<String>.broadcast();

  InMemoryUserProfileStore({
    this.enforceSecurityRules = false,
    this.artificialDelay = Duration.zero,
  });

  @override
  bool get isAvailable => true;

  @override
  Future<Map<String, dynamic>?> getUserDoc(String uid) async {
    if (artificialDelay > Duration.zero) {
      await Future<void>.delayed(artificialDelay);
    }
    return users[uid] == null ? null : Map<String, dynamic>.from(users[uid]!);
  }

  @override
  Stream<Map<String, dynamic>?> watchUserDoc(String uid) {
    return Stream<Map<String, dynamic>?>.multi((controller) {
      controller.add(users[uid] == null ? null : Map.from(users[uid]!));
      final sub = _userChanges.stream
          .where((id) => id == uid)
          .listen((_) => controller.add(
                users[uid] == null ? null : Map.from(users[uid]!),
              ));
      controller.onCancel = sub.cancel;
    });
  }

  @override
  Future<void> createUserDoc(String uid, Map<String, dynamic> data) async {
    if (artificialDelay > Duration.zero) {
      await Future<void>.delayed(artificialDelay);
    }
    if (enforceSecurityRules) {
      if (users.containsKey(uid)) {
        if (data.containsKey('createdAt') ||
            data['role'] != users[uid]!['role'] ||
            data['uid'] != users[uid]!['uid']) {
          throw FirebaseException(
            plugin: 'cloud_firestore',
            code: 'permission-denied',
            message: 'Missing or insufficient permissions.',
          );
        }
      } else if (data['uid'] != uid ||
          data['role'] != 'customer' ||
          !data.containsKey('name') ||
          !data.containsKey('email')) {
        throw FirebaseException(
          plugin: 'cloud_firestore',
          code: 'permission-denied',
          message: 'Missing or insufficient permissions.',
        );
      }
    }
    users[uid] = Map<String, dynamic>.from(data);
    _userChanges.add(uid);
  }

  @override
  Future<void> updateUserDoc(String uid, Map<String, dynamic> data) async {
    if (enforceSecurityRules) {
      if (data.containsKey('role') ||
          data.containsKey('uid') ||
          data.containsKey('createdAt')) {
        throw FirebaseException(
          plugin: 'cloud_firestore',
          code: 'permission-denied',
          message: 'Missing or insufficient permissions.',
        );
      }
    }
    final existing = users[uid] ?? <String, dynamic>{};
    users[uid] = {...existing, ...data};
    _userChanges.add(uid);
  }

  @override
  Future<Map<String, dynamic>?> getVendorDoc(String uid) async {
    if (artificialDelay > Duration.zero) {
      await Future<void>.delayed(artificialDelay);
    }
    return vendors[uid] == null
        ? null
        : Map<String, dynamic>.from(vendors[uid]!);
  }

  @override
  Stream<Map<String, dynamic>?> watchVendorDoc(String uid) {
    return Stream<Map<String, dynamic>?>.multi((controller) {
      controller.add(vendors[uid] == null ? null : Map.from(vendors[uid]!));
      final sub = _vendorChanges.stream
          .where((id) => id == uid)
          .listen((_) => controller.add(
                vendors[uid] == null ? null : Map.from(vendors[uid]!),
              ));
      controller.onCancel = sub.cancel;
    });
  }

  @override
  Future<void> createVendorDoc(String uid, Map<String, dynamic> data) async {
    if (artificialDelay > Duration.zero) {
      await Future<void>.delayed(artificialDelay);
    }
    if (enforceSecurityRules) {
      if (vendors.containsKey(uid)) {
        throw FirebaseException(
          plugin: 'cloud_firestore',
          code: 'permission-denied',
          message: 'Missing or insufficient permissions.',
        );
      }
      if (data['ownerUid'] != uid ||
          data['status'] != 'Pending' ||
          data['rating'] != 0 ||
          data['totalOrders'] != 0 ||
          data['reviewsCount'] != 0) {
        throw FirebaseException(
          plugin: 'cloud_firestore',
          code: 'permission-denied',
          message: 'Missing or insufficient permissions.',
        );
      }
    }
    vendors[uid] = Map<String, dynamic>.from(data);
    _vendorChanges.add(uid);
  }

  final List<(String, String)> renamedMakers = [];

  @override
  Future<void> updateVendorDoc(String uid, Map<String, dynamic> data) async {
    vendors[uid]!.addAll(data);
    _vendorChanges.add(uid);
  }

  @override
  Future<void> renameMaker(String vendorId, String makerName) async {
    renamedMakers.add((vendorId, makerName));
  }

  /// Simulates an Admin approving a pending vendor in Firestore.
  void adminApproveVendor(String uid) {
    if (vendors[uid] != null) {
      vendors[uid] = {...vendors[uid]!, 'status': 'Active'};
      _vendorChanges.add(uid);
    }
    if (users[uid] != null) {
      users[uid] = {...users[uid]!, 'role': 'vendor'};
      _userChanges.add(uid);
    }
  }
}

class _FakeAuthUser extends Fake implements User {
  _FakeAuthUser({
    required this.uid,
    this.email,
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

class _FakeUserCredential extends Fake implements UserCredential {
  _FakeUserCredential(this._user);

  final User? _user;

  @override
  User? get user => _user;
}

class _FakeFirebaseAuth extends Fake implements FirebaseAuth {
  _FakeFirebaseAuth({User? initialUser}) : _currentUser = initialUser;

  User? _currentUser;
  final StreamController<User?> _controller =
      StreamController<User?>.broadcast();

  @override
  User? get currentUser => _currentUser;

  @override
  Stream<User?> userChanges() {
    return Stream<User?>.multi((controller) {
      controller.add(_currentUser);
      final sub = _controller.stream.listen(controller.add);
      controller.onCancel = sub.cancel;
    });
  }

  @override
  Future<UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    final user = _FakeAuthUser(
      uid: 'new-uid-${email.hashCode.abs()}',
      email: email,
      displayName: null,
    );
    _currentUser = user;
    // Mirror Firebase Auth: userChanges fires immediately before updateDisplayName.
    _controller.add(user);
    return _FakeUserCredential(user);
  }
}

void main() {
  group('UserProfile model', () {
    test('toCreateMap enforces customer role and toProfileUpdateMap omits role',
        () {
      const profile = UserProfile(
        uid: 'u1',
        name: 'Umar Nadeem',
        email: 'umar@example.com',
        role: AppRole.admin,
        city: 'Islamabad',
        phone: '+92 300 0000000',
        bio: 'Crochet maker',
      );

      final createMap = profile.toCreateMap(useServerTimestamp: false);
      expect(createMap['role'], 'customer');
      expect(createMap['uid'], 'u1');
      expect(createMap['createdAt'], isNotNull);

      final updateMap = profile.toProfileUpdateMap(useServerTimestamp: false);
      expect(updateMap.containsKey('role'), isFalse);
      expect(updateMap.containsKey('uid'), isFalse);
      expect(updateMap.containsKey('createdAt'), isFalse);
      expect(updateMap['city'], 'Islamabad');
      expect(updateMap['name'], 'Umar Nadeem');
    });
  });

  group('UserProfileService', () {
    test(
        'ensureUserDocument creates customer doc, preserves existing role, and creates Pending vendor application',
        () async {
      final store = InMemoryUserProfileStore();
      final service = UserProfileService(
        store: store,
        useServerTimestamps: false,
      );

      final authUser = _FakeAuthUser(
        uid: 'uid-1',
        email: 'hina@example.com',
        displayName: 'Hina Crafts',
      );

      final created = await service.ensureUserDocument(
        authUser,
        applyAsVendor: true,
      );

      expect(created.role, AppRole.customer);
      expect(store.users['uid-1']?['role'], 'customer');
      expect(store.vendors['uid-1']?['status'], 'Pending');
      expect(store.vendors['uid-1']?['ownerUid'], 'uid-1');

      // Admin approves vendor in Firestore
      store.adminApproveVendor('uid-1');

      // Re-login preserves persisted vendor role
      final reloaded = await service.ensureUserDocument(authUser);
      expect(reloaded.role, AppRole.vendor);
    });

    test(
        'concurrent ensureUserDocument calls during signup do not trigger permission-denied',
        () async {
      final store = InMemoryUserProfileStore(
        enforceSecurityRules: true,
        artificialDelay: const Duration(milliseconds: 10),
      );
      final service = UserProfileService(
        store: store,
        useServerTimestamps: false,
      );

      // Simulate AuthGate's watchUserProfile running before displayName is set,
      // racing with SignUpScreen's ensureUserDocument(preferredName, applyAsVendor).
      final authGateUser = _FakeAuthUser(
        uid: 'race-uid',
        email: 'race@example.com',
        displayName: null,
      );
      final signUpUser = _FakeAuthUser(
        uid: 'race-uid',
        email: 'race@example.com',
        displayName: 'Ayesha Noor',
      );

      final results = await Future.wait([
        service.ensureUserDocument(authGateUser),
        service.ensureUserDocument(
          signUpUser,
          preferredName: 'Ayesha Noor',
          applyAsVendor: true,
        ),
      ]);

      expect(results[1].name, 'Ayesha Noor');
      expect(results[1].role, AppRole.customer);
      expect(store.users['race-uid']?['name'], 'Ayesha Noor');
      expect(store.users['race-uid']?['role'], 'customer');
      expect(store.vendors['race-uid']?['status'], 'Pending');
      expect(store.vendors['race-uid']?['rating'], 0);
    });
  });

  group('Customer & Vendor Signup Flows with AuthGate', () {
    testWidgets(
        'Customer signup creates user doc without permission error and enters Customer shell',
        (WidgetTester tester) async {
      final store = InMemoryUserProfileStore(
        enforceSecurityRules: true,
        artificialDelay: const Duration(milliseconds: 10),
      );
      final authService = AuthService(firebaseAuth: _FakeFirebaseAuth());
      final profileService =
          UserProfileService(store: store, useServerTimestamps: false);

      await tester.pumpWidget(
        LoopAndLaceApp(
          authService: authService,
          userProfileService: profileService,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Get started'));
      await tester.pumpAndSettle();

      expect(find.byType(SignUpScreen), findsOneWidget);
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Zara Ahmed');
      await tester.enterText(fields.at(1), 'zara@example.com');
      await tester.enterText(fields.at(2), 'secret123');
      await tester.enterText(fields.at(3), 'secret123');

      final createBtn = find.widgetWithText(ElevatedButton, 'Create account');
      await tester.ensureVisible(createBtn);
      await tester.tap(createBtn);
      await tester.pumpAndSettle();

      expect(
        find.text('You do not have permission to perform this action.'),
        findsNothing,
      );
      expect(find.text('Hello, Zara'), findsOneWidget);
      expect(store.users.length, 1);
      final createdUser = store.users.values.first;
      expect(createdUser['name'], 'Zara Ahmed');
      expect(createdUser['role'], 'customer');
      expect(store.vendors, isEmpty);
    });

    testWidgets(
        'Vendor signup creates customer doc + Pending vendor application without permission error',
        (WidgetTester tester) async {
      final store = InMemoryUserProfileStore(
        enforceSecurityRules: true,
        artificialDelay: const Duration(milliseconds: 10),
      );
      final authService = AuthService(firebaseAuth: _FakeFirebaseAuth());
      final profileService =
          UserProfileService(store: store, useServerTimestamps: false);

      await tester.pumpWidget(
        LoopAndLaceApp(
          authService: authService,
          userProfileService: profileService,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Get started'));
      await tester.pumpAndSettle();

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Hina Studio');
      await tester.enterText(fields.at(1), 'hina.vendor@example.com');
      await tester.enterText(fields.at(2), 'secret123');
      await tester.enterText(fields.at(3), 'secret123');

      final vendorCard = find.text('Vendor');
      await tester.ensureVisible(vendorCard);
      await tester.tap(vendorCard);
      await tester.pumpAndSettle();

      final createBtn = find.widgetWithText(ElevatedButton, 'Create account');
      await tester.ensureVisible(createBtn);
      await tester.tap(createBtn);
      await tester.pumpAndSettle();

      expect(
        find.text('You do not have permission to perform this action.'),
        findsNothing,
      );
      expect(find.text('Hello, Hina'), findsOneWidget);
      expect(store.users.length, 1);
      final createdUser = store.users.values.first;
      expect(createdUser['role'], 'customer');
      expect(store.vendors.length, 1);
      final createdVendor = store.vendors.values.first;
      expect(createdVendor['status'], 'Pending');
      expect(createdVendor['name'], 'Hina Studio');

      // Profile tab should show Pending status
      await tester.tap(find.text('Me'));
      await tester.pumpAndSettle();
      expect(find.text('Vendor application (Pending)'), findsOneWidget);
    });
  });

  group('Role-based AuthGate & Profile Editing', () {
    testWidgets(
        'Customer sees customer shell, hides Admin panel, can edit profile and apply as vendor',
        (WidgetTester tester) async {
      final store = InMemoryUserProfileStore();
      final user = _FakeAuthUser(
        uid: 'cust-1',
        email: 'sana@example.com',
        displayName: 'Sana Khan',
      );
      store.users['cust-1'] = {
        'uid': 'cust-1',
        'name': 'Sana Khan',
        'email': 'sana@example.com',
        'bio': 'Yarn lover',
        'city': 'Lahore',
        'phone': '+92 300 1112233',
        'skillLevel': 'Beginner',
        'favoriteCategory': 'Amigurumi',
        'role': 'customer',
      };

      final authService =
          AuthService(firebaseAuth: _FakeFirebaseAuth(initialUser: user));
      final profileService =
          UserProfileService(store: store, useServerTimestamps: false);

      await tester.pumpWidget(
        LoopAndLaceApp(
          authService: authService,
          userProfileService: profileService,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Hello, Sana'), findsOneWidget);

      // Go to Profile (Me) tab
      await tester.tap(find.text('Me'));
      await tester.pumpAndSettle();

      expect(find.text('Sana Khan'), findsOneWidget);
      expect(find.text('Admin Control Panel'), findsNothing);
      expect(find.text('Become a vendor'), findsOneWidget);

      // Edit profile and verify Firestore store updates
      await tester.tap(find.text('Sana Khan'));
      await tester.pumpAndSettle();

      expect(find.text('Edit Profile'), findsOneWidget);
      final nameField = find.byType(TextField).first;
      await tester.enterText(nameField, 'Sana Malik');

      final saveBtn = find.widgetWithText(ElevatedButton, 'Save Changes');
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(store.users['cust-1']?['name'], 'Sana Malik');
      expect(find.text('Sana Malik'), findsOneWidget);

      // Tap "Become a vendor" -> opens application sheet (does NOT grant vendor shell)
      final becomeVendorBtn = find.text('Become a vendor');
      await tester.ensureVisible(becomeVendorBtn);
      await tester.tap(becomeVendorBtn);
      await tester.pumpAndSettle();

      expect(find.text('Apply to Become a Vendor'), findsOneWidget);
      final sheetFields = find.byType(TextFormField);
      await tester.enterText(sheetFields.at(0), 'Sana Crochet');
      await tester.enterText(sheetFields.at(1), 'Cozy handmade blankets');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Submit Application'));
      await tester.pumpAndSettle();

      expect(store.vendors['cust-1']?['status'], 'Pending');
      expect(store.users['cust-1']?['role'], 'customer');
      expect(find.text('Vendor application (Pending)'), findsOneWidget);
    });

    testWidgets('Persisted vendor role opens Vendor Studio directly',
        (WidgetTester tester) async {
      final store = InMemoryUserProfileStore();
      final user = _FakeAuthUser(
        uid: 'vend-1',
        email: 'sage@example.com',
        displayName: 'Sage Studio',
      );
      store.users['vend-1'] = {
        'uid': 'vend-1',
        'name': 'Sage Studio',
        'email': 'sage@example.com',
        'role': 'vendor',
      };

      final authService =
          AuthService(firebaseAuth: _FakeFirebaseAuth(initialUser: user));
      final profileService =
          UserProfileService(store: store, useServerTimestamps: false);

      await tester.pumpWidget(
        LoopAndLaceApp(
          authService: authService,
          userProfileService: profileService,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Vendor Studio'), findsOneWidget);
    });

    testWidgets('Persisted admin role opens Admin Panel directly',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      final store = InMemoryUserProfileStore();
      final user = _FakeAuthUser(
        uid: 'adm-1',
        email: 'admin@example.com',
        displayName: 'Super Admin',
      );
      store.users['adm-1'] = {
        'uid': 'adm-1',
        'name': 'Super Admin',
        'email': 'admin@example.com',
        'role': 'admin',
      };

      final authService =
          AuthService(firebaseAuth: _FakeFirebaseAuth(initialUser: user));
      final profileService =
          UserProfileService(store: store, useServerTimestamps: false);

      await tester.pumpWidget(
        LoopAndLaceApp(
          authService: authService,
          userProfileService: profileService,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Admin Panel'), findsOneWidget);
    });
  });
}
