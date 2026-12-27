import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:loop_and_lace/models/marketplace_models.dart';
import 'package:loop_and_lace/screens/admin/admin_management_screens.dart';
import 'package:loop_and_lace/screens/admin/admin_panel_screen.dart';
import 'package:loop_and_lace/screens/admin/admin_support_screens.dart';
import 'package:loop_and_lace/screens/customer/edit_profile_screen.dart';
import 'package:loop_and_lace/screens/vendor/new_listing_screen.dart';
import 'package:loop_and_lace/screens/vendor/vendor_listings_screen.dart';
import 'package:loop_and_lace/services/admin_service.dart';
import 'package:loop_and_lace/services/catalog_service.dart';
import 'package:loop_and_lace/services/engagement_service.dart';
import 'package:loop_and_lace/services/image_upload_service.dart';
import 'package:loop_and_lace/utils/image_source.dart';
import 'package:loop_and_lace/utils/local_image_gallery.dart';
import 'package:loop_and_lace/utils/screen_catalog.dart';

import 'catalog_test.dart' show InMemoryCatalogStore;
import 'marketplace_test.dart' show InMemoryAdminStore, InMemoryEngagementStore;

final _photo = ImageSource.encode(
  img.encodeJpg(img.Image(width: 8, height: 8)),
);

/// Pretends the user chose [count] different photos in the file dialog.
class _FakeUploads extends ImageUploadService {
  int count = 1;
  int lastLimit = 0;

  @override
  Future<List<String>> pickImages({int limit = 1}) async {
    lastLimit = limit;
    return [
      for (var i = 0; i < count && i < limit; i++)
        ImageSource.encode(img.encodeJpg(img.Image(width: 8 + i, height: 8))),
    ];
  }
}

Map<String, dynamic> _product(String title, {String vendorId = 'v1'}) => {
  'title': title,
  'maker': 'Zara Studio',
  'vendorId': vendorId,
  'price': 1200,
  'category': 'Bags',
  'imagePath': LocalImageGallery.productImages.first.assetPath,
  'imageUrls': [LocalImageGallery.productImages.first.assetPath],
  'isPattern': false,
  'isActive': true,
};

