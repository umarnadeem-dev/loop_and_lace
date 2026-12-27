import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loop_and_lace/models/app_models.dart';
import 'package:loop_and_lace/models/user_address.dart';
import 'package:loop_and_lace/screens/admin/admin_panel_screen.dart';
import 'package:loop_and_lace/screens/admin/vendor_management_screen.dart';
import 'package:loop_and_lace/screens/customer/cart_screen.dart';
import 'package:loop_and_lace/screens/customer/custom_orders_list_screen.dart';
import 'package:loop_and_lace/screens/vendor/vendor_orders_screen.dart';
import 'package:loop_and_lace/services/admin_service.dart';
import 'package:loop_and_lace/services/cart_wishlist_service.dart';
import 'package:loop_and_lace/services/engagement_service.dart';
import 'package:loop_and_lace/services/order_service.dart';
import 'package:loop_and_lace/utils/local_image_gallery.dart';
import 'package:loop_and_lace/utils/screen_catalog.dart';

class InMemoryCartWishlistStore implements CartWishlistStore {
  final Map<String, Map<String, Map<String, dynamic>>> favoritesByUid = {};
  final Map<String, Map<String, Map<String, dynamic>>> cartByUid = {};
  final Map<String, Map<String, int>> progressByUid = {};

  final _favChanges = StreamController<String>.broadcast();
  final _cartChanges = StreamController<String>.broadcast();

  @override
  bool get isAvailable => true;

  @override
  Stream<List<FirestoreDocRecord>> watchFavorites(String uid) {
    List<FirestoreDocRecord> snapshot() => (favoritesByUid[uid] ?? const {})
        .entries
        .map((e) => FirestoreDocRecord(id: e.key, data: Map.from(e.value)))
        .toList();

    return Stream<List<FirestoreDocRecord>>.multi((controller) {
      controller.add(snapshot());
      final sub = _favChanges.stream.listen((changedUid) {
        if (changedUid == uid) controller.add(snapshot());
      });
      controller.onCancel = sub.cancel;
    });
  }

  @override
  Future<bool> hasFavorite(String uid, String productId) async {
    return favoritesByUid[uid]?.containsKey(productId) ?? false;
  }

  @override
  Future<void> setFavorite(
    String uid,
    String productId,
    Map<String, dynamic> data,
  ) async {
    favoritesByUid.putIfAbsent(uid, () => {})[productId] = Map.from(data);
    _favChanges.add(uid);
  }

  @override
  Future<void> removeFavorite(String uid, String productId) async {
    favoritesByUid[uid]?.remove(productId);
    _favChanges.add(uid);
  }

  @override
  Stream<List<FirestoreDocRecord>> watchCart(String uid) {
    List<FirestoreDocRecord> snapshot() => (cartByUid[uid] ?? const {})
        .entries
        .map((e) => FirestoreDocRecord(id: e.key, data: Map.from(e.value)))
        .toList();

    return Stream<List<FirestoreDocRecord>>.multi((controller) {
      controller.add(snapshot());
      final sub = _cartChanges.stream.listen((changedUid) {
        if (changedUid == uid) controller.add(snapshot());
      });
      controller.onCancel = sub.cancel;
    });
  }

  @override
  Future<Map<String, dynamic>?> getCartItem(String uid, String cartItemId) async {
    final item = cartByUid[uid]?[cartItemId];
    return item == null ? null : Map.from(item);
  }

  @override
  Future<void> setCartItem(
    String uid,
    String cartItemId,
    Map<String, dynamic> data,
  ) async {
    cartByUid.putIfAbsent(uid, () => {})[cartItemId] = Map.from(data);
    _cartChanges.add(uid);
  }

  @override
  Future<void> updateCartQuantity(
    String uid,
    String cartItemId,
    int quantity,
    dynamic updatedAt,
  ) async {
    final existing = cartByUid[uid]?[cartItemId];
    if (existing != null) {
      existing['quantity'] = quantity;
      existing['updatedAt'] = updatedAt;
      _cartChanges.add(uid);
    }
  }

