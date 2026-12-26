import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loop_and_lace/screens/admin/admin_panel_screen.dart';
import 'package:loop_and_lace/services/admin_service.dart';
import 'package:loop_and_lace/services/demo_data_seeder_service.dart';
import 'package:loop_and_lace/utils/local_image_gallery.dart';

import 'marketplace_test.dart';

class InMemoryDemoDataStore implements DemoDataStore {
  final Map<String, Map<String, dynamic>> vendors = {};
  final Map<String, Map<String, dynamic>> products = {};
  final Map<String, Map<String, dynamic>> users = {};
  final Map<String, Map<String, Map<String, dynamic>>> collections = {
    'orders': {},
    'custom_requests': {},
    'reviews': {},
    'app_metadata': {},
  };
  final Map<String, Map<String, Map<String, dynamic>>> notificationsByUid = {};

  @override
  bool get isAvailable => true;

  @override
  Future<List<DemoDocEntry>> fetchActiveVendors() async {
    return vendors.entries
        .where((e) => e.value['status'] == 'Active')
        .map((e) => DemoDocEntry(id: e.key, data: Map.from(e.value)))
        .toList();
  }

  @override
  Future<List<DemoDocEntry>> fetchProducts() async {
    return products.entries
        .map((e) => DemoDocEntry(id: e.key, data: Map.from(e.value)))
        .toList();
  }

  @override
  Future<List<DemoDocEntry>> fetchUsers() async {
    return users.entries
        .map((e) => DemoDocEntry(id: e.key, data: Map.from(e.value)))
        .toList();
  }

  @override
  Future<Map<String, dynamic>?> getDocument(
    String collection,
    String docId,
  ) async {
    if (collection == 'users') {
      final user = users[docId];
      return user == null ? null : Map.from(user);
    }
    final doc = collections[collection]?[docId];
    return doc == null ? null : Map.from(doc);
  }

  @override
  Future<void> setDocument(
    String collection,
    String docId,
    Map<String, dynamic> data,
  ) async {
    collections.putIfAbsent(collection, () => {})[docId] = Map.from(data);
  }

  @override
  Future<void> updateDocument(
    String collection,
    String docId,
    Map<String, dynamic> data,
  ) async {
    collections[collection]?[docId]?.addAll(data);
  }

  @override
  Future<void> deleteDocument(String collection, String docId) async {
    collections[collection]?.remove(docId);
  }

  @override
  Future<bool> userNotificationExists(String uid, String notifId) async {
    return notificationsByUid[uid]?.containsKey(notifId) ?? false;
  }

  @override
  Future<void> setUserNotification(
    String uid,
    String notifId,
    Map<String, dynamic> data,
  ) async {
    notificationsByUid.putIfAbsent(uid, () => {})[notifId] = Map.from(data);
  }

  @override
  Future<int> deleteDemoDocuments({
    required String collection,
    required String demoBatchId,
  }) async {
    final map = collections[collection];
    if (map == null) return 0;
    final keysToRemove = map.entries
        .where((e) =>
            e.value['isDemo'] == true && e.value['demoBatchId'] == demoBatchId)
        .map((e) => e.key)
        .toList();
    for (final k in keysToRemove) {
      map.remove(k);
    }
    return keysToRemove.length;
  }

  @override
  Future<int> deleteDemoNotifications({
    required String uid,
    required String demoBatchId,
  }) async {
    final map = notificationsByUid[uid];
    if (map == null) return 0;
    final keysToRemove = map.entries
        .where((e) =>
            e.value['isDemo'] == true && e.value['demoBatchId'] == demoBatchId)
        .map((e) => e.key)
        .toList();
    for (final k in keysToRemove) {
      map.remove(k);
    }
    return keysToRemove.length;
  }
}

InMemoryDemoDataStore _populatedStore() {
  final store = InMemoryDemoDataStore();
  store.users['admin-1'] = {
    'uid': 'admin-1',
    'name': 'Admin',
    'email': 'admin@example.com',
    'role': 'admin',
  };
  store.users['cust-1'] = {
    'uid': 'cust-1',
    'name': 'Ayesha',
    'email': 'ayesha@example.com',
    'role': 'customer',
  };
  store.vendors['vendor-1'] = {
    'ownerUid': 'vendor-1',
    'name': 'Sage Studio',
    'bio': 'Handcrafted crochet plushies & bags',
    'location': 'Lahore',
    'status': 'Active',
  };
  store.products['prod_1'] = {
    'vendorId': 'vendor-1',
    'maker': 'Sage Studio',
    'title': 'Berry Bunny',
    'price': 1850,
    'category': 'Amigurumi',
    'isPattern': false,
    'isActive': true,
    'imagePath': LocalImageGallery.productImages.first.assetPath,
  };
  store.products['pat_1'] = {
    'vendorId': 'seed',
    'maker': 'Loop & Lace',
    'title': 'Daisy Tote Pattern',
    'price': 450,
    'category': 'Bags',
    'isPattern': true,
    'isActive': true,
    'imagePath': LocalImageGallery.patternImages.first.assetPath,
  };
  return store;
}

