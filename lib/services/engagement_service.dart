import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/app_models.dart';
import '../models/marketplace_models.dart';
import '../models/user_profile.dart';

class EngagementException implements Exception {
  final String message;
  final String? code;

  const EngagementException(this.message, {this.code});

  @override
  String toString() => message;
}

class EngagementRecord {
  final String id;
  final Map<String, dynamic> data;

  const EngagementRecord({required this.id, required this.data});
}

abstract class EngagementStore {
  bool get isAvailable;

  // Custom order requests
  Stream<List<EngagementRecord>> watchCustomerCustomRequests(String customerId);
  Stream<List<EngagementRecord>> watchAllCustomRequests();
  Future<String> createCustomRequest(Map<String, dynamic> data);
  Future<void> updateCustomRequest(String requestId, Map<String, dynamic> data);

  // Reviews
  Stream<List<EngagementRecord>> watchReviews();

  /// Saves a review and, when it names a product, refreshes the product's
  /// average rating and review count.
  Future<String> createReview(Map<String, dynamic> data);

  // Notifications
  Stream<List<EngagementRecord>> watchNotifications(String uid);
  Future<void> createNotification(String uid, Map<String, dynamic> data);
  Future<void> markAllNotificationsRead(String uid, dynamic updatedAt);
  Future<void> markNotificationRead(String uid, String notifId);

  // Support tickets
  Future<void> createSupportTicket(Map<String, dynamic> data);
  Stream<List<EngagementRecord>> watchSupportTickets(String uid);

  // Vendors lookup
  Future<Map<String, dynamic>?> getVendorById(String vendorId);
  Stream<List<EngagementRecord>> watchActiveVendors();
}

class FirestoreEngagementStore implements EngagementStore {
  FirestoreEngagementStore({FirebaseFirestore? firestore})
      : _injectedFirestore = firestore;

  final FirebaseFirestore? _injectedFirestore;

  @override
  bool get isAvailable =>
      _injectedFirestore != null || Firebase.apps.isNotEmpty;

  FirebaseFirestore get _db =>
      _injectedFirestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _customRef =>
      _db.collection('custom_requests');

  CollectionReference<Map<String, dynamic>> get _reviewsRef =>
      _db.collection('reviews');

  CollectionReference<Map<String, dynamic>> _notifRef(String uid) =>
      _db.collection('users').doc(uid).collection('notifications');

  CollectionReference<Map<String, dynamic>> get _supportRef =>
      _db.collection('support_tickets');

  CollectionReference<Map<String, dynamic>> get _vendorsRef =>
      _db.collection('vendors');

