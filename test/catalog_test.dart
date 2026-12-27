import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loop_and_lace/models/catalog_models.dart';
import 'package:loop_and_lace/screens/customer/customer_home_screen.dart';
import 'package:loop_and_lace/screens/customer/pattern_detail_screen.dart';
import 'package:loop_and_lace/screens/customer/pattern_library_screen.dart';
import 'package:loop_and_lace/screens/vendor/new_listing_screen.dart';
import 'package:loop_and_lace/screens/vendor/vendor_listings_screen.dart';
import 'package:loop_and_lace/services/catalog_service.dart';
import 'package:loop_and_lace/utils/local_image_gallery.dart';

class InMemoryCatalogStore implements CatalogStore {
  final Map<String, Map<String, dynamic>> categories = {};
  final Map<String, Map<String, dynamic>> products = {};
  final Map<String, Map<String, Map<String, dynamic>>> stepsByProduct = {};

  final StreamController<void> _categoryChanges =
      StreamController<void>.broadcast();
  final StreamController<void> _productChanges =
      StreamController<void>.broadcast();
  final StreamController<String> _stepChanges =
      StreamController<String>.broadcast();
  int _idCounter = 0;

  @override
  bool get isAvailable => true;

  @override
  String allocateProductId() {
    _idCounter++;
    return 'listing-$_idCounter';
  }

  List<CatalogRecord> _sortedCategories() {
    final list = categories.entries
        .map((e) => CatalogRecord(id: e.key, data: Map.from(e.value)))
        .toList();
    list.sort((a, b) =>
        ((a.data['order'] as num?)?.toInt() ?? 0)
            .compareTo((b.data['order'] as num?)?.toInt() ?? 0));
    return list;
  }

  List<CatalogRecord> _sortedProducts() {
    return products.entries
        .map((e) => CatalogRecord(id: e.key, data: Map.from(e.value)))
        .toList();
  }

  List<CatalogRecord> _sortedSteps(String productId) {
    final map = stepsByProduct[productId] ?? const {};
    final list = map.entries
        .map((e) => CatalogRecord(id: e.key, data: Map.from(e.value)))
        .toList();
    list.sort((a, b) =>
        ((a.data['stepNumber'] as num?)?.toInt() ?? 0)
            .compareTo((b.data['stepNumber'] as num?)?.toInt() ?? 0));
    return list;
  }

  @override
  Stream<List<CatalogRecord>> watchCategories() {
    return Stream<List<CatalogRecord>>.multi((controller) {
      controller.add(_sortedCategories());
      final sub = _categoryChanges.stream.listen((_) {
        controller.add(_sortedCategories());
      });
      controller.onCancel = sub.cancel;
    });
  }

  @override
  Stream<List<CatalogRecord>> watchProducts() {
    return Stream<List<CatalogRecord>>.multi((controller) {
      controller.add(_sortedProducts());
      final sub = _productChanges.stream.listen((_) {
        controller.add(_sortedProducts());
      });
      controller.onCancel = sub.cancel;
    });
  }

  @override
  Stream<List<CatalogRecord>> watchPatternSteps(String productId) {
    return Stream<List<CatalogRecord>>.multi((controller) {
      controller.add(_sortedSteps(productId));
      final sub = _stepChanges.stream
          .where((id) => id == productId)
          .listen((_) => controller.add(_sortedSteps(productId)));
      controller.onCancel = sub.cancel;
    });
  }

  @override
  Future<List<CatalogRecord>> getPatternSteps(String productId) async =>
      _sortedSteps(productId);

  @override
  Future<void> createProductWithSteps({
    required String productId,
    required Map<String, dynamic> productData,
    required List<Map<String, dynamic>> stepsData,
  }) async {
    products[productId] = Map<String, dynamic>.from(productData);
    final stepMap = <String, Map<String, dynamic>>{};
    for (var i = 0; i < stepsData.length; i++) {
      stepMap['step_${i + 1}'] = Map<String, dynamic>.from(stepsData[i]);
    }
    stepsByProduct[productId] = stepMap;
    _productChanges.add(null);
    _stepChanges.add(productId);
  }