  @override
  Future<void> removeCartItem(String uid, String cartItemId) async {
    cartByUid[uid]?.remove(cartItemId);
    _cartChanges.add(uid);
  }

  @override
  Future<void> clearCart(String uid) async {
    cartByUid.remove(uid);
    _cartChanges.add(uid);
  }

  @override
  Future<int?> getPatternProgress(String uid, String productId) async {
    return progressByUid[uid]?[productId];
  }

  @override
  Future<void> setPatternProgress(
    String uid,
    String productId,
    Map<String, dynamic> data,
  ) async {
    progressByUid.putIfAbsent(uid, () => {})[productId] =
        (data['currentStep'] as num?)?.toInt() ?? 1;
  }
}

class InMemoryOrderStore implements OrderStore {
  InMemoryOrderStore({this.cartStore});

  final InMemoryCartWishlistStore? cartStore;
  final Map<String, Map<String, dynamic>> orders = {};
  final Map<String, Map<String, Map<String, dynamic>>> notificationsByUid = {};
  final _orderChanges = StreamController<void>.broadcast();
  int _counter = 0;

  @override
  bool get isAvailable => true;

  @override
  String allocateOrderId() {
    _counter++;
    return 'order-$_counter';
  }

  @override
  Future<void> createOrder({
    required String orderId,
    required Map<String, dynamic> data,
    required String customerUid,
    required bool clearCustomerCart,
  }) async {
    orders[orderId] = Map.from(data);
    if (clearCustomerCart && cartStore != null) {
      await cartStore!.clearCart(customerUid);
    }
    _orderChanges.add(null);
  }

  List<OrderRecordEntry> _entriesWhere(bool Function(Map<String, dynamic>) test) {
    return orders.entries
        .where((e) => test(e.value))
        .map((e) => OrderRecordEntry(id: e.key, data: Map.from(e.value)))
        .toList();
  }

  @override
  Stream<List<OrderRecordEntry>> watchCustomerOrders(String customerId) {
    return Stream<List<OrderRecordEntry>>.multi((controller) {
      controller.add(_entriesWhere((d) => d['customerId'] == customerId));
      final sub = _orderChanges.stream.listen((_) {
        controller.add(_entriesWhere((d) => d['customerId'] == customerId));
      });
      controller.onCancel = sub.cancel;
    });
  }

  @override
  Stream<List<OrderRecordEntry>> watchVendorOrders(String vendorId) {
    return Stream<List<OrderRecordEntry>>.multi((controller) {
      controller.add(
        _entriesWhere(
          (d) => ((d['vendorIds'] as List?) ?? const []).contains(vendorId),
        ),
      );
      final sub = _orderChanges.stream.listen((_) {
        controller.add(
          _entriesWhere(
            (d) => ((d['vendorIds'] as List?) ?? const []).contains(vendorId),
          ),
        );
      });
      controller.onCancel = sub.cancel;
    });
  }

  @override
  Stream<List<OrderRecordEntry>> watchAllOrders() {
    return Stream<List<OrderRecordEntry>>.multi((controller) {
      controller.add(_entriesWhere((_) => true));
      final sub = _orderChanges.stream.listen((_) {
        controller.add(_entriesWhere((_) => true));
      });
      controller.onCancel = sub.cancel;
    });
  }

  @override
  Future<void> updateOrderStatus(
    String orderId,
    String status,
    dynamic updatedAt,
  ) async {
    final existing = orders[orderId];
    if (existing != null) {
      existing['status'] = status;
      existing['updatedAt'] = updatedAt;
      _orderChanges.add(null);
    }
  }

  @override
  Future<void> createNotification(String uid, Map<String, dynamic> data) async {
    final id = 'notif-${(notificationsByUid[uid]?.length ?? 0) + 1}';
    notificationsByUid.putIfAbsent(uid, () => {})[id] = Map.from(data);
  }
}

class InMemoryEngagementStore implements EngagementStore {
  final Map<String, Map<String, dynamic>> customRequests = {};
  final Map<String, Map<String, dynamic>> reviews = {};
  final Map<String, Map<String, Map<String, dynamic>>> notificationsByUid = {};
  final List<Map<String, dynamic>> supportTickets = [];
  final Map<String, Map<String, dynamic>> vendors = {};