  @override
  Stream<List<EngagementRecord>> watchCustomerCustomRequests(
    String customerId,
  ) {
    return _customRef
        .where('customerId', isEqualTo: customerId)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((d) => EngagementRecord(id: d.id, data: d.data()))
              .toList(),
        );
  }

  @override
  Stream<List<EngagementRecord>> watchAllCustomRequests() {
    return _customRef.snapshots().map(
          (snap) => snap.docs
              .map((d) => EngagementRecord(id: d.id, data: d.data()))
              .toList(),
        );
  }

  @override
  Future<String> createCustomRequest(Map<String, dynamic> data) async {
    final doc = await _customRef.add(data);
    return doc.id;
  }

  @override
  Future<void> updateCustomRequest(
    String requestId,
    Map<String, dynamic> data,
  ) {
    return _customRef.doc(requestId).update(data);
  }

  @override
  Stream<List<EngagementRecord>> watchReviews() {
    return _reviewsRef.snapshots().map(
          (snap) => snap.docs
              .map((d) => EngagementRecord(id: d.id, data: d.data()))
              .toList(),
        );
  }

  @override
  Future<String> createReview(Map<String, dynamic> data) async {
    final productId = data['productId'] as String? ?? '';
    final customerId = data['customerId'] as String? ?? '';
    if (productId.isNotEmpty && customerId.isNotEmpty) {
      try {
        final id = await _createCountedReview(productId, customerId, data);
        if (id != null) return id;
      } on FirebaseException catch (e) {
        // Older security rules reject the rating update; keep the review.
        if (e.code != 'permission-denied') rethrow;
      }
    }
    final doc = await _reviewsRef.add(data);
    return doc.id;
  }

  /// One review per customer and product, so a second one replaces the first
  /// instead of counting twice. Null when the product no longer exists.
  Future<String?> _createCountedReview(
    String productId,
    String customerId,
    Map<String, dynamic> data,
  ) async {
    final productRef = _db.collection('products').doc(productId);
    final reviewRef = _reviewsRef.doc('${customerId}_$productId');
    final product = (await productRef.get()).data();
    if (product == null) return null;
    final previous = (await reviewRef.get()).data();

    final count = (product['reviewsCount'] as num?)?.toInt() ?? 0;
    final rating = (product['rating'] as num?)?.toDouble() ?? 5.0;
    final added = (data['rating'] as num).toDouble();
    final removed = (previous?['rating'] as num?)?.toDouble() ?? 0;
    final newCount = previous == null ? count + 1 : (count < 1 ? 1 : count);
    final newRating = count < 1
        ? added
        : (rating * count - removed + added) / newCount;

    final batch = _db.batch()
      ..set(reviewRef, {...data, 'counted': true})
      ..update(productRef, {
        'rating': newRating.clamp(1.0, 5.0),
        'reviewsCount': newCount,
      });
    await batch.commit();
    return reviewRef.id;
  }

  @override
  Stream<List<EngagementRecord>> watchNotifications(String uid) {
    return _notifRef(uid).snapshots().map(
          (snap) => snap.docs
              .map((d) => EngagementRecord(id: d.id, data: d.data()))
              .toList(),
        );
  }

  @override
  Future<void> createNotification(String uid, Map<String, dynamic> data) {
    return _notifRef(uid).add(data);
  }

  @override
  Future<void> markAllNotificationsRead(String uid, dynamic updatedAt) async {
    final snap =
        await _notifRef(uid).where('isRead', isEqualTo: false).get();
    if (snap.docs.isEmpty) return;
    final batch = _db.batch();
    for (final doc in snap.docs) {
      batch.update(doc.reference, {'isRead': true});
    }
    await batch.commit();
  }

  @override
  Future<void> markNotificationRead(String uid, String notifId) {
    return _notifRef(uid).doc(notifId).update({'isRead': true});
  }

  @override
  Future<void> createSupportTicket(Map<String, dynamic> data) {
    return _supportRef.add(data);
  }

  @override
  Stream<List<EngagementRecord>> watchSupportTickets(String uid) {
    return _supportRef.where('uid', isEqualTo: uid).snapshots().map(
          (snap) => snap.docs
              .map((d) => EngagementRecord(id: d.id, data: d.data()))
              .toList(),
        );
  }

  @override
  Future<Map<String, dynamic>?> getVendorById(String vendorId) async {
    final snap = await _vendorsRef.doc(vendorId).get();
    return snap.data();
  }

  @override
  Stream<List<EngagementRecord>> watchActiveVendors() {
    return _vendorsRef
        .where('status', isEqualTo: 'Active')
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((d) => EngagementRecord(id: d.id, data: d.data()))
              .toList(),
        );
  }
}

/// Manages Custom Crochet Orders, Reviews, Notifications, Support Tickets,
/// and Public Vendor Studio Profiles.
class EngagementService {
  EngagementService({
    EngagementStore? store,
    bool? useServerTimestamps,
  })  : _store = store ?? FirestoreEngagementStore(),
        _useServerTimestamps = useServerTimestamps ?? (store == null);

  static final EngagementService instance = EngagementService();

  final EngagementStore _store;
  final bool _useServerTimestamps;

  bool get isAvailable => _store.isAvailable;

  dynamic _nowTs() => _useServerTimestamps
      ? FieldValue.serverTimestamp()
      : DateTime.now().toIso8601String();

  // ---------------- Custom Order Requests ----------------

  List<CustomOrderRecord> _sortCustomRequests(List<EngagementRecord> records) {
    final list = records
        .map((r) => CustomOrderRecord.fromMap(r.data, id: r.id))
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
  }

