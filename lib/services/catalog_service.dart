import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../data/mock_data.dart';
import '../models/catalog_models.dart';
import '../utils/image_source.dart';

/// User-friendly exception for Firestore catalog/product/pattern errors.
class CatalogException implements Exception {
  final String message;
  final String? code;

  const CatalogException(this.message, {this.code});

  @override
  String toString() => message;
}

class CatalogRecord {
  final String id;
  final Map<String, dynamic> data;

  const CatalogRecord({required this.id, required this.data});
}

/// Storage abstraction so `CatalogService` stays decoupled from UI and
/// unit-testable without live Firestore calls.
abstract class CatalogStore {
  bool get isAvailable;

  String allocateProductId();
  Stream<List<CatalogRecord>> watchCategories();
  Stream<List<CatalogRecord>> watchProducts();
  Stream<List<CatalogRecord>> watchPatternSteps(String productId);
  Future<List<CatalogRecord>> getPatternSteps(String productId);

  Future<void> createProductWithSteps({
    required String productId,
    required Map<String, dynamic> productData,
    required List<Map<String, dynamic>> stepsData,
  });

  Future<void> updateProductWithSteps({
    required String productId,
    required Map<String, dynamic> productData,
    required List<Map<String, dynamic>> stepsData,
  });

  Future<void> updateProductFields(
    String productId,
    Map<String, dynamic> data,
  );

  Future<void> deleteProductAndSteps(String productId);

  Future<bool> hasAnyProducts();
  Future<bool> hasAnyCategories();
  Future<void> seedCatalog({
    required Map<String, Map<String, dynamic>> categories,
    required Map<String, Map<String, dynamic>> products,
    required Map<String, List<Map<String, dynamic>>> stepsByProduct,
  });
}

class FirestoreCatalogStore implements CatalogStore {
  FirestoreCatalogStore({FirebaseFirestore? firestore})
      : _injectedFirestore = firestore;

  final FirebaseFirestore? _injectedFirestore;

  @override
  bool get isAvailable =>
      _injectedFirestore != null || Firebase.apps.isNotEmpty;

  FirebaseFirestore get _db =>
      _injectedFirestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _categoriesRef =>
      _db.collection('categories');

  CollectionReference<Map<String, dynamic>> get _productsRef =>
      _db.collection('products');

  CollectionReference<Map<String, dynamic>> _stepsRef(String productId) =>
      _productsRef.doc(productId).collection('steps');

  @override
  String allocateProductId() => _productsRef.doc().id;

  @override
  Stream<List<CatalogRecord>> watchCategories() {
    return _categoriesRef.orderBy('order').snapshots().map(
          (snap) => snap.docs
              .map((doc) => CatalogRecord(id: doc.id, data: doc.data()))
              .toList(),
        );
  }