void main() {
  group('DemoDataSeederService', () {
    test('blocks non-admin callers with permission-denied', () async {
      final store = _populatedStore();
      final seeder = DemoDataSeederService(
        store: store,
        useFirestoreTimestamps: false,
      );

      await expectLater(
        () => seeder.ensureDemoDataInitialized(adminUid: 'cust-1'),
        throwsA(
          isA<DemoSeederException>().having(
            (e) => e.code,
            'code',
            'permission-denied',
          ),
        ),
      );
      expect(
        store.collections['app_metadata']?[DemoDataSeederService.completionDocId],
        isNull,
      );
    });

    test(
        'skips without completion marker when no approved vendor exists, then initializes once vendor is approved',
        () async {
      final store = _populatedStore();
      store.vendors.clear();
      final seeder = DemoDataSeederService(
        store: store,
        useFirestoreTimestamps: false,
      );

      // No approved vendor yet -> safely returns null and does NOT write marker
      final skippedResult =
          await seeder.ensureDemoDataInitialized(adminUid: 'admin-1');
      expect(skippedResult, isNull);
      expect(store.collections['orders'], isEmpty);
      expect(
        store.collections['app_metadata']?[DemoDataSeederService.completionDocId],
        isNull,
      );

      // Approve a vendor and retry
      store.vendors['vendor-1'] = {
        'ownerUid': 'vendor-1',
        'name': 'Sage Studio',
        'status': 'Active',
      };
      final initializedResult =
          await seeder.ensureDemoDataInitialized(adminUid: 'admin-1');
      expect(initializedResult, isNotNull);
      expect(initializedResult!.ordersCreated, 18);
      expect(
        store.collections['app_metadata']?[DemoDataSeederService.completionDocId]
            ?['completed'],
        isTrue,
      );

      // Subsequent calls see completion marker and exit immediately
      final secondRun =
          await seeder.ensureDemoDataInitialized(adminUid: 'admin-1');
      expect(secondRun, isNull);
      expect(store.collections['orders']!.length, 18);
    });

    test(
        'recognizes existing demo_batch_v1, fixes wrong vendor associations, and preserves real data',
        () async {
      final store = _populatedStore();
      store.collections['orders']!['real-order-1'] = {
        'orderNumber': '#LNL-REAL',
        'status': 'delivered',
        'totalAmount': 2500,
        'vendorIds': ['someone-else'],
      };
      store.collections['orders']!['demo_v1_order_01'] = {
        'orderNumber': '#LNL-D101',
        'status': 'pending',
        'totalAmount': 2100,
        'vendorIds': ['stale-vendor-id'],
        'primaryMaker': 'Old Studio',
        'isDemo': true,
        'demoBatchId': DemoDataSeederService.demoBatchId,
      };
      store.collections['reviews']!['real-review-1'] = {
        'productTitle': 'Berry Bunny',
        'comment': 'Real customer review',
      };

      final seeder = DemoDataSeederService(
        store: store,
        useFirestoreTimestamps: false,
      );

      final result = await seeder.ensureDemoDataInitialized(adminUid: 'admin-1');
      expect(result, isNotNull);
      expect(result!.ordersCreated, 17); // 17 created + 1 existing corrected
      expect(result.ordersUpdated, 1);

      // Existing demo order corrected without duplication
      expect(
        store.collections['orders']!['demo_v1_order_01']!['vendorIds'],
        ['vendor-1', 'seed'],
      );
      expect(
        store.collections['orders']!['demo_v1_order_01']!['primaryMaker'],
        'Sage Studio',
      );
      // Real order untouched
      expect(
        store.collections['orders']!['real-order-1']!['vendorIds'],
        ['someone-else'],
      );
      expect(store.collections['orders']!.length, 19); // 18 demo + 1 real
    });
  });

  group('AdminPanelScreen Automatic Demo Initialization', () {
    testWidgets(
        'hides Demo Data Tools buttons and auto-initializes demo data once',
        (tester) async {
      final demoStore = _populatedStore();
      final demoSeeder = DemoDataSeederService(
        store: demoStore,
        useFirestoreTimestamps: false,
      );
      final adminStore = InMemoryAdminStore();
      final adminService = AdminService(
        store: adminStore,
        useServerTimestamps: false,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: AdminPanelScreen(
            adminUid: 'admin-1',
            adminService: adminService,
            demoSeederService: demoSeeder,
            onVendorsTap: () {},
            onNotificationTap: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      // UI stays clean like a production marketplace
      expect(find.text('Demo Data Tools'), findsNothing);
      expect(find.text('Generate Demo Data'), findsNothing);
      expect(find.text('Clear Demo Data'), findsNothing);

      // Auto-initialization ran once and persisted completion marker
      expect(demoStore.collections['orders']!.length, 18);
      expect(
        demoStore.collections['app_metadata']
            ?[DemoDataSeederService.completionDocId]?['completed'],
        isTrue,
      );
    });
  });
}