  Stream<List<CustomOrderRecord>> watchCustomerCustomRequests(
    String customerId,
  ) {
    if (!isAvailable || customerId.trim().isEmpty) {
      return Stream<List<CustomOrderRecord>>.value(const []);
    }
    return _store
        .watchCustomerCustomRequests(customerId)
        .map(_sortCustomRequests);
  }

  Stream<List<CustomOrderRecord>> watchVendorCustomRequests({
    required String vendorId,
    String? studioName,
  }) {
    if (!isAvailable || vendorId.trim().isEmpty) {
      return Stream<List<CustomOrderRecord>>.value(const []);
    }
    final normalizedStudio = studioName?.trim().toLowerCase() ?? '';
    return _store.watchAllCustomRequests().map((records) {
      final all = _sortCustomRequests(records);
      return all.where((req) {
        if (req.vendorId == vendorId) return true;
        if (req.vendorId.isEmpty) return true;
        if (normalizedStudio.isNotEmpty &&
            req.makerName.trim().toLowerCase() == normalizedStudio) {
          return true;
        }
        return false;
      }).toList();
    });
  }

  Future<String> submitCustomOrderRequest({
    required String customerId,
    required String customerName,
    String vendorId = '',
    String makerName = 'Any Available Maker',
    required String title,
    required String description,
    required String category,
    required String colorHex,
    required String colorName,
    required String size,
    required String estimatedBudget,
    required String requestedDeadline,
    String referenceImagePath = '',
  }) async {
    if (!isAvailable) {
      throw const EngagementException(
        'Database is not configured yet.',
        code: 'not-configured',
      );
    }
    if (customerId.trim().isEmpty) {
      throw const EngagementException(
        'Please sign in to submit a custom order request.',
        code: 'unauthenticated',
      );
    }
    if (description.trim().length < 8) {
      throw const EngagementException(
        'Please describe your custom piece (at least 8 characters).',
        code: 'invalid-argument',
      );
    }
    if (estimatedBudget.trim().isEmpty) {
      throw const EngagementException(
        'Please enter your estimated budget.',
        code: 'invalid-argument',
      );
    }

    final resolvedTitle = title.trim().isNotEmpty
        ? title.trim()
        : '$category ($colorName, Size $size)';

    final record = CustomOrderRecord(
      id: '',
      customerId: customerId,
      customerName: customerName.trim().isNotEmpty
          ? customerName.trim()
          : 'Crafter',
      vendorId: vendorId.trim(),
      makerName: makerName.trim().isNotEmpty
          ? makerName.trim()
          : 'Any Available Maker',
      title: resolvedTitle,
      description: description.trim(),
      category: category.trim(),
      colorHex: colorHex,
      colorName: colorName,
      size: size,
      estimatedBudget: estimatedBudget.trim(),
      requestedDeadline: requestedDeadline.trim(),
      referenceImagePath: referenceImagePath.trim(),
    );

    try {
      final id = await _store.createCustomRequest(
        record.toCreateMap(useServerTimestamp: _useServerTimestamps),
      );

      try {
        await _store.createNotification(
          customerId,
          AppNotificationRecord(
            id: '',
            title: 'Custom request sent',
            subtitle: 'Makers have received your request for "$resolvedTitle".',
            type: 'custom',
          ).toCreateMap(useServerTimestamp: _useServerTimestamps),
        );
      } catch (_) {}

      if (record.vendorId.isNotEmpty) {
        await _notify(
          record.vendorId,
          'New custom request',
          '${record.customerName} asked for "$resolvedTitle".',
        );
      }

      return id;
    } on FirebaseException catch (e) {
      throw EngagementException(
        e.message ?? 'Unable to submit custom request.',
        code: e.code,
      );
    }
  }