  @override
  Stream<List<CatalogRecord>> watchProducts() {
    return _productsRef
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => CatalogRecord(id: doc.id, data: doc.data()))
              .toList(),
        );
  }

  @override
  Stream<List<CatalogRecord>> watchPatternSteps(String productId) {
    return _stepsRef(productId)
        .orderBy('stepNumber')
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => CatalogRecord(id: doc.id, data: doc.data()))
              .toList(),
        );
  }

  @override
  Future<List<CatalogRecord>> getPatternSteps(String productId) async {
    final snap = await _stepsRef(productId).orderBy('stepNumber').get();
    return snap.docs
        .map((doc) => CatalogRecord(id: doc.id, data: doc.data()))
        .toList();
  }

  @override
  Future<void> createProductWithSteps({
    required String productId,
    required Map<String, dynamic> productData,
    required List<Map<String, dynamic>> stepsData,
  }) async {
    final batch = _db.batch();
    batch.set(_productsRef.doc(productId), productData);
    for (var i = 0; i < stepsData.length; i++) {
      final stepRef = _stepsRef(productId).doc('step_${i + 1}');
      batch.set(stepRef, stepsData[i]);
    }
    await batch.commit();
  }

  @override
  Future<void> updateProductWithSteps({
    required String productId,
    required Map<String, dynamic> productData,
    required List<Map<String, dynamic>> stepsData,
  }) async {
    final existingSteps = await _stepsRef(productId).get();
    final batch = _db.batch();
    batch.update(_productsRef.doc(productId), productData);

    for (final doc in existingSteps.docs) {
      batch.delete(doc.reference);
    }
    for (var i = 0; i < stepsData.length; i++) {
      final stepRef = _stepsRef(productId).doc('step_${i + 1}');
      batch.set(stepRef, stepsData[i]);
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
  Future<void> deleteProductAndSteps(String productId) async {
    final existingSteps = await _stepsRef(productId).get();
    final batch = _db.batch();
    for (final doc in existingSteps.docs) {
      batch.delete(doc.reference);
    }
    batch.delete(_productsRef.doc(productId));
    await batch.commit();
  }

  @override
  Future<bool> hasAnyProducts() async {
    final snap = await _productsRef.limit(1).get();
    return snap.docs.isNotEmpty;
  }

  @override
  Future<bool> hasAnyCategories() async {
    final snap = await _categoriesRef.limit(1).get();
    return snap.docs.isNotEmpty;
  }

  @override
  Future<void> seedCatalog({
    required Map<String, Map<String, dynamic>> categories,
    required Map<String, Map<String, dynamic>> products,
    required Map<String, List<Map<String, dynamic>>> stepsByProduct,
  }) async {
    final batch = _db.batch();

    for (final entry in categories.entries) {
      final ref = _categoriesRef.doc(entry.key);
      final snap = await ref.get();
      if (!snap.exists) {
        batch.set(ref, entry.value);
      }
    }

    for (final entry in products.entries) {
      final ref = _productsRef.doc(entry.key);
      final snap = await ref.get();
      if (!snap.exists) {
        batch.set(ref, entry.value);
        final steps = stepsByProduct[entry.key] ?? const [];
        for (var i = 0; i < steps.length; i++) {
          batch.set(_stepsRef(entry.key).doc('step_${i + 1}'), steps[i]);
        }
      }
    }

    await batch.commit();
  }
}

/// Manages Products, Categories, Crochet Patterns, and Pattern Steps in Firestore
/// using bundled gallery images or photos uploaded from the user's device.
class CatalogService {
  CatalogService({
    CatalogStore? store,
    bool? useServerTimestamps,
  })  : _store = store ?? FirestoreCatalogStore(),
        _useServerTimestamps = useServerTimestamps ?? (store == null);

  static final CatalogService instance = CatalogService();

  final CatalogStore _store;
  final bool _useServerTimestamps;
  Future<void>? _seedFuture;

  bool get isAvailable => _store.isAvailable;

  Stream<List<CategoryItem>> watchCategories() {
    if (!isAvailable) {
      return Stream<List<CategoryItem>>.value(const [
        CategoryItem(
          id: 'cat_amigurumi',
          name: 'Amigurumi',
          imagePath: 'assets/images/categories/amigurumi.jpg',
          order: 1,
        ),
        CategoryItem(
          id: 'cat_wearables',
          name: 'Wearables',
          imagePath: 'assets/images/categories/wearables.jpg',
          order: 2,
        ),
        CategoryItem(
          id: 'cat_blankets',
          name: 'Blankets',
          imagePath: 'assets/images/categories/blankets.jpg',
          order: 3,
        ),
        CategoryItem(
          id: 'cat_bags',
          name: 'Bags',
          imagePath: 'assets/images/categories/bags.jpg',
          order: 4,
        ),
      ]);
    }
    return _store.watchCategories().map(
          (records) => records
              .map((r) => CategoryItem.fromMap(r.data, id: r.id))
              .where((c) => c.name.isNotEmpty)
              .toList(),
        );
  }

  Stream<List<CatalogListing>> watchListings({
    bool? isPattern,
    String? vendorId,
    bool includeHidden = false,
  }) {
    if (!isAvailable) {
      return Stream<List<CatalogListing>>.value(const []);
    }
    return _store.watchProducts().map((records) {
      final items = records
          .map((r) => CatalogListing.fromMap(r.data, id: r.id))
          .where((item) => includeHidden || item.isVisible)
          .where((item) => isPattern == null || item.isPattern == isPattern)
          .where((item) =>
              vendorId == null ||
              vendorId.isEmpty ||
              item.vendorId == vendorId)
          .toList();

      items.sort((a, b) {
        final aTime = a.createdAt;
        final bTime = b.createdAt;
        if (aTime == null && bTime == null) return 0;
        if (aTime == null) return -1;
        if (bTime == null) return 1;
        return bTime.compareTo(aTime);
      });
      return items;
    });
  }

  Stream<List<PatternStepModel>> watchPatternSteps(String productId) {
    if (!isAvailable || productId.trim().isEmpty) {
      return Stream<List<PatternStepModel>>.value(const []);
    }
    return _store.watchPatternSteps(productId).map((records) {
      final steps = records
          .map((r) => PatternStepModel.fromMap(r.data, id: r.id))
          .toList();
      steps.sort((a, b) => a.stepNumber.compareTo(b.stepNumber));
      return steps;
    });
  }

  Future<List<PatternStepModel>> getPatternSteps(String productId) async {
    if (!isAvailable || productId.trim().isEmpty) return const [];
    try {
      final records = await _store.getPatternSteps(productId);
      final steps = records
          .map((r) => PatternStepModel.fromMap(r.data, id: r.id))
          .toList();
      steps.sort((a, b) => a.stepNumber.compareTo(b.stepNumber));
      return steps;
    } on FirebaseException catch (e) {
      throw CatalogException(
        _mapFirestoreError(e, 'Unable to load pattern steps.'),
        code: e.code,
      );
    }
  }

  Future<String> createListing({
    required String vendorId,
    required String maker,
    required CatalogListing listing,
    List<PatternStepModel> steps = const [],
  }) async {
    _ensureConfigured(vendorId);
    _validateListing(listing);

    final listingId = _store.allocateProductId();

    try {
      final selectedPaths = _resolveImagePaths(listing);
      final primaryImage = selectedPaths.first;

      final normalizedListing = listing.copyWith(
        id: listingId,
        vendorId: vendorId,
        maker: maker.trim().isNotEmpty ? maker.trim() : listing.maker,
        imagePath: primaryImage,
        imageUrls: selectedPaths,
      );

      final normalizedSteps = _normalizeSteps(steps);

      await _store.createProductWithSteps(
        productId: listingId,
        productData: normalizedListing.toCreateMap(
          useServerTimestamp: _useServerTimestamps,
        ),
        stepsData: normalizedSteps
            .map((s) => s.toMap(
                  totalSteps: normalizedSteps.length,
                  useServerTimestamp: _useServerTimestamps,
                ))
            .toList(),
      );
      return listingId;
    } on CatalogException {
      rethrow;
    } on FirebaseException catch (e) {
      throw CatalogException(
        _mapFirestoreError(e, 'Unable to publish listing right now.'),
        code: e.code,
      );
    } catch (_) {
      throw const CatalogException(
        'Unable to publish listing right now. Please try again.',
      );
    }
  }

  /// Saves changes to a listing. [newVendorId] moves it to another studio and
  /// is only accepted by the security rules for admins.
  Future<void> updateListing({
    required String vendorId,
    required CatalogListing existingListing,
    required CatalogListing updatedListing,
    List<PatternStepModel> steps = const [],
    String? newVendorId,
  }) async {
    _ensureConfigured(vendorId);
    if (existingListing.id.trim().isEmpty) {
      throw const CatalogException(
        'Invalid listing identifier.',
        code: 'invalid-argument',
      );
    }
    _validateListing(updatedListing);

    try {
      final selectedPaths = _resolveImagePaths(updatedListing);
      final primaryImage = selectedPaths.first;

      final modelToSave = updatedListing.copyWith(
        id: existingListing.id,
        vendorId: newVendorId ?? existingListing.vendorId,
        imagePath: primaryImage,
        imageUrls: selectedPaths,
      );

      final normalizedSteps = _normalizeSteps(steps);

      await _store.updateProductWithSteps(
        productId: existingListing.id,
        productData: {
          ...modelToSave.toUpdateMap(
            useServerTimestamp: _useServerTimestamps,
          ),
          if (newVendorId != null && newVendorId != existingListing.vendorId)
            ...{'vendorId': newVendorId, 'vendorSuspended': false},
        },
        stepsData: normalizedSteps
            .map((s) => s.toMap(
                  totalSteps: normalizedSteps.length,
                  useServerTimestamp: _useServerTimestamps,
                ))
            .toList(),
      );
    } on CatalogException {
      rethrow;
    } on FirebaseException catch (e) {
      throw CatalogException(
        _mapFirestoreError(e, 'Unable to update listing right now.'),
        code: e.code,
      );
    } catch (_) {
      throw const CatalogException(
        'Unable to update listing right now. Please try again.',
      );
    }
  }

  /// Lets a vendor take a listing off sale, or put it back, without deleting.
  Future<void> setListingActive({
    required String vendorId,
    required CatalogListing listing,
    required bool isActive,
  }) async {
    _ensureConfigured(vendorId);
    if (isActive && listing.hiddenByAdmin) {
      throw const CatalogException(
        'An admin hid this listing. Please contact support to restore it.',
        code: 'permission-denied',
      );
    }
    try {
      await _store.updateProductFields(listing.id, {
        'isActive': isActive,
        'updatedAt': _useServerTimestamps
            ? FieldValue.serverTimestamp()
            : DateTime.now().toIso8601String(),
      });
    } on FirebaseException catch (e) {
      throw CatalogException(
        _mapFirestoreError(e, 'Unable to update listing visibility.'),
        code: e.code,
      );
    }
  }

  Future<void> deleteListing({
    required String vendorId,
    required CatalogListing listing,
  }) async {
    _ensureConfigured(vendorId);
    if (listing.id.trim().isEmpty) {
      throw const CatalogException(
        'Invalid listing identifier.',
        code: 'invalid-argument',
      );
    }

    try {
      await _store.deleteProductAndSteps(listing.id);
    } on FirebaseException catch (e) {
      throw CatalogException(
        _mapFirestoreError(e, 'Unable to delete listing right now.'),
        code: e.code,
      );
    } catch (_) {
      throw const CatalogException(
        'Unable to delete listing right now. Please try again.',
      );
    }
  }

  /// Migrates the initial sample categories, products, patterns, and steps into
  /// Firestore once without creating duplicates.
  Future<void> seedInitialCatalogIfNeeded() {
    return _seedFuture ??= _runSeedIfNeeded();
  }

  Future<void> _runSeedIfNeeded() async {
    if (!isAvailable) return;
    try {
      final hasProducts = await _store.hasAnyProducts();
      final hasCategories = await _store.hasAnyCategories();
      if (hasProducts && hasCategories) return;

      final categories = <String, Map<String, dynamic>>{
        'cat_amigurumi': const CategoryItem(
          id: 'cat_amigurumi',
          name: 'Amigurumi',
          imagePath: 'assets/images/categories/amigurumi.jpg',
          order: 1,
        ).toMap(useServerTimestamp: _useServerTimestamps),
        'cat_wearables': const CategoryItem(
          id: 'cat_wearables',
          name: 'Wearables',
          imagePath: 'assets/images/categories/wearables.jpg',
          order: 2,
        ).toMap(useServerTimestamp: _useServerTimestamps),
        'cat_blankets': const CategoryItem(
          id: 'cat_blankets',
          name: 'Blankets',
          imagePath: 'assets/images/categories/blankets.jpg',
          order: 3,
        ).toMap(useServerTimestamp: _useServerTimestamps),
        'cat_bags': const CategoryItem(
          id: 'cat_bags',
          name: 'Bags',
          imagePath: 'assets/images/categories/bags.jpg',
          order: 4,
        ).toMap(useServerTimestamp: _useServerTimestamps),
      };

      final products = <String, Map<String, dynamic>>{};
      final stepsByProduct = <String, List<Map<String, dynamic>>>{};

      final bunnyStepsData = MockData.bunnySteps
          .map((s) => PatternStepModel(
                stepNumber: s.stepNumber,
                instruction: s.instruction,
                craftingTip: s.craftingTip,
              ).toMap(
                totalSteps: MockData.bunnySteps.length,
                useServerTimestamp: _useServerTimestamps,
              ))
          .toList();

      for (final p in [...MockData.products, ...MockData.patterns]) {
        final listing = CatalogListing(
          id: p.id,
          vendorId: 'seed',
          maker: p.maker,
          title: p.title,
          price: p.price,
          rating: p.rating,
          reviewsCount: p.reviewsCount,
          imagePath: p.imagePath,
          imageUrls: [p.imagePath],
          category: p.category,
          hookSize: p.hookSize,
          yarnType: p.yarnType,
          difficulty: p.difficulty,
          makingTime: p.isPattern ? 'Instant PDF + Guide' : '3-5 days',
          instructions: p.isPattern
              ? 'Follow each round carefully and check your stitch count at the end of every row.'
              : 'Handcrafted to order with soft yarn. Includes starter stitch guide.',
          isPattern: p.isPattern,
          isActive: true,
          isFavorite: p.isFavorite,
        );
        products[p.id] = listing.toCreateMap(
          useServerTimestamp: _useServerTimestamps,
          isSeed: true,
        );

        if (p.id == 'prod_1' || p.id == 'pat_1') {
          stepsByProduct[p.id] = bunnyStepsData;
        } else if (p.isPattern) {
          final defaultSteps = [
            PatternStepModel(
              stepNumber: 1,
              instruction: 'Foundation: Chain required base stitches with ${p.hookSize} hook.',
              craftingTip: 'Keep your foundation chain relaxed so the edge does not curl.',
            ),
            PatternStepModel(
              stepNumber: 2,
              instruction: 'Body: Work main ${p.yarnType} stitch repeat evenly across rows.',
              craftingTip: 'Use stitch markers at row ends to keep edges crisp.',
            ),
            PatternStepModel(
              stepNumber: 3,
              instruction: 'Finishing: Weave in yarn tails and block gently.',
              craftingTip: 'Steam or wet-block lightly to let the crochet drape naturally.',
            ),
          ];
          stepsByProduct[p.id] = defaultSteps
              .map((s) => s.toMap(
                    totalSteps: defaultSteps.length,
                    useServerTimestamp: _useServerTimestamps,
                  ))
              .toList();
        }
      }

      await _store.seedCatalog(
        categories: categories,
        products: products,
        stepsByProduct: stepsByProduct,
      );
    } catch (_) {
      // Allow UI to continue cleanly if offline or unauthenticated.
      _seedFuture = null;
    }
  }

  List<PatternStepModel> _normalizeSteps(List<PatternStepModel> steps) {
    final nonEmpty = steps
        .where((s) => s.instruction.trim().isNotEmpty)
        .toList();
    return List.generate(
      nonEmpty.length,
      (i) => nonEmpty[i].copyWith(stepNumber: i + 1),
    );
  }

  void _ensureConfigured(String vendorId) {
    if (!isAvailable) {
      throw const CatalogException(
        'Database is not configured yet.',
        code: 'not-configured',
      );
    }
    if (vendorId.trim().isEmpty) {
      throw const CatalogException(
        'Please sign in with an approved vendor account.',
        code: 'unauthenticated',
      );
    }
  }

  List<String> _resolveImagePaths(CatalogListing listing) {
    final paths = <String>[
      ...listing.imageUrls.map((u) => u.trim()).where((u) => u.isNotEmpty),
      if (listing.imagePath.trim().isNotEmpty &&
          !listing.imageUrls.any((u) => u.trim() == listing.imagePath.trim()))
        listing.imagePath.trim(),
    ];
    return paths;
  }

  void _validateListing(CatalogListing listing) {
    if (listing.title.trim().length < 2) {
      throw const CatalogException(
        'Please enter a listing title (at least 2 characters).',
        code: 'invalid-argument',
      );
    }
    if (listing.category.trim().isEmpty) {
      throw const CatalogException(
        'Please select a category.',
        code: 'invalid-argument',
      );
    }
    if (listing.price < 0) {
      throw const CatalogException(
        'Price cannot be negative.',
        code: 'invalid-argument',
      );
    }
    final imagePaths = _resolveImagePaths(listing);
    if (imagePaths.isEmpty) {
      throw const CatalogException(
        'Please add at least one photo.',
        code: 'invalid-argument',
      );
    }
    for (final path in imagePaths) {
      if (!ImageSource.isValid(path)) {
        throw const CatalogException(
          'Please choose a gallery image or upload a photo from your device.',
          code: 'invalid-argument',
        );
      }
    }
  }

  static String _mapFirestoreError(FirebaseException e, String fallback) {
    switch (e.code) {
      case 'permission-denied':
        return 'Only approved vendors can create or modify their own listings.';
      case 'unavailable':
        return 'Database is temporarily unavailable. Please check your connection.';
      case 'not-found':
        return 'The requested listing could not be found.';
      default:
        return e.message?.isNotEmpty == true ? e.message! : fallback;
    }
  }
}