  final _customChanges = StreamController<void>.broadcast();
  final _reviewChanges = StreamController<void>.broadcast();
  final _notifChanges = StreamController<String>.broadcast();
  final _vendorChanges = StreamController<void>.broadcast();
  int _counter = 0;

  @override
  bool get isAvailable => true;

  @override
  Stream<List<EngagementRecord>> watchCustomerCustomRequests(
    String customerId,
  ) {
    List<EngagementRecord> snapshot() => customRequests.entries
        .where((e) => e.value['customerId'] == customerId)
        .map((e) => EngagementRecord(id: e.key, data: Map.from(e.value)))
        .toList();

    return Stream<List<EngagementRecord>>.multi((controller) {
      controller.add(snapshot());
      final sub = _customChanges.stream.listen((_) => controller.add(snapshot()));
      controller.onCancel = sub.cancel;
    });
  }

  @override
  Stream<List<EngagementRecord>> watchAllCustomRequests() {
    List<EngagementRecord> snapshot() => customRequests.entries
        .map((e) => EngagementRecord(id: e.key, data: Map.from(e.value)))
        .toList();

    return Stream<List<EngagementRecord>>.multi((controller) {
      controller.add(snapshot());
      final sub = _customChanges.stream.listen((_) => controller.add(snapshot()));
      controller.onCancel = sub.cancel;
    });
  }

  @override
  Future<String> createCustomRequest(Map<String, dynamic> data) async {
    _counter++;
    final id = 'req-$_counter';
    customRequests[id] = Map.from(data);
    _customChanges.add(null);
    return id;
  }

  @override
  Future<void> updateCustomRequest(
    String requestId,
    Map<String, dynamic> data,
  ) async {
    final existing = customRequests[requestId];
    if (existing != null) {
      existing.addAll(data);
      _customChanges.add(null);
    }
  }

  @override
  Stream<List<EngagementRecord>> watchReviews() {
    List<EngagementRecord> snapshot() => reviews.entries
        .map((e) => EngagementRecord(id: e.key, data: Map.from(e.value)))
        .toList();

    return Stream<List<EngagementRecord>>.multi((controller) {
      controller.add(snapshot());
      final sub = _reviewChanges.stream.listen((_) => controller.add(snapshot()));
      controller.onCancel = sub.cancel;
    });
  }

  @override
  Future<String> createReview(Map<String, dynamic> data) async {
    _counter++;
    final id = 'rev-$_counter';
    reviews[id] = Map.from(data);
    _reviewChanges.add(null);
    return id;
  }

  @override
  Stream<List<EngagementRecord>> watchNotifications(String uid) {
    List<EngagementRecord> snapshot() => (notificationsByUid[uid] ?? const {})
        .entries
        .map((e) => EngagementRecord(id: e.key, data: Map.from(e.value)))
        .toList();

    return Stream<List<EngagementRecord>>.multi((controller) {
      controller.add(snapshot());
      final sub = _notifChanges.stream.listen((target) {
        if (target == uid) controller.add(snapshot());
      });
      controller.onCancel = sub.cancel;
    });
  }

  @override
  Future<void> createNotification(String uid, Map<String, dynamic> data) async {
    _counter++;
    notificationsByUid.putIfAbsent(uid, () => {})['notif-$_counter'] =
        Map.from(data);
    _notifChanges.add(uid);
  }

  @override
  Future<void> markAllNotificationsRead(String uid, dynamic updatedAt) async {
    final map = notificationsByUid[uid];
    if (map == null) return;
    for (final entry in map.values) {
      entry['isRead'] = true;
      entry['updatedAt'] = updatedAt;
    }
    _notifChanges.add(uid);
  }

  @override
  Future<void> markNotificationRead(String uid, String notifId) async {
    final doc = notificationsByUid[uid]?[notifId];
    if (doc != null) {
      doc['isRead'] = true;
      _notifChanges.add(uid);
    }
  }

