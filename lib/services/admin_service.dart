import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/catalog_models.dart';
import '../models/marketplace_models.dart';
import '../models/user_profile.dart';
import '../utils/local_image_gallery.dart';
import '../utils/screen_catalog.dart';

class AdminException implements Exception {
  final String message;
  final String? code;

  const AdminException(this.message, {this.code});

  @override
  String toString() => message;
}

class AdminDocRecord {
  final String id;
  final Map<String, dynamic> data;

  const AdminDocRecord({required this.id, required this.data});
}

abstract class AdminStore {
  bool get isAvailable;

  Stream<List<AdminDocRecord>> watchVendors();
  Stream<List<AdminDocRecord>> watchUsers();
  Stream<List<AdminDocRecord>> watchAllProducts();
  Stream<List<AdminDocRecord>> watchAllOrders();
  Stream<List<AdminDocRecord>> watchCategories();

  Future<void> setVendorAndUserRole({
    required String vendorId,
    required String vendorStatus,
    required String userRole,
    required dynamic updatedAt,
  });

  Future<void> updateUserRole({
    required String uid,
    required String role,
    required dynamic updatedAt,
  });

  Future<void> updateProductFields(
    String productId,
    Map<String, dynamic> data,
  );

  Future<void> deleteProductWithSteps(String productId);

  Future<void> createCategory(
    String categoryId,
    Map<String, dynamic> data,
  );
  Future<void> updateCategory(
    String categoryId,
    Map<String, dynamic> data,
  );
  Future<void> deleteCategory(String categoryId);

  Future<void> createNotification(String uid, Map<String, dynamic> data);
}

class FirestoreAdminStore implements AdminStore {
  FirestoreAdminStore({FirebaseFirestore? firestore})
      : _injectedFirestore = firestore;

  final FirebaseFirestore? _injectedFirestore;

  @override
  bool get isAvailable =>
      _injectedFirestore != null || Firebase.apps.isNotEmpty;

  FirebaseFirestore get _db =>
      _injectedFirestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _vendorsRef =>
      _db.collection('vendors');

  CollectionReference<Map<String, dynamic>> get _usersRef =>
      _db.collection('users');

  CollectionReference<Map<String, dynamic>> get _productsRef =>
      _db.collection('products');

  CollectionReference<Map<String, dynamic>> get _ordersRef =>
      _db.collection('orders');

  CollectionReference<Map<String, dynamic>> get _categoriesRef =>
      _db.collection('categories');

  @override
  Stream<List<AdminDocRecord>> watchVendors() {
    return _vendorsRef.snapshots().map(
          (snap) => snap.docs
              .map((d) => AdminDocRecord(id: d.id, data: d.data()))
              .toList(),
        );
  }

  @override
  Stream<List<AdminDocRecord>> watchUsers() {
    return _usersRef.snapshots().map(
          (snap) => snap.docs
              .map((d) => AdminDocRecord(id: d.id, data: d.data()))
              .toList(),
        );
  }

  @override
  Stream<List<AdminDocRecord>> watchAllProducts() {
    return _productsRef.snapshots().map(
          (snap) => snap.docs
              .map((d) => AdminDocRecord(id: d.id, data: d.data()))
              .toList(),
        );
  }

  @override
  Stream<List<AdminDocRecord>> watchAllOrders() {
    return _ordersRef.snapshots().map(
          (snap) => snap.docs
              .map((d) => AdminDocRecord(id: d.id, data: d.data()))
              .toList(),
        );
  }

  @override
  Stream<List<AdminDocRecord>> watchCategories() {
    return _categoriesRef.orderBy('order').snapshots().map(
          (snap) => snap.docs
              .map((d) => AdminDocRecord(id: d.id, data: d.data()))
              .toList(),
        );
  }

  @override
  Future<void> setVendorAndUserRole({
    required String vendorId,
    required String vendorStatus,
    required String userRole,
    required dynamic updatedAt,
  }) async {
    final batch = _db.batch();
    batch.update(_vendorsRef.doc(vendorId), {
      'status': vendorStatus,
      'updatedAt': updatedAt,
    });
    final userSnap = await _usersRef.doc(vendorId).get();
    if (userSnap.exists) {
      batch.update(_usersRef.doc(vendorId), {
        'role': userRole,
        'updatedAt': updatedAt,
      });
    }
    await batch.commit();
  }