void _useTallScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(900, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  group('Image upload', () {
    testWidgets('shrinks a large device photo so it fits in Firestore', (
      tester,
    ) async {
      await tester.runAsync(() async {
        final source = img.Image(width: 1600, height: 1200);
        for (final p in source) {
          p.setRgb((p.x * 7) % 256, (p.y * 13) % 256, (p.x * p.y) % 256);
        }
        final service = ImageUploadService(
          devicePicker: (_) async => [
            Uint8List.fromList(img.encodePng(source)),
          ],
        );
        final stored = (await service.pickSingle())!;

        expect(ImageSource.isValid(stored), isTrue);
        expect(stored.length, lessThanOrEqualTo(ImageSource.maxDataUriLength));
        final decoded = img.decodeJpg(ImageSource.decode(stored)!)!;
        expect(decoded.width, lessThanOrEqualTo(900));
        expect(decoded.width / decoded.height, closeTo(4 / 3, 0.02));
      });
    });

    testWidgets('reports a file that is not an image', (tester) async {
      await tester.runAsync(() async {
        final service = ImageUploadService(
          devicePicker: (_) async => [
            Uint8List.fromList([1, 2, 3, 4]),
          ],
        );
        await expectLater(
          service.pickSingle(),
          throwsA(isA<ImageUploadException>()),
        );
      });
    });

    testWidgets('vendor publishes a listing with photos from the computer', (
      tester,
    ) async {
      _useTallScreen(tester);
      final store = InMemoryCatalogStore();
      final uploads = _FakeUploads()..count = 2;
      var published = false;
      await tester.pumpWidget(
        MaterialApp(
          home: NewListingScreen(
            vendorId: 'v1',
            studioName: 'Zara Studio',
            catalogService: CatalogService(
              store: store,
              useServerTimestamps: false,
            ),
            imageUploadService: uploads,
            onBack: () {},
            onPublish: () => published = true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Upload'));
      await tester.pumpAndSettle();
      expect(uploads.lastLimit, 4);

      await tester.enterText(find.byType(TextFormField).at(0), 'Uploaded Bag');
      await tester.enterText(find.byType(TextFormField).at(1), '2500');
      await tester.tap(find.text('Publish listing'));
      await tester.pumpAndSettle();

      expect(published, isTrue);
      final saved = store.products.values.single;
      expect(saved['imageUrls'], hasLength(2));
      expect(ImageSource.isUploaded(saved['imagePath'] as String), isTrue);
    });

    testWidgets('profile photo can be uploaded', (tester) async {
      _useTallScreen(tester);
      final original = ImageUploadService.instance;
      ImageUploadService.instance = _FakeUploads();
      addTearDown(() => ImageUploadService.instance = original);
      String? savedPhoto;
      String? savedCity;
      await tester.pumpWidget(
        MaterialApp(
          home: EditProfileScreen(
            initialName: 'Hira',
            initialBio: '',
            initialCity: 'Gujrat',
            initialPhone: '',
            onBack: () {},
            onSave: (_, _, city, _, _, _, photo) {
              savedCity = city;
              savedPhoto = photo;
            },
          ),
        ),
      );
      await tester.tap(find.byIcon(Icons.camera_alt));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Upload from this device'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(ElevatedButton).last);
      await tester.pumpAndSettle();

      expect(ImageSource.isUploaded(savedPhoto!), isTrue);
      expect(savedCity, 'Gujrat');
    });
  });

  group('Admin catalog', () {
    late InMemoryAdminStore admin;
    late InMemoryCatalogStore catalog;

    Future<void> open(WidgetTester tester) async {
      _useTallScreen(tester);
      await tester.pumpWidget(
        MaterialApp(
          home: AdminCatalogModerationScreen(
            adminUid: 'admin-1',
            adminService: AdminService(
              store: admin,
              useServerTimestamps: false,
            ),
            catalogService: CatalogService(
              store: catalog,
              useServerTimestamps: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    setUp(() {
      admin = InMemoryAdminStore();
      catalog = InMemoryCatalogStore();
      admin.vendors['v1'] = {
        'uid': 'v1',
        'name': 'Zara Studio',
        'status': 'Active',
      };
    });

    testWidgets('admin adds a product for a chosen studio', (tester) async {
      await open(tester);
      await tester.tap(find.text('Add Product or Pattern'));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(DropdownButton<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Zara Studio').last);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Gallery'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Granny Bag').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).at(0), 'Admin Bag');
      await tester.enterText(find.byType(TextFormField).at(1), '900');
      await tester.tap(find.text('Publish listing'));
      await tester.pumpAndSettle();

      final saved = catalog.products.values.single;
      expect(saved['title'], 'Admin Bag');
      expect(saved['vendorId'], 'v1');
      expect(saved['maker'], 'Zara Studio');
    });

    testWidgets('admin edits a vendor product and it stays with the vendor', (
      tester,
    ) async {
      admin.products['p1'] = _product('Old Title');
      catalog.products['p1'] = _product('Old Title');
      await open(tester);
      await tester.tap(find.byTooltip('Edit'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).at(0), 'New Title');
      await tester.tap(find.text('Update listing'));
      await tester.pumpAndSettle();

      expect(catalog.products['p1']?['title'], 'New Title');
      expect(catalog.products['p1']?['vendorId'], 'v1');
    });

    testWidgets('search and the Hidden filter narrow the list', (tester) async {
      admin.products['p1'] = _product('Sun Hat');
      admin.products['p2'] = _product('Moon Bag');
      await open(tester);
      await tester.enterText(find.byType(TextField), 'moon');
      await tester.pumpAndSettle();
      expect(find.text('Moon Bag'), findsOneWidget);
      expect(find.text('Sun Hat'), findsNothing);

      await tester.tap(find.byTooltip('Hide'));
      await tester.pumpAndSettle();
      expect(admin.products['p2']?['hiddenByAdmin'], isTrue);
      await tester.tap(find.text('Hidden').first);
      await tester.pumpAndSettle();
      expect(find.text('Moon Bag'), findsOneWidget);
    });
  });

  group('Admin people and support', () {
    late InMemoryAdminStore store;
    late AdminService service;

    setUp(() {
      store = InMemoryAdminStore();
      service = AdminService(store: store, useServerTimestamps: false);
      store.users['u1'] = {
        'uid': 'u1',
        'name': 'Hira Ali',
        'email': 'hira@example.com',
        'role': 'customer',
      };
    });

    testWidgets('admin blocks a user', (tester) async {
      _useTallScreen(tester);
      await tester.pumpWidget(
        MaterialApp(home: AdminUsersScreen(adminService: service)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Manage user'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Block account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Block'));
      await tester.pumpAndSettle();

      expect(store.users['u1']?['isBlocked'], isTrue);
      expect(find.text('BLOCKED'), findsOneWidget);
    });

    testWidgets('admin answers a support message', (tester) async {
      _useTallScreen(tester);
      store.others['support_tickets'] = {
        't1': {
          'uid': 'u1',
          'email': 'hira@example.com',
          'message': 'Where is my order?',
          'status': 'open',
        },
      };
      await tester.pumpWidget(
        MaterialApp(home: AdminTicketsScreen(adminService: service)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reply'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'It ships today.');
      await tester.tap(find.text('Send Reply'));
      await tester.pumpAndSettle();

      expect(find.text('Reply: It ships today.'), findsOneWidget);
      expect(store.notifications, hasLength(1));
    });

    test('announcements reach only the chosen role', () async {
      store.users['v1'] = {'uid': 'v1', 'name': 'Zara', 'role': 'vendor'};
      final sent = await service.sendAnnouncement(
        title: 'Hello',
        message: 'New categories are live.',
        audience: AppRole.vendor,
      );
      expect(sent, 1);
      expect(store.notifications, hasLength(1));
    });

    test('suspending a studio takes its listings off sale', () async {
      store.vendors['v1'] = {
        'uid': 'v1',
        'name': 'Zara Studio',
        'status': 'Active',
      };
      store.products['p1'] = _product('Moon Bag');
      final vendor = (await service.watchVendors().first).single;
      await service.suspendOrRejectVendor(vendor);
      final listing = (await service.watchAllListings().first).single;
      expect(listing.isVisible, isFalse);
    });

    testWidgets('admin panel links to every management screen at phone width', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(375, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: AdminPanelScreen(
            adminService: service,
            onVendorsTap: () {},
            onNotificationTap: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final label in [
        'Products & Patterns',
        'Reviews',
        'Custom requests',
        'Support',
        'Announcement',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.arrow_back_ios_new));
        await tester.pumpAndSettle();
      }
    });
  });

  group('Vendor flows', () {
    testWidgets('vendor hides a listing and still sees it', (tester) async {
      _useTallScreen(tester);
      final store = InMemoryCatalogStore()..products['p1'] = _product('Hat');
      final service = CatalogService(store: store, useServerTimestamps: false);
      await tester.pumpWidget(
        MaterialApp(
          home: VendorListingsScreen(
            vendorId: 'v1',
            studioName: 'Zara Studio',
            catalogService: service,
            onBack: () {},
            onNewListingTap: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Hide'));
      await tester.pumpAndSettle();

      expect(find.text('Hat'), findsOneWidget);
      expect(find.text('Hidden from customers'), findsOneWidget);
      final forCustomers = await tester.runAsync(
        () => service.watchListings().first,
      );
      expect(forCustomers, isEmpty);
    });

    test('editing a hidden listing keeps it hidden', () async {
      final store = InMemoryCatalogStore()
        ..products['p1'] = {..._product('Hat'), 'isActive': false};
      final service = CatalogService(store: store, useServerTimestamps: false);
      final listing =
          (await service.watchListings(includeHidden: true).first).single;
      await service.updateListing(
        vendorId: 'v1',
        existingListing: listing,
        updatedListing: listing.copyWith(imageUrls: [_photo]),
      );
      expect(store.products['p1']?['isActive'], isFalse);
      expect(store.products['p1']?['imagePath'], _photo);
    });

    test('a shared order counts only the studio\'s own items', () {
      final order = OrderRecord.fromMap({
        'items': [
          {'vendorId': 'v1', 'maker': 'A', 'price': 100, 'quantity': 2},
          {'vendorId': 'v2', 'maker': 'B', 'price': 900, 'quantity': 1},
        ],
        'subtotal': 1100,
        'deliveryFee': 250,
        'totalAmount': 1350,
      }, id: 'o1');
      expect(order.totalForVendor('v1', 'A'), 200);
      expect(order.totalForVendor('v2', 'B'), 900);
    });
  });

  test('a customer sees the reply to their support message', () async {
    final store = InMemoryEngagementStore();
    store.supportTickets.add({
      'uid': 'u1',
      'email': 'hira@example.com',
      'message': 'Help',
      'status': 'resolved',
      'adminReply': 'Done',
    });
    final service = EngagementService(store: store, useServerTimestamps: false);
    final tickets = await service.watchSupportTickets('u1').first;
    expect(tickets.single.adminReply, 'Done');
    expect(await service.watchSupportTickets('u2').first, isEmpty);
  });
}