  @override
  Future<void> createSupportTicket(Map<String, dynamic> data) async {
    supportTickets.add(Map.from(data));
  }

  @override
  Stream<List<EngagementRecord>> watchSupportTickets(String uid) {
    return Stream.value([
      for (var i = 0; i < supportTickets.length; i++)
        if (supportTickets[i]['uid'] == uid)
          EngagementRecord(id: 'ticket-$i', data: supportTickets[i]),
    ]);
  }

  @override
  Future<Map<String, dynamic>?> getVendorById(String vendorId) async {
    return vendors[vendorId];
  }

  @override
  Stream<List<EngagementRecord>> watchActiveVendors() {
    List<EngagementRecord> snapshot() => vendors.entries
        .where((e) => e.value['status'] == 'Active')
        .map((e) => EngagementRecord(id: e.key, data: Map.from(e.value)))
        .toList();

    return Stream<List<EngagementRecord>>.multi((controller) {
      controller.add(snapshot());
      final sub = _vendorChanges.stream.listen((_) => controller.add(snapshot()));
      controller.onCancel = sub.cancel;
    });
  }
}

class InMemoryAdminStore implements AdminStore {
  final Map<String, Map<String, dynamic>> vendors = {};
  final Map<String, Map<String, dynamic>> users = {};
  final Map<String, Map<String, dynamic>> products = {};
  final Map<String, Map<String, dynamic>> orders = {};
  final Map<String, Map<String, dynamic>> categories = {};
  final List<Map<String, dynamic>> notifications = [];

  final _vendorChanges = StreamController<void>.broadcast();
  final _userChanges = StreamController<void>.broadcast();
  final _productChanges = StreamController<void>.broadcast();
  final _orderChanges = StreamController<void>.broadcast();
  final _categoryChanges = StreamController<void>.broadcast();

  @override
  bool get isAvailable => true;

  @override
  Stream<List<AdminDocRecord>> watchVendors() {
    List<AdminDocRecord> snapshot() => vendors.entries
        .map((e) => AdminDocRecord(id: e.key, data: Map.from(e.value)))
        .toList();

    return Stream<List<AdminDocRecord>>.multi((c) {
      c.add(snapshot());
      final sub = _vendorChanges.stream.listen((_) => c.add(snapshot()));
      c.onCancel = sub.cancel;
    });
  }

  @override
  Stream<List<AdminDocRecord>> watchUsers() {
    List<AdminDocRecord> snapshot() => users.entries
        .map((e) => AdminDocRecord(id: e.key, data: Map.from(e.value)))
        .toList();

    return Stream<List<AdminDocRecord>>.multi((c) {
      c.add(snapshot());
      final sub = _userChanges.stream.listen((_) => c.add(snapshot()));
      c.onCancel = sub.cancel;
    });
  }

  @override
  Stream<List<AdminDocRecord>> watchAllProducts() {
    List<AdminDocRecord> snapshot() => products.entries
        .map((e) => AdminDocRecord(id: e.key, data: Map.from(e.value)))
        .toList();

    return Stream<List<AdminDocRecord>>.multi((c) {
      c.add(snapshot());
      final sub = _productChanges.stream.listen((_) => c.add(snapshot()));
      c.onCancel = sub.cancel;
    });
  }

  @override
  Stream<List<AdminDocRecord>> watchAllOrders() {
    List<AdminDocRecord> snapshot() => orders.entries
        .map((e) => AdminDocRecord(id: e.key, data: Map.from(e.value)))
        .toList();

    return Stream<List<AdminDocRecord>>.multi((c) {
      c.add(snapshot());
      final sub = _orderChanges.stream.listen((_) => c.add(snapshot()));
      c.onCancel = sub.cancel;
    });
  }

  @override
  Stream<List<AdminDocRecord>> watchCategories() {
    List<AdminDocRecord> snapshot() => categories.entries
        .map((e) => AdminDocRecord(id: e.key, data: Map.from(e.value)))
        .toList();

    return Stream<List<AdminDocRecord>>.multi((c) {
      c.add(snapshot());
      final sub = _categoryChanges.stream.listen((_) => c.add(snapshot()));
      c.onCancel = sub.cancel;
    });
  }