  @override
  Future<void> updateUserRole({
    required String uid,
    required String role,
    required dynamic updatedAt,
  }) async {
    final batch = _db.batch();
    batch.update(_usersRef.doc(uid), {
      'role': role,
      'updatedAt': updatedAt,
    });
    final vendorSnap = await _vendorsRef.doc(uid).get();
    if (vendorSnap.exists && role != 'admin') {
      batch.update(_vendorsRef.doc(uid), {
        'status': role == 'vendor' ? 'Active' : 'Suspended',
        'updatedAt': updatedAt,
      });
    }
    await batch.commit();
  }

  @override
  Future<void> updateProductFields(
    String productId,
    Map<String, dynamic> data,
  ) {
    return _productsRef.doc(productId).update(data);
  }

  @override
  Future<void> deleteProductWithSteps(String productId) async {
    final stepsSnap =
        await _productsRef.doc(productId).collection('steps').get();
    final batch = _db.batch();
    for (final doc in stepsSnap.docs) {
      batch.delete(doc.reference);
    }
    batch.delete(_productsRef.doc(productId));
    await batch.commit();
  }

  @override
  Future<void> createCategory(
    String categoryId,
    Map<String, dynamic> data,
  ) {
    return _categoriesRef.doc(categoryId).set(data);
  }

  @override
  Future<void> updateCategory(
    String categoryId,
    Map<String, dynamic> data,
  ) {
    return _categoriesRef.doc(categoryId).update(data);
  }

  @override
  Future<void> deleteCategory(String categoryId) {
    return _categoriesRef.doc(categoryId).delete();
  }

  @override
  Future<void> createNotification(String uid, Map<String, dynamic> data) {
    return _usersRef.doc(uid).collection('notifications').add(data);
  }
}

/// Manages Admin operations: vendor approvals, user management,
/// catalog moderation, order oversight, and category CRUD.
class AdminService {
  AdminService({
    AdminStore? store,
    bool? useServerTimestamps,
  })  : _store = store ?? FirestoreAdminStore(),
        _useServerTimestamps = useServerTimestamps ?? (store == null);

  static final AdminService instance = AdminService();

  final AdminStore _store;
  final bool _useServerTimestamps;

  bool get isAvailable => _store.isAvailable;

  dynamic _nowTs() => _useServerTimestamps
      ? FieldValue.serverTimestamp()
      : DateTime.now().toIso8601String();

  Stream<List<VendorApplication>> watchVendors() {
    if (!isAvailable) {
      return Stream<List<VendorApplication>>.value(const []);
    }
    return _store.watchVendors().map((records) {
      final list = records
          .map((r) => VendorApplication.fromMap(r.data, uid: r.id))
          .toList();
      list.sort((a, b) {
        if (a.isPending && !b.isPending) return -1;
        if (!a.isPending && b.isPending) return 1;
        return a.studioName.compareTo(b.studioName);
      });
      return list;
    });
  }

  Stream<List<UserProfile>> watchUsers() {
    if (!isAvailable) {
      return Stream<List<UserProfile>>.value(const []);
    }
    return _store.watchUsers().map((records) {
      final list = records
          .map((r) => UserProfile.fromMap(r.data, uid: r.id))
          .toList();
      list.sort((a, b) => a.displayNameOrEmail.compareTo(b.displayNameOrEmail));
      return list;
    });
  }

