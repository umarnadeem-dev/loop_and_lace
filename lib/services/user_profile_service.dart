import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/user_profile.dart';
import '../utils/screen_catalog.dart';
import 'firestore_batches.dart';

/// User-friendly exception for Firestore profile & vendor application failures.
class UserProfileException implements Exception {
  final String message;
  final String? code;

  const UserProfileException(this.message, {this.code});

  @override
  String toString() => message;
}

/// Storage abstraction so `UserProfileService` stays decoupled from UI and
/// can be unit-tested without live Firestore network calls.
abstract class UserProfileStore {
  bool get isAvailable;

  Future<Map<String, dynamic>?> getUserDoc(String uid);
  Stream<Map<String, dynamic>?> watchUserDoc(String uid);
  Future<void> createUserDoc(String uid, Map<String, dynamic> data);
  Future<void> updateUserDoc(String uid, Map<String, dynamic> data);

  Future<Map<String, dynamic>?> getVendorDoc(String uid);
  Stream<Map<String, dynamic>?> watchVendorDoc(String uid);
  Future<void> createVendorDoc(String uid, Map<String, dynamic> data);
  Future<void> updateVendorDoc(String uid, Map<String, dynamic> data);

  /// Copies a new studio name to all listings of the vendor.
  Future<void> renameMaker(String vendorId, String makerName);
}

class FirestoreUserProfileStore implements UserProfileStore {
  FirestoreUserProfileStore({FirebaseFirestore? firestore})
      : _injectedFirestore = firestore;

  final FirebaseFirestore? _injectedFirestore;

  @override
  bool get isAvailable =>
      _injectedFirestore != null || Firebase.apps.isNotEmpty;

  FirebaseFirestore get _db =>
      _injectedFirestore ?? FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> _userRef(String uid) =>
      _db.collection('users').doc(uid);

  DocumentReference<Map<String, dynamic>> _vendorRef(String uid) =>
      _db.collection('vendors').doc(uid);

  @override
  Future<Map<String, dynamic>?> getUserDoc(String uid) async {
    final snap = await _userRef(uid).get();
    return snap.data();
  }

  @override
  Stream<Map<String, dynamic>?> watchUserDoc(String uid) {
    return _userRef(uid).snapshots().map((snap) => snap.data());
  }

  @override
  Future<void> createUserDoc(String uid, Map<String, dynamic> data) async {
    final ref = _userRef(uid);
    await _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (!snap.exists) {
        tx.set(ref, data);
      }
    });
  }

  @override
  Future<void> updateUserDoc(String uid, Map<String, dynamic> data) {
    return _userRef(uid).update(data);
  }

  @override
  Future<Map<String, dynamic>?> getVendorDoc(String uid) async {
    final snap = await _vendorRef(uid).get();
    return snap.data();
  }

  @override
  Stream<Map<String, dynamic>?> watchVendorDoc(String uid) {
    return _vendorRef(uid).snapshots().map((snap) => snap.data());
  }

  @override
  Future<void> createVendorDoc(String uid, Map<String, dynamic> data) async {
    final ref = _vendorRef(uid);
    await _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (!snap.exists) {
        tx.set(ref, data);
      }
    });
  }

  @override
  Future<void> updateVendorDoc(String uid, Map<String, dynamic> data) {
    return _vendorRef(uid).update(data);
  }

  @override
  Future<void> renameMaker(String vendorId, String makerName) {
    return updateProductsWhereEqual(
      _db,
      field: 'vendorId',
      value: vendorId,
      data: {'maker': makerName},
    );
  }
}

/// Manages persistent user profiles (`users/{uid}`) and vendor applications
/// (`vendors/{uid}`) in Cloud Firestore.
class UserProfileService {
  UserProfileService({
    UserProfileStore? store,
    bool? useServerTimestamps,
  })  : _store = store ?? FirestoreUserProfileStore(),
        _useServerTimestamps = useServerTimestamps ?? (store == null);

  static final UserProfileService instance = UserProfileService();

  final UserProfileStore _store;
  final bool _useServerTimestamps;
  final Map<String, Future<void>> _userLocks = {};
  final Map<String, Future<void>> _vendorLocks = {};

  bool get isAvailable => _store.isAvailable;

  Future<T> _withLock<T>(
    Map<String, Future<void>> locks,
    String uid,
    Future<T> Function() action,
  ) async {
    final previous = locks[uid] ?? Future<void>.value();
    final completer = Completer<void>();
    locks[uid] = completer.future;
    try {
      await previous.catchError((_) {});
      return await action();
    } finally {
      if (!completer.isCompleted) {
        completer.complete();
      }
      if (identical(locks[uid], completer.future)) {
        locks.remove(uid);
      }
    }
  }

