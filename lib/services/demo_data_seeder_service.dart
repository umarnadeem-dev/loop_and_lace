import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/app_models.dart';
import '../models/catalog_models.dart';
import '../models/marketplace_models.dart';
import '../models/user_profile.dart';
import '../utils/local_image_gallery.dart';
import '../utils/screen_catalog.dart';

class DemoSeederException implements Exception {
  final String message;
  final String? code;

  const DemoSeederException(this.message, {this.code});

  @override
  String toString() => message;
}

class DemoDocEntry {
  final String id;
  final Map<String, dynamic> data;

  const DemoDocEntry({required this.id, required this.data});
}

class DemoSeedResult {
  final int ordersCreated;
  final int ordersUpdated;
  final int customOrdersCreated;
  final int customOrdersUpdated;
  final int reviewsCreated;
  final int reviewsUpdated;
  final int notificationsCreated;
  final int skippedExisting;
  final int approvedVendorsUsed;
  final int listingsUsed;

  const DemoSeedResult({
    required this.ordersCreated,
    this.ordersUpdated = 0,
    required this.customOrdersCreated,
    this.customOrdersUpdated = 0,
    required this.reviewsCreated,
    this.reviewsUpdated = 0,
    required this.notificationsCreated,
    required this.skippedExisting,
    required this.approvedVendorsUsed,
    required this.listingsUsed,
  });

  int get totalCreated =>
      ordersCreated +
      customOrdersCreated +
      reviewsCreated +
      notificationsCreated;

  int get totalUpdated =>
      ordersUpdated + customOrdersUpdated + reviewsUpdated;
}

class DemoClearResult {
  final int ordersDeleted;
  final int customOrdersDeleted;
  final int reviewsDeleted;
  final int notificationsDeleted;

  const DemoClearResult({
    required this.ordersDeleted,
    required this.customOrdersDeleted,
    required this.reviewsDeleted,
    required this.notificationsDeleted,
  });

  int get totalDeleted =>
      ordersDeleted +
      customOrdersDeleted +
      reviewsDeleted +
      notificationsDeleted;
}

abstract class DemoDataStore {
  bool get isAvailable;

  Future<List<DemoDocEntry>> fetchActiveVendors();
  Future<List<DemoDocEntry>> fetchProducts();
  Future<List<DemoDocEntry>> fetchUsers();

  Future<Map<String, dynamic>?> getDocument(String collection, String docId);
  Future<void> setDocument(
    String collection,
    String docId,
    Map<String, dynamic> data,
  );
  Future<void> updateDocument(
    String collection,
    String docId,
    Map<String, dynamic> data,
  );
  Future<void> deleteDocument(String collection, String docId);
  Future<void> setUserNotification(
    String uid,
    String notifId,
    Map<String, dynamic> data,
  );
  Future<bool> userNotificationExists(String uid, String notifId);

  Future<int> deleteDemoDocuments({
    required String collection,
    required String demoBatchId,
  });
  Future<int> deleteDemoNotifications({
    required String uid,
    required String demoBatchId,
  });
}

class FirestoreDemoDataStore implements DemoDataStore {
  FirestoreDemoDataStore({FirebaseFirestore? firestore})
      : _injectedFirestore = firestore;

  final FirebaseFirestore? _injectedFirestore;

  @override
  bool get isAvailable =>
      _injectedFirestore != null || Firebase.apps.isNotEmpty;

  FirebaseFirestore get _db =>
      _injectedFirestore ?? FirebaseFirestore.instance;

  @override
  Future<List<DemoDocEntry>> fetchActiveVendors() async {
    final snap = await _db
        .collection('vendors')
        .where('status', isEqualTo: 'Active')
        .get();
    return snap.docs
        .map((d) => DemoDocEntry(id: d.id, data: d.data()))
        .toList();
  }

  @override
  Future<List<DemoDocEntry>> fetchProducts() async {
    final snap = await _db.collection('products').get();
    return snap.docs
        .map((d) => DemoDocEntry(id: d.id, data: d.data()))
        .toList();
  }

  @override
  Future<List<DemoDocEntry>> fetchUsers() async {
    final snap = await _db.collection('users').get();
    return snap.docs
        .map((d) => DemoDocEntry(id: d.id, data: d.data()))
        .toList();
  }

  @override
  Future<Map<String, dynamic>?> getDocument(
    String collection,
    String docId,
  ) async {
    final snap = await _db.collection(collection).doc(docId).get();
    return snap.exists ? snap.data() : null;
  }