  Stream<List<CatalogListing>> watchAllListings() {
    if (!isAvailable) {
      return Stream<List<CatalogListing>>.value(const []);
    }
    return _store.watchAllProducts().map((records) {
      final list = records
          .map((r) => CatalogListing.fromMap(r.data, id: r.id))
          .toList();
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

  Stream<List<OrderRecord>> watchAllOrders() {
    if (!isAvailable) {
      return Stream<List<OrderRecord>>.value(const []);
    }
    return _store.watchAllOrders().map((records) {
      final list = records
          .map((r) => OrderRecord.fromMap(r.data, id: r.id))
          .toList();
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

  Stream<List<CategoryItem>> watchCategories() {
    if (!isAvailable) {
      return Stream<List<CategoryItem>>.value(const []);
    }
    return _store.watchCategories().map(
          (records) => records
              .map((r) => CategoryItem.fromMap(r.data, id: r.id))
              .toList(),
        );
  }

  Future<void> approveVendor(VendorApplication vendor) async {
    _ensureConfigured();
    try {
      await _store.setVendorAndUserRole(
        vendorId: vendor.uid,
        vendorStatus: 'Active',
        userRole: 'vendor',
        updatedAt: _nowTs(),
      );
      try {
        await _store.createNotification(
          vendor.uid,
          AppNotificationRecord(
            id: '',
            title: 'Vendor studio approved!',
            subtitle:
                'Congratulations! "${vendor.studioName}" is now an active Loop & Lace maker.',
            type: 'vendor',
          ).toCreateMap(useServerTimestamp: _useServerTimestamps),
        );
      } catch (_) {}
    } on FirebaseException catch (e) {
      throw AdminException(
        _mapError(e, 'Unable to approve vendor.'),
        code: e.code,
      );
    }
  }

  Future<void> suspendOrRejectVendor(VendorApplication vendor) async {
    _ensureConfigured();
    try {
      await _store.setVendorAndUserRole(
        vendorId: vendor.uid,
        vendorStatus: 'Suspended',
        userRole: 'customer',
        updatedAt: _nowTs(),
      );
      try {
        await _store.createNotification(
          vendor.uid,
          AppNotificationRecord(
            id: '',
            title: 'Vendor application update',
            subtitle:
                'Your vendor status for "${vendor.studioName}" has been set to Suspended.',
            type: 'vendor',
          ).toCreateMap(useServerTimestamp: _useServerTimestamps),
        );
      } catch (_) {}
    } on FirebaseException catch (e) {
      throw AdminException(
        _mapError(e, 'Unable to update vendor status.'),
        code: e.code,
      );
    }
  }

  Future<void> setUserRole({
    required String uid,
    required AppRole newRole,
  }) async {
    _ensureConfigured();
    if (newRole == AppRole.admin) {
      throw const AdminException(
        'Admin privileges must be managed in Firebase Console for security.',
        code: 'permission-denied',
      );
    }
    try {
      await _store.updateUserRole(
        uid: uid,
        role: UserProfile.roleToString(newRole),
        updatedAt: _nowTs(),
      );
    } on FirebaseException catch (e) {
      throw AdminException(
        _mapError(e, 'Unable to update user role.'),
        code: e.code,
      );
    }
  }

  Future<void> setListingActive({
    required String productId,
    required bool isActive,
  }) async {
    _ensureConfigured();
    try {
      await _store.updateProductFields(productId, {
        'isActive': isActive,
        'updatedAt': _nowTs(),
      });
    } on FirebaseException catch (e) {
      throw AdminException(
        _mapError(e, 'Unable to update listing visibility.'),
        code: e.code,
      );
    }
  }

  Future<void> deleteListing(String productId) async {
    _ensureConfigured();
    try {
      await _store.deleteProductWithSteps(productId);
    } on FirebaseException catch (e) {
      throw AdminException(
        _mapError(e, 'Unable to delete listing.'),
        code: e.code,
      );
    }
  }

  Future<void> saveCategory({
    String? existingId,
    required String name,
    required String imagePath,
    required int order,
  }) async {
    _ensureConfigured();
    final trimmedName = name.trim();
    if (trimmedName.length < 2) {
      throw const AdminException(
        'Category name must be at least 2 characters.',
        code: 'invalid-argument',
      );
    }

    final resolvedImage = LocalImageGallery.isValidLocalAssetPath(imagePath)
        ? imagePath.trim()
        : LocalImageGallery.categoryImageFor(trimmedName);

    try {
      if (existingId != null && existingId.isNotEmpty) {
        await _store.updateCategory(existingId, {
          'name': trimmedName,
          'imagePath': resolvedImage,
          'order': order,
          'updatedAt': _nowTs(),
        });
      } else {
        final slug = trimmedName
            .toLowerCase()
            .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
            .replaceAll(RegExp(r'^_+|_+$'), '');
        final id = 'cat_${slug.isEmpty ? DateTime.now().millisecondsSinceEpoch : slug}';
        await _store.createCategory(
          id,
          CategoryItem(
            id: id,
            name: trimmedName,
            imagePath: resolvedImage,
            order: order,
          ).toMap(useServerTimestamp: _useServerTimestamps),
        );
      }
    } on FirebaseException catch (e) {
      throw AdminException(
        _mapError(e, 'Unable to save category.'),
        code: e.code,
      );
    }
  }

  Future<void> deleteCategory(String categoryId) async {
    _ensureConfigured();
    try {
      await _store.deleteCategory(categoryId);
    } on FirebaseException catch (e) {
      throw AdminException(
        _mapError(e, 'Unable to delete category.'),
        code: e.code,
      );
    }
  }

  void _ensureConfigured() {
    if (!isAvailable) {
      throw const AdminException(
        'Database is not configured yet.',
        code: 'not-configured',
      );
    }
  }

  static String _mapError(FirebaseException e, String fallback) {
    switch (e.code) {
      case 'permission-denied':
        return 'Admin permissions are required for this action.';
      case 'unavailable':
        return 'Database is temporarily unavailable.';
      default:
        return e.message?.isNotEmpty == true ? e.message! : fallback;
    }
  }
}
