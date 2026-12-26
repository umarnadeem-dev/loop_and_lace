import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/app_models.dart';
import '../models/marketplace_models.dart';

class CartWishlistException implements Exception {
  final String message;
  final String? code;

  const CartWishlistException(this.message, {this.code});

  @override
  String toString() => message;
}

class FirestoreDocRecord {
  final String id;
  final Map<String, dynamic> data;

  const FirestoreDocRecord({required this.id, required this.data});
}

abstract class CartWishlistStore {
  bool get isAvailable;

  Stream<List<FirestoreDocRecord>> watchFavorites(String uid);
  Future<bool> hasFavorite(String uid, String productId);
  Future<void> setFavorite(String uid, String productId, Map<String, dynamic> data);
  Future<void> removeFavorite(String uid, String productId);

  Stream<List<FirestoreDocRecord>> watchCart(String uid);
  Future<Map<String, dynamic>?> getCartItem(String uid, String cartItemId);
  Future<void> setCartItem(String uid, String cartItemId, Map<String, dynamic> data);
  Future<void> updateCartQuantity(
    String uid,
    String cartItemId,
    int quantity,
    dynamic updatedAt,
  );
  Future<void> removeCartItem(String uid, String cartItemId);
  Future<void> clearCart(String uid);

  Future<int?> getPatternProgress(String uid, String productId);
  Future<void> setPatternProgress(
    String uid,
    String productId,
    Map<String, dynamic> data,
  );
}

class FirestoreCartWishlistStore implements CartWishlistStore {
  FirestoreCartWishlistStore({FirebaseFirestore? firestore})
      : _injectedFirestore = firestore;

  final FirebaseFirestore? _injectedFirestore;

  @override
  bool get isAvailable =>
      _injectedFirestore != null || Firebase.apps.isNotEmpty;

  FirebaseFirestore get _db =>
      _injectedFirestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _favoritesRef(String uid) =>
      _db.collection('users').doc(uid).collection('favorites');

  CollectionReference<Map<String, dynamic>> _cartRef(String uid) =>
      _db.collection('users').doc(uid).collection('cart');

  DocumentReference<Map<String, dynamic>> _progressRef(
    String uid,
    String productId,
  ) =>
      _db
          .collection('users')
          .doc(uid)
          .collection('pattern_progress')
          .doc(productId);

  @override
  Stream<List<FirestoreDocRecord>> watchFavorites(String uid) {
    return _favoritesRef(uid).snapshots().map(
          (snap) => snap.docs
              .map((d) => FirestoreDocRecord(id: d.id, data: d.data()))
              .toList(),
        );
  }

  @override
  Future<bool> hasFavorite(String uid, String productId) async {
    final snap = await _favoritesRef(uid).doc(productId).get();
    return snap.exists;
  }

  @override
  Future<void> setFavorite(
    String uid,
    String productId,
    Map<String, dynamic> data,
  ) {
    return _favoritesRef(uid).doc(productId).set(data);
  }

  @override
  Future<void> removeFavorite(String uid, String productId) {
    return _favoritesRef(uid).doc(productId).delete();
  }

  @override
  Stream<List<FirestoreDocRecord>> watchCart(String uid) {
    return _cartRef(uid).snapshots().map(
          (snap) => snap.docs
              .map((d) => FirestoreDocRecord(id: d.id, data: d.data()))
              .toList(),
        );
  }

  @override
  Future<Map<String, dynamic>?> getCartItem(
    String uid,
    String cartItemId,
  ) async {
    final snap = await _cartRef(uid).doc(cartItemId).get();
    return snap.data();
  }

  @override
  Future<void> setCartItem(
    String uid,
    String cartItemId,
    Map<String, dynamic> data,
  ) {
    return _cartRef(uid).doc(cartItemId).set(data);
  }

  @override
  Future<void> updateCartQuantity(
    String uid,
    String cartItemId,
    int quantity,
    dynamic updatedAt,
  ) {
    return _cartRef(uid).doc(cartItemId).update({
      'quantity': quantity,
      'updatedAt': updatedAt,
    });
  }

  @override
  Future<void> removeCartItem(String uid, String cartItemId) {
    return _cartRef(uid).doc(cartItemId).delete();
  }