  @override
  Future<void> updateProductWithSteps({
    required String productId,
    required Map<String, dynamic> productData,
    required List<Map<String, dynamic>> stepsData,
  }) async {
    final existing = products[productId] ?? <String, dynamic>{};
    products[productId] = {...existing, ...productData};
    final stepMap = <String, Map<String, dynamic>>{};
    for (var i = 0; i < stepsData.length; i++) {
      stepMap['step_${i + 1}'] = Map<String, dynamic>.from(stepsData[i]);
    }
    stepsByProduct[productId] = stepMap;
    _productChanges.add(null);
    _stepChanges.add(productId);
  }

  @override
  Future<void> updateProductFields(
    String productId,
    Map<String, dynamic> data,
  ) async {
    products[productId]?.addAll(data);
    _productChanges.add(null);
  }

  @override
  Future<void> deleteProductAndSteps(String productId) async {
    products.remove(productId);
    stepsByProduct.remove(productId);
    _productChanges.add(null);
    _stepChanges.add(productId);
  }

  @override
  Future<bool> hasAnyCategories() async => categories.isNotEmpty;

  @override
  Future<bool> hasAnyProducts() async => products.isNotEmpty;

  @override
  Future<void> seedCatalog({
    required Map<String, Map<String, dynamic>> categories,
    required Map<String, Map<String, dynamic>> products,
    required Map<String, List<Map<String, dynamic>>> stepsByProduct,
  }) async {
    for (final entry in categories.entries) {
      this.categories.putIfAbsent(entry.key, () => Map.from(entry.value));
    }
    for (final entry in products.entries) {
      this.products.putIfAbsent(entry.key, () => Map.from(entry.value));
      final steps = stepsByProduct[entry.key] ?? const [];
      if (!this.stepsByProduct.containsKey(entry.key) && steps.isNotEmpty) {
        final stepMap = <String, Map<String, dynamic>>{};
        for (var i = 0; i < steps.length; i++) {
          stepMap['step_${i + 1}'] = Map.from(steps[i]);
        }
        this.stepsByProduct[entry.key] = stepMap;
      }
    }
    _categoryChanges.add(null);
    _productChanges.add(null);
  }
}