  Future<void> sendCustomQuote({
    required CustomOrderRecord request,
    required String vendorId,
    required String makerName,
    required int quotedPrice,
  }) async {
    if (!isAvailable || request.id.trim().isEmpty) {
      throw const EngagementException('Invalid custom request.');
    }
    if (quotedPrice <= 0) {
      throw const EngagementException('Please enter a valid quote amount.');
    }

    try {
      await _store.updateCustomRequest(request.id, {
        'vendorId': vendorId,
        'makerName': makerName.trim(),
        'quotedPrice': quotedPrice,
        'status': 'quoteSent',
        'updatedAt': _nowTs(),
      });

      if (request.customerId.isNotEmpty) {
        try {
          await _store.createNotification(
            request.customerId,
            AppNotificationRecord(
              id: '',
              title: 'Custom quote ready!',
              subtitle:
                  '${makerName.trim()} quoted Rs $quotedPrice for "${request.title}".',
              type: 'custom',
            ).toCreateMap(useServerTimestamp: _useServerTimestamps),
          );
        } catch (_) {}
      }
    } on FirebaseException catch (e) {
      throw EngagementException(
        e.message ?? 'Unable to send quote.',
        code: e.code,
      );
    }
  }

  Future<void> acceptCustomQuote(CustomOrderRecord request) async {
    if (!isAvailable || request.id.trim().isEmpty) {
      throw const EngagementException('Invalid custom request.');
    }

    try {
      await _store.updateCustomRequest(request.id, {
        'status': 'inProgress',
        'updatedAt': _nowTs(),
      });

      if (request.vendorId.isNotEmpty) {
        try {
          await _store.createNotification(
            request.vendorId,
            AppNotificationRecord(
              id: '',
              title: 'Custom quote accepted!',
              subtitle:
                  '${request.customerName} accepted your quote for "${request.title}".',
              type: 'custom',
            ).toCreateMap(useServerTimestamp: _useServerTimestamps),
          );
        } catch (_) {}
      }
    } on FirebaseException catch (e) {
      throw EngagementException(
        e.message ?? 'Unable to accept quote.',
        code: e.code,
      );
    }
  }

  Future<void> updateCustomRequestStatus({
    required String requestId,
    required CustomRequestStatus status,
    CustomOrderRecord? request,
    bool byCustomer = false,
  }) async {
    if (!isAvailable || requestId.trim().isEmpty) {
      throw const EngagementException('Invalid custom request.');
    }

    try {
      await _store.updateCustomRequest(requestId, {
        'status': CustomOrderRecord.statusToString(status),
        'updatedAt': _nowTs(),
      });
      if (request == null) return;
      final verb = switch (status) {
        CustomRequestStatus.declined => 'declined',
        CustomRequestStatus.completed => 'completed',
        _ => 'updated',
      };
      if (byCustomer) {
        await _notify(
          request.vendorId,
          'Custom request $verb',
          '${request.customerName} $verb "${request.title}".',
        );
      } else {
        await _notify(
          request.customerId,
          'Custom request $verb',
          '"${request.title}" was $verb by ${request.makerName}.',
        );
      }
    } on FirebaseException catch (e) {
      throw EngagementException(
        e.message ?? 'Unable to update custom request status.',
        code: e.code,
      );
    }
  }

  /// Best effort: the main action already succeeded when this runs.
  Future<void> _notify(String uid, String title, String subtitle) async {
    if (uid.trim().isEmpty) return;
    try {
      await _store.createNotification(
        uid,
        AppNotificationRecord(
          id: '',
          title: title,
          subtitle: subtitle,
          type: 'custom',
        ).toCreateMap(useServerTimestamp: _useServerTimestamps),
      );
    } catch (_) {}
  }

  // ---------------- Reviews & Ratings ----------------