  /// Ensures a `users/{uid}` document exists for [user].
  ///
  /// - New users are always created with `role: 'customer'`.
  /// - Existing users retain their persisted `role` and profile fields.
  /// - If [applyAsVendor] is true, submits a `'Pending'` vendor application
  ///   in `vendors/{uid}` instead of granting vendor privileges directly.
  Future<UserProfile> ensureUserDocument(
    User user, {
    String? preferredName,
    bool applyAsVendor = false,
  }) async {
    final fallbackProfile = _fallbackFromAuth(user, preferredName: preferredName);
    if (!isAvailable) {
      return fallbackProfile;
    }

    return _withLock(_userLocks, user.uid, () async {
      try {
        final existing = await _store.getUserDoc(user.uid);
        UserProfile profile;

        if (existing == null) {
          await _store.createUserDoc(
            user.uid,
            fallbackProfile.toCreateMap(useServerTimestamp: _useServerTimestamps),
          );
          profile = fallbackProfile;
        } else {
          profile = UserProfile.fromMap(existing, uid: user.uid);
          // Backfill missing name/email/photoUrl from Auth without touching role.
          final patch = <String, dynamic>{};
          if (profile.name.isEmpty && fallbackProfile.name.isNotEmpty) {
            patch['name'] = fallbackProfile.name;
            profile = profile.copyWith(name: fallbackProfile.name);
          }
          if (profile.email.isEmpty && fallbackProfile.email.isNotEmpty) {
            patch['email'] = fallbackProfile.email;
            profile = profile.copyWith(email: fallbackProfile.email);
          }
          if ((profile.photoUrl == null || profile.photoUrl!.isEmpty) &&
              (user.photoURL?.isNotEmpty ?? false)) {
            patch['photoUrl'] = user.photoURL;
            profile = profile.copyWith(photoUrl: user.photoURL);
          }
          if (patch.isNotEmpty) {
            patch['updatedAt'] = _useServerTimestamps
                ? FieldValue.serverTimestamp()
                : DateTime.now().toIso8601String();
            await _store.updateUserDoc(user.uid, patch);
          }
        }

        if (applyAsVendor && profile.role == AppRole.customer) {
          final existingVendor = await _store.getVendorDoc(user.uid);
          if (existingVendor == null) {
            final studioName = profile.displayNameOrEmail;
            await submitVendorApplication(
              uid: user.uid,
              studioName: studioName,
              bio: 'Handmade crochet creations by $studioName',
              location: profile.city,
            );
          }
        }

        return profile;
      } on FirebaseException catch (e) {
        throw UserProfileException(
          _mapFirestoreError(e, 'Unable to load your profile.'),
          code: e.code,
        );
      } catch (e) {
        if (e is UserProfileException) rethrow;
        throw const UserProfileException(
          'Unable to sync your profile right now. Please try again.',
        );
      }
    });
  }

  /// Streams the Firestore `users/{uid}` profile for [user], creating it
  /// automatically if the authenticated user has no profile document yet.
  Stream<UserProfile> watchUserProfile(User user) async* {
    final fallback = _fallbackFromAuth(user);
    if (!isAvailable) {
      yield fallback;
      return;
    }

    try {
      await ensureUserDocument(user);
    } catch (_) {
      // Continue to stream; Firestore snapshot or fallback will handle UI.
    }

    yield* _store.watchUserDoc(user.uid).map((data) {
      if (data == null) return fallback;
      return UserProfile.fromMap(data, uid: user.uid);
    });
  }

  Future<UserProfile?> getUserProfile(String uid) async {
    if (!isAvailable) return null;
    try {
      final data = await _store.getUserDoc(uid);
      if (data == null) return null;
      return UserProfile.fromMap(data, uid: uid);
    } on FirebaseException catch (e) {
      throw UserProfileException(
        _mapFirestoreError(e, 'Unable to fetch user profile.'),
        code: e.code,
      );
    }
  }

  /// Updates editable profile fields in `users/{uid}`.
  /// Never modifies `role` or `uid`.
  Future<void> updateProfile({
    required String uid,
    required String name,
    required String bio,
    required String city,
    required String phone,
    required String skillLevel,
    required String favoriteCategory,
    String? photoUrl,
  }) async {
    if (!isAvailable) {
      throw const UserProfileException(
        'Database is not configured yet. Profile changes could not be saved.',
        code: 'not-configured',
      );
    }

    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw const UserProfileException(
        'Full name cannot be empty.',
        code: 'invalid-argument',
      );
    }

