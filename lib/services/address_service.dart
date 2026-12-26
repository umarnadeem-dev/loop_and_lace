import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/user_address.dart';

/// User-friendly exception for Firestore address CRUD errors.
class AddressException implements Exception {
  final String message;
  final String? code;

  const AddressException(this.message, {this.code});

  @override
  String toString() => message;
}

class AddressRecord {
  final String id;
  final Map<String, dynamic> data;

  const AddressRecord({required this.id, required this.data});
}

/// Storage abstraction so `AddressService` remains decoupled from UI
/// and unit-testable without live Firestore network calls.
abstract class AddressStore {
  bool get isAvailable;

  Stream<List<AddressRecord>> watchAddresses(String uid);
  Future<List<AddressRecord>> listAddresses(String uid);
  Future<String> createAddress(
    String uid,
    Map<String, dynamic> data, {
    required bool clearOtherDefaults,
  });
  Future<void> updateAddress(
    String uid,
    String addressId,
    Map<String, dynamic> data, {
    required bool clearOtherDefaults,
  });
  Future<void> deleteAddress(String uid, String addressId);
  Future<void> setDefaultAddress(
    String uid,
    String addressId, {
    required dynamic updatedAt,
  });
}

class FirestoreAddressStore implements AddressStore {
  FirestoreAddressStore({FirebaseFirestore? firestore})
      : _injectedFirestore = firestore;

  final FirebaseFirestore? _injectedFirestore;

  @override
  bool get isAvailable =>
      _injectedFirestore != null || Firebase.apps.isNotEmpty;

  FirebaseFirestore get _db =>
      _injectedFirestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _addressesRef(String uid) =>
      _db.collection('users').doc(uid).collection('addresses');