  @override
  Future<void> clearCart(String uid) async {
    final snap = await _cartRef(uid).get();
    if (snap.docs.isEmpty) return;
    final batch = _db.batch();
    for (final doc in snap.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }

  @override
  Future<int?> getPatternProgress(String uid, String productId) async {
    final snap = await _progressRef(uid, productId).get();
    return (snap.data()?['currentStep'] as num?)?.toInt();
  }

  @override
  Future<void> setPatternProgress(
    String uid,
    String productId,
    Map<String, dynamic> data,
  ) {
    return _progressRef(uid, productId).set(data, SetOptions(merge: true));
  }
}

/// Manages Favorites/Wishlist, Shopping Cart, and Pattern Reading Progress
/// in Cloud Firestore under `users/{uid}/...`.
class CartWishlistService {
  CartWishlistService({
    CartWishlistStore? store,
    bool? useServerTimestamps,
  })  : _store = store ?? FirestoreCartWishlistStore(),
        _useServerTimestamps = useServerTimestamps ?? (store == null);

  static final CartWishlistService instance = CartWishlistService();

  final CartWishlistStore _store;
  final bool _useServerTimestamps;

  bool get isAvailable => _store.isAvailable;

  dynamic _nowTs() => _useServerTimestamps
      ? FieldValue.serverTimestamp()
      : DateTime.now().toIso8601String();

  // ---------------- Favorites / Wishlist ----------------

  Stream<List<ProductItem>> watchWishlist(String uid) {
    if (!isAvailable || uid.trim().isEmpty) {
      return Stream<List<ProductItem>>.value(const []);
    }
    return _store.watchFavorites(uid).map((records) {
      return records.map((r) {
        final m = r.data;
        return ProductItem(
          id: (m['productId'] as String?) ?? r.id,
          vendorId: (m['vendorId'] as String?) ?? '',
          title: (m['title'] as String?) ?? '',
          maker: (m['maker'] as String?) ?? 'Loop & Lace Studio',
          price: (m['price'] as num?)?.toInt() ?? 0,
          rating: (m['rating'] as num?)?.toDouble() ?? 5.0,
          reviewsCount: (m['reviewsCount'] as num?)?.toInt() ?? 0,
          imagePath: (m['imagePath'] as String?) ?? '',
          category: (m['category'] as String?) ?? 'Amigurumi',
          hookSize: (m['hookSize'] as String?) ?? '3.5 mm',
          yarnType: (m['yarnType'] as String?) ?? 'Cotton DK',
          difficulty: (m['difficulty'] as String?) ?? 'Beginner',
          isPattern: m['isPattern'] == true,
          isFavorite: true,
        );
      }).toList();
    });
  }

  Stream<Set<String>> watchFavoriteIds(String uid) {
    return watchWishlist(uid).map((items) => items.map((i) => i.id).toSet());
  }

  Future<bool> toggleFavorite({
    required String uid,
    required ProductItem product,
  }) async {
    _ensureUid(uid);
    try {
      final exists = await _store.hasFavorite(uid, product.id);
      if (exists) {
        await _store.removeFavorite(uid, product.id);
        return false;
      }
      await _store.setFavorite(uid, product.id, {
        'productId': product.id,
        'vendorId': product.vendorId,
        'title': product.title,
        'maker': product.maker,
        'price': product.price,
        'rating': product.rating,
        'reviewsCount': product.reviewsCount,
        'imagePath': product.imagePath,
        'category': product.category,
        'hookSize': product.hookSize,
        'yarnType': product.yarnType,
        'difficulty': product.difficulty,
        'isPattern': product.isPattern,
        'createdAt': _nowTs(),
      });
      return true;
    } on FirebaseException catch (e) {
      throw CartWishlistException(
        e.message ?? 'Unable to update wishlist.',
        code: e.code,
      );
    }
  }

  Future<void> removeFromWishlist({
    required String uid,
    required String productId,
  }) async {
    _ensureUid(uid);
    try {
      await _store.removeFavorite(uid, productId);
    } on FirebaseException catch (e) {
      throw CartWishlistException(
        e.message ?? 'Unable to remove item from wishlist.',
        code: e.code,
      );
    }
  }

  // ---------------- Shopping Cart ----------------