    try {
      final updateModel = UserProfile(
        uid: uid,
        name: trimmedName,
        email: '',
        bio: bio.trim(),
        city: city.trim(),
        phone: phone.trim(),
        skillLevel: skillLevel.trim(),
        favoriteCategory: favoriteCategory.trim(),
        photoUrl: photoUrl,
      );
      await _store.updateUserDoc(
        uid,
        updateModel.toProfileUpdateMap(
          useServerTimestamp: _useServerTimestamps,
        ),
      );
    } on FirebaseException catch (e) {
      throw UserProfileException(
        _mapFirestoreError(e, 'Unable to save profile changes.'),
        code: e.code,
      );
    }
  }

  Stream<VendorApplication?> watchVendorApplication(String uid) {
    if (!isAvailable) {
      return Stream<VendorApplication?>.value(null);
    }
    return _store.watchVendorDoc(uid).map((data) {
      if (data == null) return null;
      return VendorApplication.fromMap(data, uid: uid);
    });
  }

  Future<VendorApplication?> getVendorApplication(String uid) async {
    if (!isAvailable) return null;
    try {
      final data = await _store.getVendorDoc(uid);
      if (data == null) return null;
      return VendorApplication.fromMap(data, uid: uid);
    } on FirebaseException catch (e) {
      throw UserProfileException(
        _mapFirestoreError(e, 'Unable to check vendor application status.'),
        code: e.code,
      );
    }
  }

  /// Submits a new vendor application in `vendors/{uid}` with `status: 'Pending'`.
  /// Admin approval is required before `users/{uid}.role` becomes `'vendor'`.
  Future<VendorApplication> submitVendorApplication({
    required String uid,
    required String studioName,
    required String bio,
    required String location,
  }) async {
    if (!isAvailable) {
      throw const UserProfileException(
        'Database is not configured yet.',
        code: 'not-configured',
      );
    }

    final trimmedStudio = studioName.trim();
    if (trimmedStudio.length < 2) {
      throw const UserProfileException(
        'Please enter a studio or shop name (at least 2 characters).',
        code: 'invalid-argument',
      );
    }

    return _withLock(_vendorLocks, uid, () async {
      try {
        final existing = await _store.getVendorDoc(uid);
        if (existing != null) {
          return VendorApplication.fromMap(existing, uid: uid);
        }

        final application = VendorApplication(
          uid: uid,
          ownerUid: uid,
          studioName: trimmedStudio,
          bio: bio.trim().isNotEmpty
              ? bio.trim()
              : 'Handmade crochet creations by $trimmedStudio',
          location: location.trim().isNotEmpty ? location.trim() : 'Lahore',
          status: 'Pending',
        );
        await _store.createVendorDoc(
          uid,
          application.toCreateMap(useServerTimestamp: _useServerTimestamps),
        );
        return application;
      } on FirebaseException catch (e) {
        throw UserProfileException(
          _mapFirestoreError(e, 'Unable to submit vendor application.'),
          code: e.code,
        );
      }
    });
  }

  /// Saves the public studio profile of an approved vendor.
  Future<void> updateStudioProfile({
    required VendorApplication studio,
    required String studioName,
    required String bio,
    required String location,
    required String imagePath,
  }) async {
    if (!isAvailable) {
      throw const UserProfileException(
        'Database is not configured yet.',
        code: 'not-configured',
      );
    }
    final name = studioName.trim();
    if (name.length < 2) {
      throw const UserProfileException(
        'Please enter a studio or shop name (at least 2 characters).',
        code: 'invalid-argument',
      );
    }
    try {
      await _store.updateVendorDoc(studio.uid, {
        'name': name,
        'avatarLetter': name[0].toUpperCase(),
        'bio': bio.trim(),
        'location': location.trim(),
        'imagePath': imagePath,
        'updatedAt': _useServerTimestamps
            ? FieldValue.serverTimestamp()
            : DateTime.now().toIso8601String(),
      });
      if (name != studio.studioName) {
        await _store.renameMaker(studio.uid, name);
      }
    } on FirebaseException catch (e) {
      throw UserProfileException(
        _mapFirestoreError(e, 'Unable to save your studio profile.'),
        code: e.code,
      );
    }
  }

  UserProfile _fallbackFromAuth(User user, {String? preferredName}) {
    final resolvedName = (preferredName != null && preferredName.trim().isNotEmpty)
        ? preferredName.trim()
        : (user.displayName?.trim() ?? '');
    return UserProfile(
      uid: user.uid,
      name: resolvedName,
      email: user.email?.trim() ?? '',
      photoUrl: user.photoURL,
      role: AppRole.customer,
    );
  }

  static String _mapFirestoreError(FirebaseException e, String fallback) {
    switch (e.code) {
      case 'permission-denied':
        return 'You do not have permission to perform this action.';
      case 'unavailable':
        return 'Database is temporarily unavailable. Please check your connection.';
      case 'not-found':
        return 'Requested profile record was not found.';
      default:
        return e.message?.isNotEmpty == true ? e.message! : fallback;
    }
  }
}