  @override
  Stream<List<AddressRecord>> watchAddresses(String uid) {
    return _addressesRef(uid)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => AddressRecord(id: doc.id, data: doc.data()))
              .toList(),
        );
  }

  @override
  Future<List<AddressRecord>> listAddresses(String uid) async {
    final snap = await _addressesRef(uid)
        .orderBy('createdAt', descending: true)
        .get();
    return snap.docs
        .map((doc) => AddressRecord(id: doc.id, data: doc.data()))
        .toList();
  }

  @override
  Future<String> createAddress(
    String uid,
    Map<String, dynamic> data, {
    required bool clearOtherDefaults,
  }) async {
    final col = _addressesRef(uid);
    final docRef = col.doc();

    if (!clearOtherDefaults) {
      await docRef.set(data);
      return docRef.id;
    }

    final batch = _db.batch();
    final existingDefaults =
        await col.where('isDefault', isEqualTo: true).get();
    for (final doc in existingDefaults.docs) {
      batch.update(doc.reference, {
        'isDefault': false,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    batch.set(docRef, data);
    await batch.commit();
    return docRef.id;
  }

  @override
  Future<void> updateAddress(
    String uid,
    String addressId,
    Map<String, dynamic> data, {
    required bool clearOtherDefaults,
  }) async {
    final col = _addressesRef(uid);
    final docRef = col.doc(addressId);

    if (!clearOtherDefaults) {
      await docRef.update(data);
      return;
    }

    final batch = _db.batch();
    final existingDefaults =
        await col.where('isDefault', isEqualTo: true).get();
    for (final doc in existingDefaults.docs) {
      if (doc.id != addressId) {
        batch.update(doc.reference, {
          'isDefault': false,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    }
    batch.update(docRef, data);
    await batch.commit();
  }

  @override
  Future<void> deleteAddress(String uid, String addressId) {
    return _addressesRef(uid).doc(addressId).delete();
  }

  @override
  Future<void> setDefaultAddress(
    String uid,
    String addressId, {
    required dynamic updatedAt,
  }) async {
    final col = _addressesRef(uid);
    final batch = _db.batch();
    final existingDefaults =
        await col.where('isDefault', isEqualTo: true).get();
    for (final doc in existingDefaults.docs) {
      if (doc.id != addressId) {
        batch.update(doc.reference, {
          'isDefault': false,
          'updatedAt': updatedAt,
        });
      }
    }
    batch.update(col.doc(addressId), {
      'isDefault': true,
      'updatedAt': updatedAt,
    });
    await batch.commit();
  }
}

/// Encapsulates Firestore CRUD operations for `users/{uid}/addresses/{addressId}`.
class AddressService {
  AddressService({
    AddressStore? store,
    bool? useServerTimestamps,
  })  : _store = store ?? FirestoreAddressStore(),
        _useServerTimestamps = useServerTimestamps ?? (store == null);

  static final AddressService instance = AddressService();

  final AddressStore _store;
  final bool _useServerTimestamps;

  bool get isAvailable => _store.isAvailable;

  Stream<List<UserAddress>> watchAddresses(String uid) {
    if (!isAvailable || uid.trim().isEmpty) {
      return Stream<List<UserAddress>>.value(const []);
    }
    return _store.watchAddresses(uid).map((records) {
      final list = records
          .map((r) => UserAddress.fromMap(r.data, id: r.id))
          .toList();
      // Keep newest first even while pending serverTimestamp resolves locally.
      list.sort((a, b) {
        final aTime = a.createdAt;
        final bTime = b.createdAt;
        if (aTime == null && bTime == null) return 0;
        if (aTime == null) return -1;
        if (bTime == null) return 1;
        return bTime.compareTo(aTime);
      });
      return list;
    });
  }

  Future<String> addAddress({
    required String uid,
    required UserAddress address,
  }) async {
    _ensureConfigured(uid);
    _validateAddress(address);

    try {
      final existing = await _store.listAddresses(uid);
      final parsedExisting =
          existing.map((r) => UserAddress.fromMap(r.data, id: r.id)).toList();

      final duplicate = parsedExisting.any(
        (item) => item.duplicateKey == address.duplicateKey,
      );
      if (duplicate) {
        throw const AddressException(
          'This address is already saved in your address book.',
          code: 'already-exists',
        );
      }

      final shouldBeDefault = address.isDefault || parsedExisting.isEmpty;
      final modelToCreate = address.copyWith(isDefault: shouldBeDefault);

      return await _store.createAddress(
        uid,
        modelToCreate.toCreateMap(useServerTimestamp: _useServerTimestamps),
        clearOtherDefaults: shouldBeDefault && parsedExisting.isNotEmpty,
      );
    } on AddressException {
      rethrow;
    } on FirebaseException catch (e) {
      throw AddressException(
        _mapFirestoreError(e, 'Unable to save address right now.'),
        code: e.code,
      );
    } catch (_) {
      throw const AddressException(
        'Unable to save address right now. Please try again.',
      );
    }
  }

  Future<void> updateAddress({
    required String uid,
    required UserAddress address,
  }) async {
    _ensureConfigured(uid);
    if (address.id.trim().isEmpty) {
      throw const AddressException(
        'Invalid address identifier.',
        code: 'invalid-argument',
      );
    }
    _validateAddress(address);

    try {
      final existing = await _store.listAddresses(uid);
      final parsedExisting =
          existing.map((r) => UserAddress.fromMap(r.data, id: r.id)).toList();

      final duplicate = parsedExisting.any(
        (item) =>
            item.id != address.id && item.duplicateKey == address.duplicateKey,
      );
      if (duplicate) {
        throw const AddressException(
          'Another saved address already matches these details.',
          code: 'already-exists',
        );
      }

      await _store.updateAddress(
        uid,
        address.id,
        address.toUpdateMap(useServerTimestamp: _useServerTimestamps),
        clearOtherDefaults: address.isDefault,
      );
    } on AddressException {
      rethrow;
    } on FirebaseException catch (e) {
      throw AddressException(
        _mapFirestoreError(e, 'Unable to update address right now.'),
        code: e.code,
      );
    } catch (_) {
      throw const AddressException(
        'Unable to update address right now. Please try again.',
      );
    }
  }

  Future<void> setDefaultAddress({
    required String uid,
    required String addressId,
  }) async {
    _ensureConfigured(uid);
    if (addressId.trim().isEmpty) {
      throw const AddressException(
        'Invalid address identifier.',
        code: 'invalid-argument',
      );
    }

    try {
      final updatedAt = _useServerTimestamps
          ? FieldValue.serverTimestamp()
          : DateTime.now().toIso8601String();
      await _store.setDefaultAddress(
        uid,
        addressId,
        updatedAt: updatedAt,
      );
    } on FirebaseException catch (e) {
      throw AddressException(
        _mapFirestoreError(e, 'Unable to set default address.'),
        code: e.code,
      );
    } catch (_) {
      throw const AddressException(
        'Unable to set default address. Please try again.',
      );
    }
  }

  Future<void> deleteAddress({
    required String uid,
    required String addressId,
  }) async {
    _ensureConfigured(uid);
    if (addressId.trim().isEmpty) {
      throw const AddressException(
        'Invalid address identifier.',
        code: 'invalid-argument',
      );
    }

    try {
      await _store.deleteAddress(uid, addressId);
    } on FirebaseException catch (e) {
      throw AddressException(
        _mapFirestoreError(e, 'Unable to delete address right now.'),
        code: e.code,
      );
    } catch (_) {
      throw const AddressException(
        'Unable to delete address right now. Please try again.',
      );
    }
  }

  void _ensureConfigured(String uid) {
    if (!isAvailable) {
      throw const AddressException(
        'Database is not configured yet.',
        code: 'not-configured',
      );
    }
    if (uid.trim().isEmpty) {
      throw const AddressException(
        'Please log in to manage your saved addresses.',
        code: 'unauthenticated',
      );
    }
  }

  void _validateAddress(UserAddress address) {
    if (address.recipientName.trim().length < 2) {
      throw const AddressException(
        'Please enter a valid recipient name.',
        code: 'invalid-argument',
      );
    }
    final digitsOnlyPhone =
        address.phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitsOnlyPhone.length < 7) {
      throw const AddressException(
        'Please enter a valid phone number.',
        code: 'invalid-argument',
      );
    }
    if (address.streetAddress.trim().length < 3) {
      throw const AddressException(
        'Please enter a complete street / house address.',
        code: 'invalid-argument',
      );
    }
    if (address.city.trim().isEmpty) {
      throw const AddressException(
        'Please select a city.',
        code: 'invalid-argument',
      );
    }
    if (address.postalCode.trim().isEmpty ||
        address.postalCode.trim().length < 4) {
      throw const AddressException(
        'Please enter a valid postal code.',
        code: 'invalid-argument',
      );
    }
  }

  static String _mapFirestoreError(FirebaseException e, String fallback) {
    switch (e.code) {
      case 'permission-denied':
        return 'You do not have permission to access these addresses.';
      case 'unavailable':
        return 'Database is temporarily unavailable. Please check your connection.';
      case 'not-found':
        return 'This address no longer exists.';
      default:
        return e.message?.isNotEmpty == true ? e.message! : fallback;
    }
  }
}