  @override
  Future<void> setVendorAndUserRole({
    required String vendorId,
    required String vendorStatus,
    required String userRole,
    required dynamic updatedAt,
  }) async {
    vendors[vendorId]?['status'] = vendorStatus;
    vendors[vendorId]?['updatedAt'] = updatedAt;
    users[vendorId]?['role'] = userRole;
    users[vendorId]?['updatedAt'] = updatedAt;
    _vendorChanges.add(null);
    _userChanges.add(null);
  }

  @override
  Future<void> updateUserRole({
    required String uid,
    required String role,
    required dynamic updatedAt,
  }) async {
    users[uid]?['role'] = role;
    users[uid]?['updatedAt'] = updatedAt;
    _userChanges.add(null);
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
  Future<void> deleteProductWithSteps(String productId) async {
    products.remove(productId);
    _productChanges.add(null);
  }

  @override
  Future<void> createCategory(
    String categoryId,
    Map<String, dynamic> data,
  ) async {
    categories[categoryId] = Map.from(data);
    _categoryChanges.add(null);
  }

  @override
  Future<void> updateCategory(
    String categoryId,
    Map<String, dynamic> data,
  ) async {
    categories[categoryId]?.addAll(data);
    _categoryChanges.add(null);
  }

  @override
  Future<void> deleteCategory(String categoryId) async {
    categories.remove(categoryId);
    _categoryChanges.add(null);
  }

  @override
  Future<void> createNotification(String uid, Map<String, dynamic> data) async {
    notifications.add({'uid': uid, ...data});
  }

  final Map<String, Map<String, Map<String, dynamic>>> others = {};
  final _otherChanges = StreamController<String>.broadcast();

  Map<String, Map<String, dynamic>> _collection(String name) => switch (name) {
        'vendors' => vendors,
        'users' => users,
        'products' => products,
        'orders' => orders,
        'categories' => categories,
        _ => others.putIfAbsent(name, () => {}),
      };

  void _changed(String name) => switch (name) {
        'vendors' => _vendorChanges.add(null),
        'users' => _userChanges.add(null),
        'products' => _productChanges.add(null),
        'orders' => _orderChanges.add(null),
        'categories' => _categoryChanges.add(null),
        _ => _otherChanges.add(name),
      };

  @override
  Stream<List<AdminDocRecord>> watchCollection(String collection) {
    List<AdminDocRecord> snapshot() => _collection(collection)
        .entries
        .map((e) => AdminDocRecord(id: e.key, data: Map.from(e.value)))
        .toList();

    return Stream<List<AdminDocRecord>>.multi((c) {
      c.add(snapshot());
      final sub = _otherChanges.stream
          .where((name) => name == collection)
          .listen((_) => c.add(snapshot()));
      c.onCancel = sub.cancel;
    });
  }

  @override
  Future<Map<String, dynamic>?> getDoc(String collection, String id) async {
    final doc = _collection(collection)[id];
    return doc == null ? null : Map.from(doc);
  }

  @override
  Future<void> updateDoc(
    String collection,
    String id,
    Map<String, dynamic> data,
  ) async {
    _collection(collection)[id]!.addAll(data);
    _changed(collection);
  }

  @override
  Future<void> deleteDoc(String collection, String id) async {
    _collection(collection).remove(id);
    _changed(collection);
  }

  @override
  Future<void> updateProductsWhere(
    String field,
    String value,
    Map<String, dynamic> data,
  ) async {
    for (final product in products.values) {
      if (product[field] == value) product.addAll(data);
    }
    _productChanges.add(null);
  }
}

ProductItem _sampleProduct({String id = 'p1', String vendorId = 'vendor-1'}) {
  return ProductItem(
    id: id,
    vendorId: vendorId,
    title: 'Amigurumi Bunny',
    maker: 'Sage Studio',
    price: 1850,
    rating: 4.9,
    reviewsCount: 12,
    imagePath: LocalImageGallery.productImages.first.assetPath,
    category: 'Amigurumi',
    isPattern: false,
  );
}

void main() {
  group('CartWishlistService', () {
    test('toggles favorites, manages cart quantities, and saves progress',
        () async {
      final store = InMemoryCartWishlistStore();
      final service = CartWishlistService(
        store: store,
        useServerTimestamps: false,
      );
      final product = _sampleProduct();

      final added = await service.toggleFavorite(uid: 'cust-1', product: product);
      expect(added, isTrue);
      expect((await service.watchFavoriteIds('cust-1').first), contains('p1'));

      final removed =
          await service.toggleFavorite(uid: 'cust-1', product: product);
      expect(removed, isFalse);
      expect((await service.watchFavoriteIds('cust-1').first), isEmpty);

      await service.addToCart(
        uid: 'cust-1',
        product: product,
        selectedColor: 'Rose Quartz',
        quantity: 1,
      );
      await service.addToCart(
        uid: 'cust-1',
        product: product,
        selectedColor: 'Rose Quartz',
        quantity: 2,
      );

      final cart = await service.watchCart('cust-1').first;
      expect(cart.length, 1);
      expect(cart.first.quantity, 3);

      await service.savePatternProgress(
        uid: 'cust-1',
        productId: 'pat-1',
        currentStep: 4,
        totalSteps: 6,
      );
      final step =
          await service.getPatternProgress(uid: 'cust-1', productId: 'pat-1');
      expect(step, 4);
    });
  });

  group('OrderService', () {
    test('places order, clears cart, notifies customer, and transitions status',
        () async {
      final cartStore = InMemoryCartWishlistStore();
      final cartService = CartWishlistService(
        store: cartStore,
        useServerTimestamps: false,
      );
      final orderStore = InMemoryOrderStore(cartStore: cartStore);
      final orderService = OrderService(
        store: orderStore,
        useServerTimestamps: false,
      );

      final product = _sampleProduct();
      await cartService.addToCart(uid: 'cust-1', product: product, quantity: 2);

      const address = UserAddress(
        id: 'addr-1',
        recipientName: 'Ayesha',
        phone: '03001234567',
        streetAddress: 'House 12, Block B',
        city: 'Lahore',
        postalCode: '54000',
        addressType: 'Home',
        isDefault: true,
      );

      final order = await orderService.placeOrder(
        customerId: 'cust-1',
        customerName: 'Ayesha',
        customerEmail: 'ayesha@example.com',
        address: address,
        items: [CartItem(product: product, quantity: 2)],
        deliveryFee: 250,
        discount: 200,
        promoCode: 'YARN200',
        paymentMethod: 'Cash on Delivery',
        shippingSpeed: 'Standard Courier Delivery',
        makerNote: '',
      );

      expect(order.totalAmount, 1850 * 2 + 250 - 200);
      expect(order.vendorIds, contains('vendor-1'));
      expect(await cartService.watchCart('cust-1').first, isEmpty);
      expect(orderStore.notificationsByUid['cust-1']?.length, 1);

      await orderService.updateOrderStatus(
        order: order,
        newStatus: OrderStatus.making,
      );
      final vendorOrders = await orderService.watchVendorOrders('vendor-1').first;
      expect(vendorOrders.first.status, OrderStatus.making);
    });
  });

  group('EngagementService', () {
    test('handles custom quote flow, reviews, notifications, and support tickets',
        () async {
      final store = InMemoryEngagementStore();
      final service = EngagementService(
        store: store,
        useServerTimestamps: false,
      );

      final reqId = await service.submitCustomOrderRequest(
        customerId: 'cust-1',
        customerName: 'Ayesha',
        title: 'Bespoke Cardigan',
        description: 'Cream chunky granny square cardigan in size M.',
        category: 'Wearables',
        colorHex: '0xFFD4798D',
        colorName: 'Blush Pink',
        size: 'M',
        estimatedBudget: 'Rs 5,500',
        requestedDeadline: 'Next week',
        makerName: 'Sage Studio',
        vendorId: 'vendor-1',
      );

      var reqs = await service.watchCustomerCustomRequests('cust-1').first;
      expect(reqs.first.id, reqId);
      expect(reqs.first.status, CustomRequestStatus.reviewing);

      await service.sendCustomQuote(
        request: reqs.first,
        vendorId: 'vendor-1',
        makerName: 'Sage Studio',
        quotedPrice: 5200,
      );
      reqs = await service.watchCustomerCustomRequests('cust-1').first;
      expect(reqs.first.status, CustomRequestStatus.quoteSent);
      expect(reqs.first.quotedPrice, 5200);

      await service.acceptCustomQuote(reqs.first);
      reqs = await service.watchCustomerCustomRequests('cust-1').first;
      expect(reqs.first.status, CustomRequestStatus.inProgress);

      await service.submitReview(
        productId: 'p1',
        productTitle: 'Amigurumi Bunny',
        vendorId: 'vendor-1',
        makerName: 'Sage Studio',
        customerId: 'cust-1',
        userName: 'Ayesha',
        rating: 5,
        comment: 'Softest handmade bunny ever!',
        tags: const ['Soft Yarn'],
        isPublic: true,
      );
      final revs = await service.watchReviews(productId: 'p1').first;
      expect(revs.length, 1);

      await service.markAllNotificationsRead('cust-1');
      final notifs = await service.watchNotifications('cust-1').first;
      expect(notifs.every((n) => n.isRead), isTrue);

      await service.submitSupportTicket(
        uid: 'cust-1',
        email: 'ayesha@example.com',
        message: 'Where can I view custom quotes?',
      );
      expect(store.supportTickets.length, 1);
    });
  });

  group('AdminService', () {
    test('approves vendors, prevents client admin promotion, moderates catalog',
        () async {
      final store = InMemoryAdminStore();
      store.users['u2'] = {
        'name': 'Zara Craft',
        'email': 'zara@example.com',
        'role': 'customer',
      };
      store.vendors['u2'] = {
        'uid': 'u2',
        'studioName': 'Zara Craft Studio',
        'ownerName': 'Zara Craft',
        'city': 'Lahore',
        'status': 'Pending',
      };
      store.products['p1'] = {
        'title': 'Cozy Tote',
        'vendorId': 'u2',
        'isActive': true,
      };
      final service = AdminService(store: store, useServerTimestamps: false);

      final vendors = await service.watchVendors().first;
      await service.approveVendor(vendors.first);
      expect(store.vendors['u2']?['status'], 'Active');
      expect(store.users['u2']?['role'], 'vendor');

      await expectLater(
        () => service.setUserRole(uid: 'u2', newRole: AppRole.admin),
        throwsA(isA<AdminException>()),
      );

      await service.setListingActive(productId: 'p1', isActive: false);
      expect(store.products['p1']?['isActive'], isFalse);

      await service.saveCategory(
        name: 'Tapestry',
        imagePath: LocalImageGallery.categoryImages.first.assetPath,
        order: 9,
      );
      expect(store.categories.containsKey('cat_tapestry'), isTrue);
    });
  });

  group('Marketplace Widget Integration', () {
    testWidgets('CartScreen displays real items and updates quantity',
        (tester) async {
      final cartStore = InMemoryCartWishlistStore();
      final cartService = CartWishlistService(
        store: cartStore,
        useServerTimestamps: false,
      );
      await cartService.addToCart(
        uid: 'cust-1',
        product: _sampleProduct(),
        selectedColor: 'Sage Green',
      );

      String? capturedMethod;
      await tester.pumpWidget(
        MaterialApp(
          home: CartScreen(
            uid: 'cust-1',
            cartWishlistService: cartService,
            onPlaceOrder: () {},
            onNotificationTap: () {},
            onProceedToCheckoutWithMethod: (_, method) {
              capturedMethod = method;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Amigurumi Bunny'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.add).first);
      await tester.pumpAndSettle();

      expect(cartStore.cartByUid['cust-1']?.values.first['quantity'], 2);

      final checkoutBtn = find.textContaining('Proceed to Checkout');
      await tester.ensureVisible(checkoutBtn);
      await tester.pumpAndSettle();
      await tester.tap(checkoutBtn);
      await tester.pumpAndSettle();
      expect(capturedMethod, 'Cash on Delivery');
    });

    testWidgets('VendorOrdersScreen updates pending order to Making',
        (tester) async {
      final orderStore = InMemoryOrderStore();
      orderStore.orders['ord-1'] = {
        'orderNumber': '#LNL-9012',
        'customerId': 'cust-1',
        'customerName': 'Hira Ali',
        'recipientName': 'Hira Ali',
        'deliveryAddressText': 'Lahore',
        'city': 'Lahore',
        'items': [
          {
            'productId': 'p1',
            'vendorId': 'vendor-1',
            'title': 'Amigurumi Bunny',
            'maker': 'Sage Studio',
            'price': 1850,
            'quantity': 1,
            'imagePath': LocalImageGallery.productImages.first.assetPath,
          },
        ],
        'vendorIds': ['vendor-1'],
        'makerNames': ['Sage Studio'],
        'primaryMaker': 'Sage Studio',
        'primaryImage': LocalImageGallery.productImages.first.assetPath,
        'subtotal': 1850,
        'deliveryFee': 250,
        'totalAmount': 2100,
        'status': 'pending',
      };
      final orderService = OrderService(
        store: orderStore,
        useServerTimestamps: false,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: VendorOrdersScreen(
            vendorId: 'vendor-1',
            orderService: orderService,
            onNotificationTap: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('#LNL-9012'), findsOneWidget);
      await tester.tap(find.text('Accept'));
      await tester.pumpAndSettle();

      expect(orderStore.orders['ord-1']?['status'], 'making');
    });

    testWidgets('AdminPanelScreen & VendorManagementScreen approve pending maker',
        (tester) async {
      final adminStore = InMemoryAdminStore();
      adminStore.vendors['v-pending'] = {
        'uid': 'v-pending',
        'ownerUid': 'v-pending',
        'name': 'Petal Loop Studio',
        'bio': 'Handmade floral crochet pieces',
        'location': 'Karachi',
        'status': 'Pending',
      };
      adminStore.users['v-pending'] = {
        'name': 'Noor Fatima',
        'email': 'noor@example.com',
        'role': 'customer',
      };
      final adminService = AdminService(
        store: adminStore,
        useServerTimestamps: false,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: AdminPanelScreen(
            adminService: adminService,
            onVendorsTap: () {},
            onNotificationTap: () {},
          ),
        ),
      );
      await tester.pump();
      await tester.pumpAndSettle();
      expect(find.textContaining('Petal Loop Studio'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          home: VendorManagementScreen(
            adminService: adminService,
            onNotificationTap: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.check).first);
      await tester.pumpAndSettle();

      expect(adminStore.vendors['v-pending']?['status'], 'Active');
      expect(adminStore.users['v-pending']?['role'], 'vendor');
    });

    testWidgets('CustomOrdersListScreen lets vendor send a quote',
        (tester) async {
      final engagementStore = InMemoryEngagementStore();
      engagementStore.customRequests['req-1'] = {
        'customerId': 'cust-1',
        'customerName': 'Sana',
        'title': 'Sunburst Granny Blanket',
        'description': 'King size yellow & cream cotton yarn blanket.',
        'category': 'Blankets',
        'estimatedBudget': 'Rs 8,500',
        'requestedDeadline': '25 Dec 2026',
        'status': 'reviewing',
      };
      final service = EngagementService(
        store: engagementStore,
        useServerTimestamps: false,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: CustomOrdersListScreen(
            uid: 'vendor-1',
            isVendorView: true,
            studioName: 'Sage Studio',
            engagementService: service,
            onBack: () {},
            onNewCustomOrderTap: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Sunburst Granny Blanket'), findsOneWidget);
      await tester.tap(find.text('Send Quote'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '8200');
      await tester.tap(find.text('Send Quote').last);
      await tester.pumpAndSettle();

      expect(engagementStore.customRequests['req-1']?['status'], 'quoteSent');
    });
  });
}