void main() {
  group('LocalImageGallery & CatalogService CRUD', () {
    test('seedInitialCatalogIfNeeded migrates local asset paths once without duplicates',
        () async {
      final store = InMemoryCatalogStore();
      final service = CatalogService(
        store: store,
        useServerTimestamps: false,
      );

      await service.seedInitialCatalogIfNeeded();
      final countAfterFirstSeed = store.products.length;
      expect(store.categories.length, 4);
      expect(countAfterFirstSeed, 7); // 4 products + 3 patterns
      expect(store.stepsByProduct['pat_1']?.length, 12);
      expect(
        store.products['prod_1']?['imagePath'],
        'assets/images/products/berry_bunny.jpg',
      );
      expect(
        store.products['pat_1']?['imagePath'],
        'assets/images/patterns/amigurumi_bunny.jpg',
      );
      expect(
        store.categories['cat_amigurumi']?['imagePath'],
        'assets/images/categories/amigurumi.jpg',
      );

      // Calling again should not create duplicates
      await service.seedInitialCatalogIfNeeded();
      expect(store.products.length, countAfterFirstSeed);
    });

    test(
        'create, update, and delete listing saves local asset paths and steps in Firestore',
        () async {
      final store = InMemoryCatalogStore();
      final service = CatalogService(
        store: store,
        useServerTimestamps: false,
      );

      final listingId = await service.createListing(
        vendorId: 'vendor-1',
        maker: 'Sage Studio',
        listing: const CatalogListing(
          id: '',
          vendorId: 'vendor-1',
          maker: 'Sage Studio',
          title: 'Crochet Rose Bouquet',
          price: 1800,
          imagePath: 'assets/images/patterns/amigurumi_bunny.jpg',
          imageUrls: ['assets/images/patterns/amigurumi_bunny.jpg'],
          category: 'Amigurumi',
          isPattern: true,
          instructions: 'Use 3.5mm hook with cotton yarn.',
        ),
        steps: const [
          PatternStepModel(
            stepNumber: 1,
            instruction: 'Rnd 1: Chain 20.',
            craftingTip: 'Keep chain loose.',
          ),
          PatternStepModel(
            stepNumber: 2,
            instruction: 'Rnd 2: Work petals.',
            craftingTip: 'Roll tightly and stitch base.',
          ),
        ],
      );

      expect(store.products[listingId]?['title'], 'Crochet Rose Bouquet');
      expect(
        store.products[listingId]?['imagePath'],
        'assets/images/patterns/amigurumi_bunny.jpg',
      );
      expect(store.stepsByProduct[listingId]?.length, 2);

      final existing = CatalogListing.fromMap(
        store.products[listingId]!,
        id: listingId,
      );

      // Update with a different local asset image
      await service.updateListing(
        vendorId: 'vendor-1',
        existingListing: existing,
        updatedListing: existing.copyWith(
          title: 'Crochet Rose Bouquet Deluxe',
          price: 2200,
          imagePath: 'assets/images/patterns/ripple_blanket.jpg',
          imageUrls: const ['assets/images/patterns/ripple_blanket.jpg'],
        ),
        steps: const [
          PatternStepModel(
            stepNumber: 1,
            instruction: 'Rnd 1: Chain 24.',
            craftingTip: 'Keep chain even.',
          ),
        ],
      );

      expect(
        store.products[listingId]?['imagePath'],
        'assets/images/patterns/ripple_blanket.jpg',
      );
      expect(
        store.products[listingId]?['title'],
        'Crochet Rose Bouquet Deluxe',
      );
      expect(store.stepsByProduct[listingId]?.length, 1);

      // Delete listing and verify Firestore document + steps cleanup
      final updatedModel = CatalogListing.fromMap(
        store.products[listingId]!,
        id: listingId,
      );
      await service.deleteListing(
        vendorId: 'vendor-1',
        listing: updatedModel,
      );

      expect(store.products.containsKey(listingId), isFalse);
      expect(store.stepsByProduct.containsKey(listingId), isFalse);
    });

    test('CatalogService rejects empty or non-local image paths', () async {
      final store = InMemoryCatalogStore();
      final service = CatalogService(
        store: store,
        useServerTimestamps: false,
      );

      await expectLater(
        service.createListing(
          vendorId: 'vendor-1',
          maker: 'Sage Studio',
          listing: const CatalogListing(
            id: '',
            vendorId: 'vendor-1',
            maker: 'Sage Studio',
            title: 'No Image Item',
            price: 1000,
            imagePath: '',
            category: 'Amigurumi',
          ),
        ),
        throwsA(isA<CatalogException>()),
      );

      await expectLater(
        service.createListing(
          vendorId: 'vendor-1',
          maker: 'Sage Studio',
          listing: const CatalogListing(
            id: '',
            vendorId: 'vendor-1',
            maker: 'Sage Studio',
            title: 'External URL Item',
            price: 1000,
            imagePath: 'https://example.com/photo.jpg',
            imageUrls: ['https://example.com/photo.jpg'],
            category: 'Amigurumi',
          ),
        ),
        throwsA(isA<CatalogException>()),
      );

      expect(
        LocalImageGallery.categoryImageFor('Bags'),
        'assets/images/categories/bags.jpg',
      );
    });
  });

  group('Phase 2 UI Screens Integration', () {
    testWidgets(
        'CustomerHomeScreen, PatternLibraryScreen, and PatternDetailScreen display Firestore data dynamically',
        (WidgetTester tester) async {
      final store = InMemoryCatalogStore();
      final service = CatalogService(
        store: store,
        useServerTimestamps: false,
      );
      await service.seedInitialCatalogIfNeeded();

      await tester.pumpWidget(
        MaterialApp(
          home: CustomerHomeScreen(
            userName: 'Ayesha',
            catalogService: service,
            onProductTap: (_) {},
            onNotificationsTap: () {},
            onExploreBannerTap: () {},
            onSeeAllTrendingTap: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Berry Bunny'), findsOneWidget);
      expect(find.text('Granny Cardigan'), findsOneWidget);

      // Filter by category
      await tester.tap(find.widgetWithText(ChoiceChip, 'Wearables'));
      await tester.pumpAndSettle();
      expect(find.text('Granny Cardigan'), findsOneWidget);
      expect(find.text('Berry Bunny'), findsNothing);

      // PatternLibraryScreen
      await tester.pumpWidget(
        MaterialApp(
          home: PatternLibraryScreen(
            catalogService: service,
            onPatternSelect: (_) {},
            onNotificationTap: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Amigurumi Bunny'), findsOneWidget);

      // PatternDetailScreen reading Firestore steps
      final pat1 = CatalogListing.fromMap(store.products['pat_1']!, id: 'pat_1')
          .toProductItem();
      await tester.pumpWidget(
        MaterialApp(
          home: PatternDetailScreen(
            product: pat1,
            catalogService: service,
            onBack: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Pattern step 1/12'), findsOneWidget);
      expect(find.text('Rnd 1: Magic ring, 6 sc. (6)'), findsOneWidget);
      final nextBtn = find.text('Next step');
      await tester.ensureVisible(nextBtn);
      await tester.tap(nextBtn);
      await tester.pumpAndSettle();
      expect(find.text('Pattern step 2/12'), findsOneWidget);
    });

    testWidgets(
        'VendorListingsScreen & NewListingScreen support local gallery selection, edit, and confirmed delete',
        (WidgetTester tester) async {
      final store = InMemoryCatalogStore();
      final service = CatalogService(
        store: store,
        useServerTimestamps: false,
      );
      await service.seedInitialCatalogIfNeeded();

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => VendorListingsScreen(
              vendorId: 'vend-1',
              studioName: 'Hina Crafts',
              catalogService: service,
              onBack: () {},
              onNewListingTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (ctx) => NewListingScreen(
                      vendorId: 'vend-1',
                      studioName: 'Hina Crafts',
                      catalogService: service,
                      onBack: () => Navigator.pop(ctx),
                      onPublish: () => Navigator.pop(ctx),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No listings published yet'), findsOneWidget);

      // Create new listing with local gallery selection
      await tester.tap(find.text('+ Create New Listing'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Gallery'));
      await tester.pumpAndSettle();

      expect(find.text('Select Local Image'), findsOneWidget);
      await tester.tap(find.text('Cozy Throw'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      expect(find.text('1 selected'), findsOneWidget);

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Daisy Coaster Set');
      await tester.enterText(fields.at(1), '1500');

      final publishBtn = find.widgetWithText(ElevatedButton, 'Publish listing');
      await tester.ensureVisible(publishBtn);
      await tester.tap(publishBtn);
      await tester.pumpAndSettle();

      expect(find.text('Daisy Coaster Set'), findsOneWidget);
      final createdDoc = store.products.values.firstWhere(
        (p) => p['title'] == 'Daisy Coaster Set',
      );
      expect(
        createdDoc['imagePath'],
        'assets/images/products/cozy_throw.jpg',
      );

      // Edit listing, verify preselected image, replace image from gallery
      await tester.tap(find.byIcon(Icons.edit_outlined).first);
      await tester.pumpAndSettle();

      expect(find.text('Edit listing'), findsOneWidget);
      expect(find.text('1 selected'), findsOneWidget);

      await tester.tap(find.text('Gallery'));
      await tester.pumpAndSettle();
      // Deselect Cozy Throw and select Granny Bag
      await tester.tap(find.text('Cozy Throw'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(GridView), const Offset(0, -250));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Granny Bag'));
      await tester.tap(find.text('Granny Bag'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      final editFields = find.byType(TextFormField);
      await tester.enterText(editFields.at(0), 'Daisy Coaster Set Updated');
      final updateBtn = find.widgetWithText(ElevatedButton, 'Update listing');
      await tester.ensureVisible(updateBtn);
      await tester.tap(updateBtn);
      await tester.pumpAndSettle();

      expect(find.text('Daisy Coaster Set Updated'), findsOneWidget);
      final updatedDoc = store.products.values.firstWhere(
        (p) => p['title'] == 'Daisy Coaster Set Updated',
      );
      expect(
        updatedDoc['imagePath'],
        'assets/images/products/granny_bag.jpg',
      );

      // Delete listing with confirmation dialog
      await tester.tap(find.byIcon(Icons.delete_outline).first);
      await tester.pumpAndSettle();
      expect(find.text('Delete Listing'), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(TextButton, 'Delete'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Daisy Coaster Set Updated'), findsNothing);
      expect(store.products.length, 7); // Only seeded items remain
    });
  });
}