  @override
  Future<void> setDocument(
    String collection,
    String docId,
    Map<String, dynamic> data,
  ) async {
    await _db.collection(collection).doc(docId).set(data);
  }

  @override
  Future<void> updateDocument(
    String collection,
    String docId,
    Map<String, dynamic> data,
  ) async {
    await _db.collection(collection).doc(docId).update(data);
  }

  @override
  Future<void> deleteDocument(String collection, String docId) async {
    await _db.collection(collection).doc(docId).delete();
  }

  @override
  Future<bool> userNotificationExists(String uid, String notifId) async {
    final snap = await _db
        .collection('users')
        .doc(uid)
        .collection('notifications')
        .doc(notifId)
        .get();
    return snap.exists;
  }

  @override
  Future<void> setUserNotification(
    String uid,
    String notifId,
    Map<String, dynamic> data,
  ) async {
    await _db
        .collection('users')
        .doc(uid)
        .collection('notifications')
        .doc(notifId)
        .set(data);
  }

  @override
  Future<int> deleteDemoDocuments({
    required String collection,
    required String demoBatchId,
  }) async {
    final snap = await _db
        .collection(collection)
        .where('isDemo', isEqualTo: true)
        .where('demoBatchId', isEqualTo: demoBatchId)
        .get();
    if (snap.docs.isEmpty) return 0;

    final batch = _db.batch();
    for (final doc in snap.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
    return snap.docs.length;
  }

  @override
  Future<int> deleteDemoNotifications({
    required String uid,
    required String demoBatchId,
  }) async {
    final snap = await _db
        .collection('users')
        .doc(uid)
        .collection('notifications')
        .where('isDemo', isEqualTo: true)
        .where('demoBatchId', isEqualTo: demoBatchId)
        .get();
    if (snap.docs.isEmpty) return 0;

    final batch = _db.batch();
    for (final doc in snap.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
    return snap.docs.length;
  }
}

/// Admin-only idempotent demo data seeder for semester project demonstrations.
///
/// Every generated record is tagged with `isDemo: true` and `demoBatchId`
/// so cleanup deletes ONLY demo records and never modifies real data.
class DemoDataSeederService {
  static const String demoBatchId = 'demo_batch_v1';
  static const String completionCollection = 'app_metadata';
  static const String completionDocId = 'demo_seed_v1';

  DemoDataSeederService({
    DemoDataStore? store,
    this.useFirestoreTimestamps = true,
  }) : _store = store ?? FirestoreDemoDataStore();

  static final DemoDataSeederService instance = DemoDataSeederService();

  final DemoDataStore _store;
  final bool useFirestoreTimestamps;

  bool get isAvailable => _store.isAvailable;

  dynamic _encodeDate(DateTime dt) =>
      useFirestoreTimestamps ? Timestamp.fromDate(dt) : dt.toIso8601String();

  static const List<Map<String, String>> _sampleBuyers = [
    {
      'name': 'Ayesha Siddiqui',
      'email': 'ayesha.siddiqui@demo.loopandlace',
      'phone': '0300-4128891',
      'address': 'House 14-B, Street 6, Gulberg III',
      'city': 'Lahore',
    },
    {
      'name': 'Hira Malik',
      'email': 'hira.malik@demo.loopandlace',
      'phone': '0321-5539014',
      'address': 'Flat 402, Clifton Block 5',
      'city': 'Karachi',
    },
    {
      'name': 'Zainab Tariq',
      'email': 'zainab.tariq@demo.loopandlace',
      'phone': '0333-7782341',
      'address': 'House 28, Street 19, F-10/2',
      'city': 'Islamabad',
    },
    {
      'name': 'Maham Raza',
      'email': 'maham.raza@demo.loopandlace',
      'phone': '0345-9081122',
      'address': 'House 9, Sector C, DHA Phase 5',
      'city': 'Lahore',
    },
    {
      'name': 'Sana Qureshi',
      'email': 'sana.qureshi@demo.loopandlace',
      'phone': '0302-6612390',
      'address': 'Street 12, Satellite Town',
      'city': 'Rawalpindi',
    },
    {
      'name': 'Fatima Noor',
      'email': 'fatima.noor@demo.loopandlace',
      'phone': '0315-8841205',
      'address': 'Plot 7, Peoples Colony No. 1',
      'city': 'Faisalabad',
    },
    {
      'name': 'Mahnoor Khalid',
      'email': 'mahnoor.khalid@demo.loopandlace',
      'phone': '0301-9456723',
      'address': 'House 55, Model Town',
      'city': 'Multan',
    },
    {
      'name': 'Amna Javed',
      'email': 'amna.javed@demo.loopandlace',
      'phone': '0322-3310478',
      'address': 'House 3, Street 4, E-11/3',
      'city': 'Islamabad',
    },
  ];

  static const List<Map<String, dynamic>> _orderBlueprints = [
    {'daysAgo': 0, 'status': OrderStatus.pending, 'qty': 1, 'pay': 'Cash on Delivery', 'speed': 'Express Courier'},
    {'daysAgo': 1, 'status': OrderStatus.making, 'qty': 2, 'pay': 'JazzCash / EasyPaisa', 'speed': 'Standard Courier Delivery'},
    {'daysAgo': 2, 'status': OrderStatus.shipped, 'qty': 1, 'pay': 'Credit / Debit Card', 'speed': 'Express Courier'},
    {'daysAgo': 3, 'status': OrderStatus.delivered, 'qty': 2, 'pay': 'Cash on Delivery', 'speed': 'Standard Courier Delivery'},
    {'daysAgo': 4, 'status': OrderStatus.making, 'qty': 1, 'pay': 'Credit / Debit Card', 'speed': 'Standard Courier Delivery'},
    {'daysAgo': 5, 'status': OrderStatus.delivered, 'qty': 1, 'pay': 'JazzCash / EasyPaisa', 'speed': 'Standard Courier Delivery'},
    {'daysAgo': 6, 'status': OrderStatus.pending, 'qty': 3, 'pay': 'Cash on Delivery', 'speed': 'Standard Courier Delivery'},
    {'daysAgo': 8, 'status': OrderStatus.shipped, 'qty': 1, 'pay': 'Cash on Delivery', 'speed': 'Express Courier'},
    {'daysAgo': 10, 'status': OrderStatus.delivered, 'qty': 2, 'pay': 'Credit / Debit Card', 'speed': 'Standard Courier Delivery'},
    {'daysAgo': 12, 'status': OrderStatus.cancelled, 'qty': 1, 'pay': 'Cash on Delivery', 'speed': 'Standard Courier Delivery'},
    {'daysAgo': 14, 'status': OrderStatus.making, 'qty': 1, 'pay': 'JazzCash / EasyPaisa', 'speed': 'Standard Courier Delivery'},
    {'daysAgo': 16, 'status': OrderStatus.delivered, 'qty': 2, 'pay': 'Cash on Delivery', 'speed': 'Express Courier'},
    {'daysAgo': 18, 'status': OrderStatus.shipped, 'qty': 1, 'pay': 'Credit / Debit Card', 'speed': 'Standard Courier Delivery'},
    {'daysAgo': 20, 'status': OrderStatus.pending, 'qty': 1, 'pay': 'Cash on Delivery', 'speed': 'Standard Courier Delivery'},
    {'daysAgo': 22, 'status': OrderStatus.delivered, 'qty': 1, 'pay': 'JazzCash / EasyPaisa', 'speed': 'Standard Courier Delivery'},
    {'daysAgo': 25, 'status': OrderStatus.making, 'qty': 2, 'pay': 'Cash on Delivery', 'speed': 'Standard Courier Delivery'},
    {'daysAgo': 27, 'status': OrderStatus.shipped, 'qty': 1, 'pay': 'Credit / Debit Card', 'speed': 'Express Courier'},
    {'daysAgo': 29, 'status': OrderStatus.cancelled, 'qty': 1, 'pay': 'Cash on Delivery', 'speed': 'Standard Courier Delivery'},
  ];

  static const List<Map<String, dynamic>> _reviewBlueprints = [
    {
      'daysAgo': 2,
      'rating': 5.0,
      'comment': 'Incredibly neat stitches and soft yarn. Arrived gift-wrapped ahead of time!',
      'tags': ['Soft Yarn', 'Fast Delivery'],
    },
    {
      'daysAgo': 5,
      'rating': 5.0,
      'comment': 'My daughter loved this piece so much. Colors match the photos perfectly.',
      'tags': ['True to Photos', 'Great Gift'],
    },
    {
      'daysAgo': 8,
      'rating': 4.5,
      'comment': 'Very sturdy and well finished. Will definitely order again for Eid gifts.',
      'tags': ['Well Made', 'Neat Finish'],
    },
    {
      'daysAgo': 11,
      'rating': 5.0,
      'comment': 'Easy-to-follow instructions and helpful stitch notes throughout.',
      'tags': ['Clear Pattern', 'Beginner Friendly'],
    },
    {
      'daysAgo': 15,
      'rating': 4.0,
      'comment': 'Lovely craftsmanship! Packaging was super cute and eco-friendly.',
      'tags': ['Cute Packaging', 'Handmade Feel'],
    },
    {
      'daysAgo': 19,
      'rating': 5.0,
      'comment': 'Exceeded expectations—soft cotton feel and zero loose ends.',
      'tags': ['High Quality', 'Soft Cotton'],
    },
    {
      'daysAgo': 23,
      'rating': 4.5,
      'comment': 'Communication from the maker was wonderful from start to delivery.',
      'tags': ['Friendly Maker', 'Recommended'],
    },
    {
      'daysAgo': 26,
      'rating': 5.0,
      'comment': 'Gorgeous heirloom piece. Worth every rupee!',
      'tags': ['Heirloom Quality', 'Fast Shipping'],
    },
  ];

  static const List<Map<String, dynamic>> _customOrderBlueprints = [
    {
      'daysAgo': 1,
      'title': 'Pastel Floral Baby Blanket',
      'description': 'Soft combed cotton blanket in blush pink, cream, and sage green with scalloped border.',
      'category': 'Blankets',
      'colorHex': '0xFFD4798D',
      'colorName': 'Blush Pink',
      'size': 'M',
      'estimatedBudget': 'Rs 6,500',
      'requestedDeadline': 'In 12 days',
      'status': CustomRequestStatus.reviewing,
      'quotedPrice': null,
    },
    {
      'daysAgo': 4,
      'title': 'Oversized Granny Square Cardigan',
      'description': 'Warm autumn palette granny square cardigan with wooden buttons and cuffed sleeves.',
      'category': 'Wearables',
      'colorHex': '0xFF8B254D',
      'colorName': 'Berry Rose',
      'size': 'L',
      'estimatedBudget': 'Rs 5,800',
      'requestedDeadline': 'In 10 days',
      'status': CustomRequestStatus.quoteSent,
      'quotedPrice': 5400,
    },
    {
      'daysAgo': 9,
      'title': 'Custom Graduation Bunny Plush',
      'description': 'Amigurumi bunny wearing a miniature black graduation cap and rolled diploma.',
      'category': 'Amigurumi',
      'colorHex': '0xFF6B8E78',
      'colorName': 'Sage Green',
      'size': 'S',
      'estimatedBudget': 'Rs 2,800',
      'requestedDeadline': 'In 6 days',
      'status': CustomRequestStatus.inProgress,
      'quotedPrice': 2600,
    },
    {
      'daysAgo': 17,
      'title': 'Boho Market Mesh Tote',
      'description': 'Extra-strong ecru cotton mesh tote with wide shoulder strap for books and groceries.',
      'category': 'Bags',
      'colorHex': '0xFFC4A484',
      'colorName': 'Warm Oat',
      'size': 'L',
      'estimatedBudget': 'Rs 2,400',
      'requestedDeadline': 'Completed',
      'status': CustomRequestStatus.completed,
      'quotedPrice': 2200,
    },
    {
      'daysAgo': 24,
      'title': 'Matching Couple Winter Scarves',
      'description': 'Chunky ribbed acrylic-wool blend scarves in charcoal and ivory.',
      'category': 'Wearables',
      'colorHex': '0xFF5D6B78',
      'colorName': 'Slate',
      'size': 'L',
      'estimatedBudget': 'Rs 4,500',
      'requestedDeadline': 'Last week',
      'status': CustomRequestStatus.declined,
      'quotedPrice': null,
    },
  ];

  Future<void> _ensureAdminCaller(String adminUid) async {
    final caller = await _store.getDocument('users', adminUid.trim());
    if (caller == null || caller['role'] != 'admin') {
      throw const DemoSeederException(
        'Admin permissions are required to initialize demo data.',
        code: 'permission-denied',
      );
    }
  }

  /// Automatically initializes demo data once when an authorized admin opens
  /// the Admin Dashboard.
  ///
  /// - Uses a persistent Firestore marker (`app_metadata/demo_seed_v1`) so
  ///   seeding runs only once.
  /// - Recognizes existing `demo_batch_v1` records without duplicating them,
  ///   and corrects vendor associations if needed.
  /// - If no approved vendor exists yet, safely skips without writing the
  ///   completion marker so it can retry once a vendor is approved.
  Future<DemoSeedResult?> ensureDemoDataInitialized({
    required String adminUid,
  }) async {
    if (!isAvailable || adminUid.trim().isEmpty) {
      return null;
    }

    await _ensureAdminCaller(adminUid);

    final marker = await _store.getDocument(
      completionCollection,
      completionDocId,
    );
    if (marker != null && marker['completed'] == true) {
      return null;
    }

    try {
      final result = await seedDemoData(adminUid: adminUid);
      await _store.setDocument(completionCollection, completionDocId, {
        'completed': true,
        'demoBatchId': demoBatchId,
        'initializedBy': adminUid.trim(),
        'approvedVendorsCount': result.approvedVendorsUsed,
        'ordersCreated': result.ordersCreated,
        'ordersUpdated': result.ordersUpdated,
        'completedAt': _encodeDate(DateTime.now()),
      });
      return result;
    } on DemoSeederException catch (e) {
      if (e.code == 'no-approved-vendor' || e.code == 'no-listings') {
        return null;
      }
      rethrow;
    }
  }

  Future<DemoSeedResult> seedDemoData({
    required String adminUid,
  }) async {
    if (!isAvailable) {
      throw const DemoSeederException(
        'Firestore is not configured yet.',
        code: 'not-configured',
      );
    }
    if (adminUid.trim().isEmpty) {
      throw const DemoSeederException(
        'Please sign in with an admin account before seeding demo data.',
        code: 'unauthenticated',
      );
    }

    try {
      await _ensureAdminCaller(adminUid);
      final vendorEntries = await _store.fetchActiveVendors();
      final userEntries = await _store.fetchUsers();
      final allUsers = userEntries
          .map((e) => UserProfile.fromMap(e.data, uid: e.id))
          .toList();

      // Build deduplicated list of approved vendors from BOTH `vendors`
      // (`status == 'Active'`, preferring `ownerUid` over doc id) AND `users`
      // (`role == 'vendor'`), so vendor dashboards always match the logged-in UID.
      final Map<String, VendorApplication> approvedVendorByUid = {};
      for (final entry in vendorEntries) {
        final rawApp = VendorApplication.fromMap(entry.data, uid: entry.id);
        if (!rawApp.isActive) continue;
        final resolvedUid =
            rawApp.ownerUid.trim().isNotEmpty ? rawApp.ownerUid.trim() : entry.id;
        approvedVendorByUid[resolvedUid] = VendorApplication(
          uid: resolvedUid,
          ownerUid: resolvedUid,
          studioName: rawApp.studioName.isNotEmpty
              ? rawApp.studioName
              : 'Loop & Lace Studio',
          bio: rawApp.bio,
          location: rawApp.location,
          status: rawApp.status,
          createdAt: rawApp.createdAt,
          updatedAt: rawApp.updatedAt,
        );
      }

      for (final user in allUsers) {
        if (user.role == AppRole.vendor &&
            !approvedVendorByUid.containsKey(user.uid)) {
          approvedVendorByUid[user.uid] = VendorApplication(
            uid: user.uid,
            ownerUid: user.uid,
            studioName: user.displayNameOrEmail,
            bio: user.bio,
            location: user.city,
            status: 'Active',
          );
        }
      }

      final vendors = approvedVendorByUid.values.toList();

      if (vendors.isEmpty) {
        throw const DemoSeederException(
          'No approved vendor account found. Approve at least one vendor in '
          'Vendor Management first (or apply from a user profile and approve it) '
          'so demo orders and earnings attach to a real studio.',
          code: 'no-approved-vendor',
        );
      }

      final productEntries = await _store.fetchProducts();
      final listings = productEntries
          .map((e) => CatalogListing.fromMap(e.data, id: e.id))
          .where((l) => l.isActive)
          .toList();

      if (listings.isEmpty) {
        throw const DemoSeederException(
          'No active product or pattern listings found in Firestore. '
          'Open the Home or Patterns screen once to seed the initial catalog first.',
          code: 'no-listings',
        );
      }

      final customerProfiles = allUsers
          .where((u) => u.role == AppRole.customer)
          .toList();

      final now = DateTime.now();
      int ordersCreated = 0;
      int ordersUpdated = 0;
      int customCreated = 0;
      int customUpdated = 0;
      int reviewsCreated = 0;
      int reviewsUpdated = 0;
      int notificationsCreated = 0;
      int skipped = 0;

      // 1. Seed 18 realistic orders spread across the past 30 days
      for (var i = 0; i < _orderBlueprints.length; i++) {
        final orderId = 'demo_v1_order_${(i + 1).toString().padLeft(2, '0')}';
        final existing = await _store.getDocument('orders', orderId);
        final listing = listings[i % listings.length];
        final vendor = _resolveVendorForListing(listing, vendors, i);
        final targetVendorIds = <String>{vendor.uid, 'seed'}.toList();

        if (existing != null) {
          if (existing['isDemo'] == true &&
              existing['demoBatchId'] == demoBatchId) {
            final currentVendorIds = (existing['vendorIds'] as List<dynamic>?)
                    ?.map((e) => e.toString())
                    .toSet() ??
                <String>{};
            final targetSet = targetVendorIds.toSet();
            final needsVendorSync =
                currentVendorIds.length != targetSet.length ||
                !currentVendorIds.containsAll(targetSet) ||
                existing['primaryMaker'] != vendor.studioName;
            if (needsVendorSync) {
              final rawItems = (existing['items'] as List<dynamic>?)
                      ?.whereType<Map>()
                      .map((m) {
                        final copy = Map<String, dynamic>.from(m);
                        copy['vendorId'] = vendor.uid;
                        copy['maker'] = vendor.studioName;
                        return copy;
                      })
                      .toList() ??
                  const <Map<String, dynamic>>[];
              await _store.updateDocument('orders', orderId, {
                'vendorIds': targetVendorIds,
                'makerNames': [vendor.studioName],
                'primaryMaker': vendor.studioName,
                if (rawItems.isNotEmpty) 'items': rawItems,
                'updatedAt': _encodeDate(now),
              });
              ordersUpdated++;
            } else {
              skipped++;
            }
          } else {
            skipped++;
          }
          continue;
        }

        final bp = _orderBlueprints[i];
        final buyer = _sampleBuyers[i % _sampleBuyers.length];
        final customerId = customerProfiles.isNotEmpty
            ? customerProfiles[i % customerProfiles.length].uid
            : adminUid;

        final qty = bp['qty'] as int;
        final unitPrice = listing.price > 0 ? listing.price : 450;
        final subtotal = unitPrice * qty;
        final deliveryFee = listing.isPattern ? 0 : (bp['speed'] == 'Express Courier' ? 400 : 250);
        final discount = i % 4 == 0 ? 200 : 0;
        final totalAmount = (subtotal + deliveryFee - discount).clamp(0, 9999999);
        final createdAt = now.subtract(
          Duration(
            days: bp['daysAgo'] as int,
            hours: (i * 3) % 20,
            minutes: (i * 11) % 55,
          ),
        );
        final status = bp['status'] as OrderStatus;
        final statusStr = OrderRecord.statusToString(status);

        final lineItem = OrderLineItem(
          productId: listing.id,
          vendorId: vendor.uid,
          title: listing.title,
          maker: vendor.studioName,
          price: unitPrice,
          quantity: qty,
          imagePath: listing.imagePath.isNotEmpty
              ? listing.imagePath
              : LocalImageGallery.defaultProductImage,
          selectedColor: i.isEven ? 'Blush Pink' : 'Sage Green',
          isPattern: listing.isPattern,
        );

        final data = <String, dynamic>{
          'orderNumber': '#LNL-D${(101 + i).toString().padLeft(3, '0')}',
          'customerId': customerId,
          'customerName': buyer['name'],
          'customerEmail': buyer['email'],
          'customerPhone': buyer['phone'],
          'recipientName': buyer['name'],
          'deliveryAddressText': buyer['address'],
          'city': buyer['city'],
          'items': [lineItem.toMap()],
          'vendorIds': targetVendorIds,
          'makerNames': [vendor.studioName],
          'primaryMaker': vendor.studioName,
          'primaryImage': lineItem.imagePath,
          'subtotal': subtotal,
          'deliveryFee': deliveryFee,
          'discount': discount,
          'totalAmount': totalAmount,
          'promoCode': discount > 0 ? 'LOOP200' : '',
          'shippingSpeed': bp['speed'],
          'paymentMethod': bp['pay'],
          'makerNote': i % 3 == 0 ? 'Please include a handwritten gift card.' : '',
          'trackingNumber': status == OrderStatus.shipped || status == OrderStatus.delivered
              ? 'PK-${880000 + i * 173}'
              : '',
          'status': statusStr,
          'createdAt': _encodeDate(createdAt),
          'updatedAt': _encodeDate(createdAt.add(const Duration(hours: 6))),
          'isDemo': true,
          'demoBatchId': demoBatchId,
        };

        await _store.setDocument('orders', orderId, data);
        ordersCreated++;
      }

      // 2. Seed 5 realistic custom crochet requests
      for (var i = 0; i < _customOrderBlueprints.length; i++) {
        final reqId = 'demo_v1_custom_${(i + 1).toString().padLeft(2, '0')}';
        final existing = await _store.getDocument('custom_requests', reqId);
        final vendor = vendors[i % vendors.length];
        if (existing != null) {
          if (existing['isDemo'] == true &&
              existing['demoBatchId'] == demoBatchId &&
              existing['vendorId'] != vendor.uid) {
            await _store.updateDocument('custom_requests', reqId, {
              'vendorId': vendor.uid,
              'makerName': vendor.studioName,
              'updatedAt': _encodeDate(now),
            });
            customUpdated++;
          } else {
            skipped++;
          }
          continue;
        }

        final bp = _customOrderBlueprints[i];
        final buyer = _sampleBuyers[(i + 2) % _sampleBuyers.length];
        final customerId = customerProfiles.isNotEmpty
            ? customerProfiles[i % customerProfiles.length].uid
            : adminUid;
        final createdAt = now.subtract(Duration(days: bp['daysAgo'] as int, hours: 2));
        final imageOption = LocalImageGallery.productImages[
            i % LocalImageGallery.productImages.length];

        final data = <String, dynamic>{
          'customerId': customerId,
          'customerName': buyer['name'],
          'vendorId': vendor.uid,
          'makerName': vendor.studioName,
          'title': bp['title'],
          'description': bp['description'],
          'category': bp['category'],
          'colorHex': bp['colorHex'],
          'colorName': bp['colorName'],
          'size': bp['size'],
          'estimatedBudget': bp['estimatedBudget'],
          'requestedDeadline': bp['requestedDeadline'],
          'referenceImagePath': imageOption.assetPath,
          'quotedPrice': bp['quotedPrice'],
          'status': CustomOrderRecord.statusToString(
            bp['status'] as CustomRequestStatus,
          ),
          'createdAt': _encodeDate(createdAt),
          'updatedAt': _encodeDate(createdAt.add(const Duration(hours: 4))),
          'isDemo': true,
          'demoBatchId': demoBatchId,
        };

        await _store.setDocument('custom_requests', reqId, data);
        customCreated++;
      }

      // 3. Seed 8 realistic product/maker reviews
      for (var i = 0; i < _reviewBlueprints.length; i++) {
        final revId = 'demo_v1_review_${(i + 1).toString().padLeft(2, '0')}';
        final existing = await _store.getDocument('reviews', revId);
        final listing = listings[i % listings.length];
        final vendor = _resolveVendorForListing(listing, vendors, i);
        if (existing != null) {
          if (existing['isDemo'] == true &&
              existing['demoBatchId'] == demoBatchId &&
              existing['vendorId'] != vendor.uid) {
            await _store.updateDocument('reviews', revId, {
              'vendorId': vendor.uid,
              'makerName': vendor.studioName,
            });
            reviewsUpdated++;
          } else {
            skipped++;
          }
          continue;
        }

        final bp = _reviewBlueprints[i];
        final buyer = _sampleBuyers[i % _sampleBuyers.length];
        final customerId = customerProfiles.isNotEmpty
            ? customerProfiles[i % customerProfiles.length].uid
            : adminUid;
        final createdAt = now.subtract(Duration(days: bp['daysAgo'] as int, hours: 5));

        final data = <String, dynamic>{
          'productId': listing.id,
          'productTitle': listing.title,
          'vendorId': vendor.uid,
          'makerName': vendor.studioName,
          'customerId': customerId,
          'userName': buyer['name'],
          'rating': bp['rating'],
          'comment': bp['comment'],
          'tags': bp['tags'],
          'referenceImagePath': listing.imagePath,
          'isPublic': true,
          'createdAt': _encodeDate(createdAt),
          'isDemo': true,
          'demoBatchId': demoBatchId,
        };

        await _store.setDocument('reviews', revId, data);
        reviewsCreated++;
      }

      // 4. Seed notifications for the admin and each approved vendor
      final adminNotifId = 'demo_v1_notif_admin_summary';
      if (!await _store.userNotificationExists(adminUid, adminNotifId)) {
        await _store.setUserNotification(adminUid, adminNotifId, {
          'title': 'Demo marketplace activity ready',
          'subtitle':
              '18 sample orders, 5 custom requests, and 8 reviews populated across the last 30 days.',
          'type': 'vendor',
          'isRead': false,
          'createdAt': _encodeDate(now.subtract(const Duration(minutes: 15))),
          'isDemo': true,
          'demoBatchId': demoBatchId,
        });
        notificationsCreated++;
      } else {
        skipped++;
      }

      for (var i = 0; i < vendors.length; i++) {
        final vendor = vendors[i];
        final orderNotifId = 'demo_v1_notif_vendor_order_$i';
        if (!await _store.userNotificationExists(vendor.uid, orderNotifId)) {
          await _store.setUserNotification(vendor.uid, orderNotifId, {
            'title': 'New sample orders in ${vendor.studioName}',
            'subtitle':
                'Check your Vendor Orders tab to review pending and in-progress demo orders.',
            'type': 'order',
            'isRead': false,
            'createdAt': _encodeDate(now.subtract(const Duration(hours: 2))),
            'isDemo': true,
            'demoBatchId': demoBatchId,
          });
          notificationsCreated++;
        } else {
          skipped++;
        }

        final customNotifId = 'demo_v1_notif_vendor_custom_$i';
        if (!await _store.userNotificationExists(vendor.uid, customNotifId)) {
          await _store.setUserNotification(vendor.uid, customNotifId, {
            'title': 'Custom crochet inquiry received',
            'subtitle':
                'A customer requested a bespoke piece. Review details in Custom Orders.',
            'type': 'custom',
            'isRead': true,
            'createdAt': _encodeDate(now.subtract(const Duration(days: 1))),
            'isDemo': true,
            'demoBatchId': demoBatchId,
          });
          notificationsCreated++;
        } else {
          skipped++;
        }
      }

      return DemoSeedResult(
        ordersCreated: ordersCreated,
        ordersUpdated: ordersUpdated,
        customOrdersCreated: customCreated,
        customOrdersUpdated: customUpdated,
        reviewsCreated: reviewsCreated,
        reviewsUpdated: reviewsUpdated,
        notificationsCreated: notificationsCreated,
        skippedExisting: skipped,
        approvedVendorsUsed: vendors.length,
        listingsUsed: listings.length,
      );
    } on DemoSeederException {
      rethrow;
    } on FirebaseException catch (e) {
      throw DemoSeederException(
        _mapError(e, 'Unable to generate demo data right now.'),
        code: e.code,
      );
    } catch (e) {
      throw DemoSeederException('Unable to generate demo data: $e');
    }
  }

  Future<DemoClearResult> clearDemoData({
    required String adminUid,
  }) async {
    if (!isAvailable) {
      throw const DemoSeederException(
        'Firestore is not configured yet.',
        code: 'not-configured',
      );
    }
    if (adminUid.trim().isEmpty) {
      throw const DemoSeederException(
        'Please sign in as an admin to clear demo data.',
        code: 'unauthenticated',
      );
    }

    try {
      final ordersDeleted = await _store.deleteDemoDocuments(
        collection: 'orders',
        demoBatchId: demoBatchId,
      );
      final customDeleted = await _store.deleteDemoDocuments(
        collection: 'custom_requests',
        demoBatchId: demoBatchId,
      );
      final reviewsDeleted = await _store.deleteDemoDocuments(
        collection: 'reviews',
        demoBatchId: demoBatchId,
      );

      final uidsToClean = <String>{adminUid};
      final activeVendors = await _store.fetchActiveVendors();
      for (final v in activeVendors) {
        uidsToClean.add(v.id);
      }
      int notificationsDeleted = 0;
      for (final uid in uidsToClean) {
        notificationsDeleted += await _store.deleteDemoNotifications(
          uid: uid,
          demoBatchId: demoBatchId,
        );
      }

      await _store.deleteDocument(completionCollection, completionDocId);

      return DemoClearResult(
        ordersDeleted: ordersDeleted,
        customOrdersDeleted: customDeleted,
        reviewsDeleted: reviewsDeleted,
        notificationsDeleted: notificationsDeleted,
      );
    } on FirebaseException catch (e) {
      throw DemoSeederException(
        _mapError(e, 'Unable to clear demo data right now.'),
        code: e.code,
      );
    } catch (e) {
      throw DemoSeederException('Unable to clear demo data: $e');
    }
  }

  VendorApplication _resolveVendorForListing(
    CatalogListing listing,
    List<VendorApplication> approvedVendors,
    int index,
  ) {
    final match = approvedVendors.where((v) => v.uid == listing.vendorId);
    if (match.isNotEmpty) return match.first;
    return approvedVendors[index % approvedVendors.length];
  }

  static String _mapError(FirebaseException e, String fallback) {
    switch (e.code) {
      case 'permission-denied':
        return 'Admin permissions are required to manage demo data.';
      case 'unavailable':
        return 'Database is temporarily unavailable. Please try again.';
      default:
        return e.message?.isNotEmpty == true ? e.message! : fallback;
    }
  }
}