  Stream<List<ProductReview>> watchReviews({
    String? productId,
    String? makerName,
    String? vendorId,
  }) {
    if (!isAvailable) {
      return Stream<List<ProductReview>>.value(const []);
    }
    return _store.watchReviews().map((records) {
      final list = records
          .map((r) => ProductReview.fromMap(r.data, id: r.id))
          .where((rev) {
        if (productId != null && productId.isNotEmpty) {
          return rev.productId == productId;
        }
        final hasVendor = vendorId != null && vendorId.isNotEmpty;
        final hasMaker = makerName != null && makerName.isNotEmpty;
        if (hasVendor && hasMaker) {
          return rev.vendorId == vendorId ||
              rev.makerName.toLowerCase() == makerName.toLowerCase();
        }
        if (hasVendor) {
          return rev.vendorId == vendorId;
        }
        if (hasMaker) {
          return rev.makerName.toLowerCase() == makerName.toLowerCase();
        }
        return true;
      }).toList();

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

  Future<String> submitReview({
    String productId = '',
    required String productTitle,
    String vendorId = '',
    required String makerName,
    required String customerId,
    required String userName,
    required double rating,
    required String comment,
    required List<String> tags,
    String referenceImagePath = '',
    required bool isPublic,
  }) async {
    if (!isAvailable) {
      throw const EngagementException(
        'Database is not configured yet.',
        code: 'not-configured',
      );
    }
    if (customerId.trim().isEmpty) {
      throw const EngagementException(
        'Please sign in to submit a review.',
        code: 'unauthenticated',
      );
    }
    if (comment.trim().isEmpty) {
      throw const EngagementException(
        'Please write a short comment about your piece.',
        code: 'invalid-argument',
      );
    }

    final review = ProductReview(
      id: '',
      productId: productId.trim(),
      productTitle: productTitle.trim(),
      vendorId: vendorId.trim(),
      makerName: makerName.trim(),
      customerId: customerId.trim(),
      userName: userName.trim().isNotEmpty ? userName.trim() : 'Crafter',
      rating: rating.clamp(1.0, 5.0),
      comment: comment.trim(),
      tags: tags,
      referenceImagePath: referenceImagePath.trim(),
      isPublic: isPublic,
    );

    try {
      return await _store.createReview(
        review.toCreateMap(useServerTimestamp: _useServerTimestamps),
      );
    } on FirebaseException catch (e) {
      throw EngagementException(
        e.message ?? 'Unable to publish review right now.',
        code: e.code,
      );
    }
  }

  // ---------------- Notifications ----------------

  Stream<List<AppNotificationRecord>> watchNotifications(String uid) {
    if (!isAvailable || uid.trim().isEmpty) {
      return Stream<List<AppNotificationRecord>>.value(const []);
    }
    return _store.watchNotifications(uid).map((records) {
      final list = records
          .map((r) => AppNotificationRecord.fromMap(r.data, id: r.id))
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

  Future<void> markAllNotificationsRead(String uid) async {
    if (!isAvailable || uid.trim().isEmpty) return;
    await _store.markAllNotificationsRead(uid, _nowTs());
  }

  Future<void> markNotificationRead(String uid, String notifId) async {
    if (!isAvailable || uid.trim().isEmpty || notifId.trim().isEmpty) return;
    await _store.markNotificationRead(uid, notifId);
  }

  // ---------------- Support Tickets ----------------

  Stream<List<SupportTicket>> watchSupportTickets(String uid) {
    if (!isAvailable || uid.trim().isEmpty) return Stream.value(const []);
    return _store.watchSupportTickets(uid).map((records) {
      return records
          .map((r) => SupportTicket.fromMap(r.data, id: r.id))
          .toList()
        ..sort((a, b) {
          final now = DateTime.now();
          return (b.createdAt ?? now).compareTo(a.createdAt ?? now);
        });
    });
  }

  Future<void> submitSupportTicket({
    required String uid,
    required String email,
    required String message,
  }) async {
    if (!isAvailable) {
      throw const EngagementException(
        'Database is not configured yet.',
        code: 'not-configured',
      );
    }
    if (uid.trim().isEmpty) {
      throw const EngagementException(
        'Please sign in to send a support message.',
        code: 'unauthenticated',
      );
    }
    if (message.trim().length < 5) {
      throw const EngagementException(
        'Please describe your question (at least 5 characters).',
        code: 'invalid-argument',
      );
    }

    try {
      await _store.createSupportTicket({
        'uid': uid.trim(),
        'email': email.trim(),
        'message': message.trim(),
        'status': 'open',
        'createdAt': _nowTs(),
      });
    } on FirebaseException catch (e) {
      throw EngagementException(
        e.message ?? 'Unable to send support ticket.',
        code: e.code,
      );
    }
  }

  // ---------------- Vendor Studio Profile Lookup ----------------

  Stream<List<VendorApplication>> watchActiveVendors() {
    if (!isAvailable) {
      return Stream<List<VendorApplication>>.value(const []);
    }
    return _store.watchActiveVendors().map(
          (records) => records
              .map((r) => VendorApplication.fromMap(r.data, uid: r.id))
              .toList(),
        );
  }
}