  Stream<List<CartEntry>> watchCart(String uid) {
    if (!isAvailable || uid.trim().isEmpty) {
      return Stream<List<CartEntry>>.value(const []);
    }
    return _store.watchCart(uid).map((records) {
      final entries = records
          .map((r) => CartEntry.fromMap(r.data, id: r.id))
          .toList();
      entries.sort((a, b) {
        final aTime = a.createdAt;
        final bTime = b.createdAt;
        if (aTime == null && bTime == null) return 0;
        if (aTime == null) return -1;
        if (bTime == null) return 1;
        return aTime.compareTo(bTime);
      });
      return entries;
    });
  }

  Future<void> addToCart({
    required String uid,
    required ProductItem product,
    String selectedColor = 'Blush Pink',
    int quantity = 1,
  }) async {
    _ensureUid(uid);
    final cartId = CartEntry.buildCartId(product.id, selectedColor);
    try {
      final existing = await _store.getCartItem(uid, cartId);
      if (existing != null) {
        final currentQty = (existing['quantity'] as num?)?.toInt() ?? 1;
        await _store.updateCartQuantity(
          uid,
          cartId,
          (currentQty + quantity).clamp(1, 99),
          _nowTs(),
        );
      } else {
        final entry = CartEntry(
          id: cartId,
          productId: product.id,
          vendorId: product.vendorId,
          title: product.title,
          maker: product.maker,
          price: product.price,
          imagePath: product.imagePath,
          category: product.category,
          isPattern: product.isPattern,
          selectedColor: selectedColor,
          quantity: quantity.clamp(1, 99),
        );
        await _store.setCartItem(
          uid,
          cartId,
          entry.toCreateMap(useServerTimestamp: _useServerTimestamps),
        );
      }
    } on FirebaseException catch (e) {
      throw CartWishlistException(
        e.message ?? 'Unable to add item to cart.',
        code: e.code,
      );
    }
  }

  Future<void> updateCartQuantity({
    required String uid,
    required String cartItemId,
    required int quantity,
  }) async {
    _ensureUid(uid);
    try {
      if (quantity <= 0) {
        await _store.removeCartItem(uid, cartItemId);
      } else {
        await _store.updateCartQuantity(
          uid,
          cartItemId,
          quantity.clamp(1, 99),
          _nowTs(),
        );
      }
    } on FirebaseException catch (e) {
      throw CartWishlistException(
        e.message ?? 'Unable to update cart quantity.',
        code: e.code,
      );
    }
  }

  Future<void> removeCartItem({
    required String uid,
    required String cartItemId,
  }) async {
    _ensureUid(uid);
    try {
      await _store.removeCartItem(uid, cartItemId);
    } on FirebaseException catch (e) {
      throw CartWishlistException(
        e.message ?? 'Unable to remove item from cart.',
        code: e.code,
      );
    }
  }

  Future<void> clearCart(String uid) async {
    if (!isAvailable || uid.trim().isEmpty) return;
    await _store.clearCart(uid);
  }

  // ---------------- Pattern Reading Progress ----------------

  Future<int?> getPatternProgress({
    required String uid,
    required String productId,
  }) async {
    if (!isAvailable || uid.trim().isEmpty || productId.trim().isEmpty) {
      return null;
    }
    try {
      return await _store.getPatternProgress(uid, productId);
    } catch (_) {
      return null;
    }
  }

  Future<void> savePatternProgress({
    required String uid,
    required String productId,
    required int currentStep,
    required int totalSteps,
  }) async {
    if (!isAvailable || uid.trim().isEmpty || productId.trim().isEmpty) {
      return;
    }
    try {
      await _store.setPatternProgress(uid, productId, {
        'productId': productId,
        'currentStep': currentStep,
        'totalSteps': totalSteps,
        'updatedAt': _nowTs(),
      });
    } catch (_) {
      // Progress persistence failure should not block reading steps.
    }
  }

  void _ensureUid(String uid) {
    if (!isAvailable) {
      throw const CartWishlistException(
        'Database is not configured yet.',
        code: 'not-configured',
      );
    }
    if (uid.trim().isEmpty) {
      throw const CartWishlistException(
        'Please sign in to save items.',
        code: 'unauthenticated',
      );
    }
  }
}
