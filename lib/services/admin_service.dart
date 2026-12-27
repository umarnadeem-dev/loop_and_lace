import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/app_models.dart';
import '../models/catalog_models.dart';
import '../models/marketplace_models.dart';
import '../models/user_profile.dart';
import '../utils/image_source.dart';
import '../utils/local_image_gallery.dart';
import '../utils/screen_catalog.dart';
import 'firestore_batches.dart';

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

  // Generic access used by the review, request, ticket, and order tools.
  Stream<List<AdminDocRecord>> watchCollection(String collection);
  Future<Map<String, dynamic>?> getDoc(String collection, String id);
  Future<void> updateDoc(
    String collection,
    String id,
    Map<String, dynamic> data,
  );
  Future<void> deleteDoc(String collection, String id);

  /// Updates every product whose [field] equals [value].
  Future<void> updateProductsWhere(
    String field,
    String value,
    Map<String, dynamic> data,
  );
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
    // An admin who also runs a studio must never lose the admin role here.
    if (userSnap.exists && userSnap.data()?['role'] != 'admin') {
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
    } else if (!vendorSnap.exists && role == 'vendor') {
      // Promoted directly by an admin: open a storefront for them as well.
      final user = (await _usersRef.doc(uid).get()).data() ?? const {};
      final profile = UserProfile.fromMap(user, uid: uid);
      batch.set(_vendorsRef.doc(uid), {
        ...VendorApplication(
          uid: uid,
          ownerUid: uid,
          studioName: profile.displayNameOrEmail,
          bio: 'Handmade crochet creations by ${profile.displayNameOrEmail}',
          location: profile.city,
        ).toCreateMap(),
        'status': 'Active',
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

  @override
  Stream<List<AdminDocRecord>> watchCollection(String collection) {
    return _db.collection(collection).snapshots().map(
          (snap) => snap.docs
              .map((d) => AdminDocRecord(id: d.id, data: d.data()))
              .toList(),
        );
  }

  @override
  Future<Map<String, dynamic>?> getDoc(String collection, String id) async {
    return (await _db.collection(collection).doc(id).get()).data();
  }

  @override
  Future<void> updateDoc(
    String collection,
    String id,
    Map<String, dynamic> data,
  ) {
    return _db.collection(collection).doc(id).update(data);
  }

  @override
  Future<void> deleteDoc(String collection, String id) {
    return _db.collection(collection).doc(id).delete();
  }

  @override
  Future<void> updateProductsWhere(
    String field,
    String value,
    Map<String, dynamic> data,
  ) {
    return updateProductsWhereEqual(
      _db,
      field: field,
      value: value,
      data: data,
    );
  }
}

/// Manages Admin operations: vendor approvals, user management, catalog
/// moderation, orders, categories, reviews, custom requests, support tickets,
/// and announcements.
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
      await _setVendorListingsSuspended(vendor.uid, false);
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
      await _setVendorListingsSuspended(vendor.uid, true);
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
      await _setVendorListingsSuspended(uid, newRole != AppRole.vendor);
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
        'hiddenByAdmin': !isActive,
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

    final resolvedImage = ImageSource.isValid(imagePath)
        ? imagePath.trim()
        : LocalImageGallery.categoryImageFor(trimmedName);

    try {
      if (existingId != null && existingId.isNotEmpty) {
        final previous = await _store.getDoc('categories', existingId);
        await _store.updateCategory(existingId, {
          'name': trimmedName,
          'imagePath': resolvedImage,
          'order': order,
          'updatedAt': _nowTs(),
        });
        // Listings store the category name, so a rename has to follow them.
        final previousName = (previous?['name'] as String?)?.trim() ?? '';
        if (previousName.isNotEmpty && previousName != trimmedName) {
          await _store.updateProductsWhere('category', previousName, {
            'category': trimmedName,
          });
        }
      } else {
        final slug = trimmedName
            .toLowerCase()
            .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
            .replaceAll(RegExp(r'^_+|_+$'), '');
        final id = 'cat_${slug.isEmpty ? DateTime.now().millisecondsSinceEpoch : slug}';
        if (await _store.getDoc('categories', id) != null) {
          throw AdminException(
            'A category named "$trimmedName" already exists.',
            code: 'already-exists',
          );
        }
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

  Future<void> _setVendorListingsSuspended(String vendorId, bool suspended) {
    return _store.updateProductsWhere('vendorId', vendorId, {
      'vendorSuspended': suspended,
    });
  }

  /// Runs [action] and turns Firestore failures into readable messages.
  Future<void> _guard(String fallback, Future<void> Function() action) async {
    _ensureConfigured();
    try {
      await action();
    } on FirebaseException catch (e) {
      throw AdminException(_mapError(e, fallback), code: e.code);
    }
  }

  /// Best effort: the main action already succeeded when this runs.
  Future<void> _notify(
    String uid, {
    required String title,
    required String subtitle,
    required String type,
  }) async {
    if (uid.trim().isEmpty) return;
    try {
      await _store.createNotification(
        uid,
        AppNotificationRecord(
          id: '',
          title: title,
          subtitle: subtitle,
          type: type,
        ).toCreateMap(useServerTimestamp: _useServerTimestamps),
      );
    } catch (_) {}
  }

  static int _newestFirst(DateTime? a, DateTime? b) {
    if (a == null && b == null) return 0;
    if (a == null) return -1;
    if (b == null) return 1;
    return b.compareTo(a);
  }

  // ---------------- Vendors & users ----------------

  /// Edits a studio profile. Listings and reviews are matched to a studio by
  /// name on customer screens, so a new name is copied to its listings.
  Future<void> updateVendorProfile({
    required VendorApplication vendor,
    required String studioName,
    required String bio,
    required String location,
  }) {
    final name = studioName.trim();
    if (name.length < 2) {
      throw const AdminException(
        'Studio name must be at least 2 characters.',
        code: 'invalid-argument',
      );
    }
    return _guard('Unable to update the studio.', () async {
      await _store.updateDoc('vendors', vendor.uid, {
        'name': name,
        'avatarLetter': name[0].toUpperCase(),
        'bio': bio.trim(),
        'location': location.trim(),
        'updatedAt': _nowTs(),
      });
      if (name != vendor.studioName) {
        await _store.updateProductsWhere('vendorId', vendor.uid, {
          'maker': name,
        });
      }
    });
  }

  /// Removes the storefront, returns the owner to a customer account, and
  /// takes the studio's listings off sale.
  Future<void> deleteVendor(VendorApplication vendor) {
    return _guard('Unable to delete the studio.', () async {
      await _store.setVendorAndUserRole(
        vendorId: vendor.uid,
        vendorStatus: 'Suspended',
        userRole: 'customer',
        updatedAt: _nowTs(),
      );
      await _setVendorListingsSuspended(vendor.uid, true);
      await _store.deleteDoc('vendors', vendor.uid);
      await _notify(
        vendor.uid,
        title: 'Studio removed',
        subtitle: 'Your studio "${vendor.studioName}" was removed by an admin.',
        type: 'vendor',
      );
    });
  }

  Future<void> updateUserDetails({
    required String uid,
    required String name,
    required String phone,
    required String city,
    required String bio,
  }) {
    if (name.trim().length < 2) {
      throw const AdminException(
        'Name must be at least 2 characters.',
        code: 'invalid-argument',
      );
    }
    return _guard('Unable to update this user.', () {
      return _store.updateDoc('users', uid, {
        'name': name.trim(),
        'phone': phone.trim(),
        'city': city.trim(),
        'bio': bio.trim(),
        'updatedAt': _nowTs(),
      });
    });
  }

  /// Deleting a sign-in needs the Firebase Console, so blocking is how the
  /// app itself locks somebody out.
  Future<void> setUserBlocked(UserProfile user, bool blocked) {
    if (user.role == AppRole.admin) {
      throw const AdminException(
        'Admin accounts cannot be blocked from the app.',
        code: 'permission-denied',
      );
    }
    return _guard('Unable to update this user.', () async {
      await _store.updateDoc('users', user.uid, {
        'isBlocked': blocked,
        'updatedAt': _nowTs(),
      });
      if (user.role == AppRole.vendor) {
        await _setVendorListingsSuspended(user.uid, blocked);
      }
    });
  }

  // ---------------- Orders ----------------

  Future<void> deleteOrder(String orderId) {
    return _guard(
      'Unable to delete this order.',
      () => _store.deleteDoc('orders', orderId),
    );
  }

  // ---------------- Reviews ----------------

  Stream<List<ProductReview>> watchReviews() {
    if (!isAvailable) return Stream.value(const []);
    return _store.watchCollection('reviews').map((records) {
      return records
          .map((r) => ProductReview.fromMap(r.data, id: r.id))
          .toList()
        ..sort((a, b) => _newestFirst(a.createdAt, b.createdAt));
    });
  }

  Future<void> deleteReview(ProductReview review) {
    return _guard('Unable to delete this review.', () async {
      final data = await _store.getDoc('reviews', review.id);
      await _store.deleteDoc('reviews', review.id);

      // Only reviews that were added to the product's score are taken out.
      if (data?['counted'] != true || review.productId.isEmpty) return;
      final product = await _store.getDoc('products', review.productId);
      if (product == null) return;
      final count = (product['reviewsCount'] as num?)?.toInt() ?? 0;
      final rating = (product['rating'] as num?)?.toDouble() ?? 5.0;
      final remaining = count - 1;
      await _store.updateDoc('products', review.productId, {
        'reviewsCount': remaining < 0 ? 0 : remaining,
        'rating': remaining < 1
            ? 5.0
            : ((rating * count - review.rating) / remaining).clamp(1.0, 5.0),
      });
    });
  }

  // ---------------- Custom requests ----------------

  Stream<List<CustomOrderRecord>> watchCustomRequests() {
    if (!isAvailable) return Stream.value(const []);
    return _store.watchCollection('custom_requests').map((records) {
      return records
          .map((r) => CustomOrderRecord.fromMap(r.data, id: r.id))
          .toList()
        ..sort((a, b) => _newestFirst(a.createdAt, b.createdAt));
    });
  }

  Future<void> assignCustomRequest(
    CustomOrderRecord request,
    VendorApplication vendor,
  ) {
    return _guard('Unable to assign this request.', () async {
      await _store.updateDoc('custom_requests', request.id, {
        'vendorId': vendor.uid,
        'makerName': vendor.studioName,
        'updatedAt': _nowTs(),
      });
      await _notify(
        vendor.uid,
        title: 'New custom request',
        subtitle: '"${request.title}" from ${request.customerName}.',
        type: 'custom',
      );
    });
  }

  Future<void> setCustomRequestStatus(
    CustomOrderRecord request,
    CustomRequestStatus status,
  ) {
    return _guard('Unable to update this request.', () async {
      await _store.updateDoc('custom_requests', request.id, {
        'status': CustomOrderRecord.statusToString(status),
        'updatedAt': _nowTs(),
      });
      await _notify(
        request.customerId,
        title: 'Custom request updated',
        subtitle: 'The status of "${request.title}" was changed by support.',
        type: 'custom',
      );
    });
  }

  Future<void> deleteCustomRequest(String requestId) {
    return _guard(
      'Unable to delete this request.',
      () => _store.deleteDoc('custom_requests', requestId),
    );
  }

  // ---------------- Support tickets ----------------

  Stream<List<SupportTicket>> watchSupportTickets() {
    if (!isAvailable) return Stream.value(const []);
    return _store.watchCollection('support_tickets').map((records) {
      return records
          .map((r) => SupportTicket.fromMap(r.data, id: r.id))
          .toList()
        ..sort((a, b) {
          if (a.isOpen != b.isOpen) return a.isOpen ? -1 : 1;
          return _newestFirst(a.createdAt, b.createdAt);
        });
    });
  }

  Future<void> replyToTicket(SupportTicket ticket, String reply) {
    final text = reply.trim();
    if (text.isEmpty) {
      throw const AdminException(
        'Please write a reply first.',
        code: 'invalid-argument',
      );
    }
    return _guard('Unable to send this reply.', () async {
      await _store.updateDoc('support_tickets', ticket.id, {
        'adminReply': text,
        'status': 'resolved',
        'updatedAt': _nowTs(),
      });
      await _notify(
        ticket.uid,
        title: 'Support replied',
        subtitle: text,
        type: 'support',
      );
    });
  }

  Future<void> setTicketOpen(SupportTicket ticket, bool open) {
    return _guard('Unable to update this ticket.', () {
      return _store.updateDoc('support_tickets', ticket.id, {
        'status': open ? 'open' : 'resolved',
        'updatedAt': _nowTs(),
      });
    });
  }

  Future<void> deleteTicket(String ticketId) {
    return _guard(
      'Unable to delete this ticket.',
      () => _store.deleteDoc('support_tickets', ticketId),
    );
  }

  // ---------------- Announcements ----------------

  /// Sends a notification to everyone, or only to users with [audience] role.
  /// Returns how many people received it.
  Future<int> sendAnnouncement({
    required String title,
    required String message,
    AppRole? audience,
  }) async {
    if (title.trim().length < 3 || message.trim().length < 3) {
      throw const AdminException(
        'Please enter a title and a message (at least 3 characters each).',
        code: 'invalid-argument',
      );
    }
    var sent = 0;
    await _guard('Unable to send this announcement.', () async {
      final users = await _store.watchUsers().first;
      final data = AppNotificationRecord(
        id: '',
        title: title.trim(),
        subtitle: message.trim(),
        type: 'promo',
      ).toCreateMap(useServerTimestamp: _useServerTimestamps);
      for (final record in users) {
        final user = UserProfile.fromMap(record.data, uid: record.id);
        if (audience != null && user.role != audience) continue;
        await _store.createNotification(record.id, data);
        sent++;
      }
    });
    return sent;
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
