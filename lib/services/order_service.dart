import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/app_models.dart';
import '../models/marketplace_models.dart';
import '../models/user_address.dart';
import 'image_upload_service.dart';

class OrderException implements Exception {
  final String message;
  final String? code;

  const OrderException(this.message, {this.code});

  @override
  String toString() => message;
}

class OrderRecordEntry {
  final String id;
  final Map<String, dynamic> data;

  const OrderRecordEntry({required this.id, required this.data});
}

abstract class OrderStore {
  bool get isAvailable;

  String allocateOrderId();
  Future<void> createOrder({
    required String orderId,
    required Map<String, dynamic> data,
    required String customerUid,
    required bool clearCustomerCart,
  });

  Stream<List<OrderRecordEntry>> watchCustomerOrders(String customerId);
  Stream<List<OrderRecordEntry>> watchVendorOrders(String vendorId);
  Stream<List<OrderRecordEntry>> watchAllOrders();

  Future<void> updateOrderStatus(
    String orderId,
    String status,
    dynamic updatedAt,
  );

  Future<void> createNotification(String uid, Map<String, dynamic> data);
}

class FirestoreOrderStore implements OrderStore {
  FirestoreOrderStore({FirebaseFirestore? firestore})
      : _injectedFirestore = firestore;

  final FirebaseFirestore? _injectedFirestore;

  @override
  bool get isAvailable =>
      _injectedFirestore != null || Firebase.apps.isNotEmpty;

  FirebaseFirestore get _db =>
      _injectedFirestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _ordersRef =>
      _db.collection('orders');

  @override
  String allocateOrderId() => _ordersRef.doc().id;

  @override
  Future<void> createOrder({
    required String orderId,
    required Map<String, dynamic> data,
    required String customerUid,
    required bool clearCustomerCart,
  }) async {
    final batch = _db.batch();
    batch.set(_ordersRef.doc(orderId), data);

    if (clearCustomerCart) {
      final cartSnap = await _db
          .collection('users')
          .doc(customerUid)
          .collection('cart')
          .get();
      for (final doc in cartSnap.docs) {
        batch.delete(doc.reference);
      }
    }

    await batch.commit();
  }

  @override
  Stream<List<OrderRecordEntry>> watchCustomerOrders(String customerId) {
    return _ordersRef
        .where('customerId', isEqualTo: customerId)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((d) => OrderRecordEntry(id: d.id, data: d.data()))
              .toList(),
        );
  }

  @override
  Stream<List<OrderRecordEntry>> watchVendorOrders(String vendorId) {
    return Stream<List<OrderRecordEntry>>.multi((controller) {
      List<OrderRecordEntry> ownOrders = const [];
      List<OrderRecordEntry> seedOrders = const [];
      bool hasOwn = false;
      bool hasSeed = false;

      void emitMerged() {
        if (!hasOwn && !hasSeed) return;
        final byId = <String, OrderRecordEntry>{};
        for (final entry in seedOrders) {
          byId[entry.id] = entry;
        }
        for (final entry in ownOrders) {
          byId[entry.id] = entry;
        }
        controller.add(byId.values.toList());
      }

      final ownSub = _ordersRef
          .where('vendorIds', arrayContains: vendorId)
          .snapshots()
          .listen(
        (snap) {
          hasOwn = true;
          ownOrders = snap.docs
              .map((d) => OrderRecordEntry(id: d.id, data: d.data()))
              .toList();
          emitMerged();
        },
        onError: controller.addError,
      );

      final seedSub = _ordersRef
          .where('vendorIds', arrayContains: 'seed')
          .snapshots()
          .listen(
        (snap) {
          hasSeed = true;
          seedOrders = snap.docs
              .map((d) => OrderRecordEntry(id: d.id, data: d.data()))
              .toList();
          emitMerged();
        },
        onError: (Object error, StackTrace stack) {
          if (!hasOwn) {
            controller.addError(error, stack);
          }
        },
      );

      controller.onCancel = () async {
        await ownSub.cancel();
        await seedSub.cancel();
      };
    });
  }

  @override
  Stream<List<OrderRecordEntry>> watchAllOrders() {
    return _ordersRef.snapshots().map(
          (snap) => snap.docs
              .map((d) => OrderRecordEntry(id: d.id, data: d.data()))
              .toList(),
        );
  }

  @override
  Future<void> updateOrderStatus(
    String orderId,
    String status,
    dynamic updatedAt,
  ) {
    return _ordersRef.doc(orderId).update({
      'status': status,
      'updatedAt': updatedAt,
    });
  }

  @override
  Future<void> createNotification(String uid, Map<String, dynamic> data) {
    return _db
        .collection('users')
        .doc(uid)
        .collection('notifications')
        .add(data);
  }
}

/// Manages Firestore orders (`orders/{orderId}`) for customers, vendors, and admins.
class OrderService {
  OrderService({
    OrderStore? store,
    bool? useServerTimestamps,
  })  : _store = store ?? FirestoreOrderStore(),
        _useServerTimestamps = useServerTimestamps ?? (store == null);

  static final OrderService instance = OrderService();

  final OrderStore _store;
  final bool _useServerTimestamps;

  bool get isAvailable => _store.isAvailable;

  dynamic _nowTs() => _useServerTimestamps
      ? FieldValue.serverTimestamp()
      : DateTime.now().toIso8601String();

  List<OrderRecord> _sortNewestFirst(List<OrderRecordEntry> entries) {
    final orders = entries
        .map((e) => OrderRecord.fromMap(e.data, id: e.id))
        .toList();
    orders.sort((a, b) {
      final aTime = a.createdAt;
      final bTime = b.createdAt;
      if (aTime == null && bTime == null) return 0;
      if (aTime == null) return -1;
      if (bTime == null) return 1;
      return bTime.compareTo(aTime);
    });
    return orders;
  }

  Stream<List<OrderRecord>> watchCustomerOrders(String customerId) {
    if (!isAvailable || customerId.trim().isEmpty) {
      return Stream<List<OrderRecord>>.value(const []);
    }
    return _store.watchCustomerOrders(customerId).map(_sortNewestFirst);
  }

  Stream<List<OrderRecord>> watchVendorOrders(
    String vendorId, {
    String? studioName,
  }) {
    if (!isAvailable || vendorId.trim().isEmpty) {
      return Stream<List<OrderRecord>>.value(const []);
    }
    return _store.watchVendorOrders(vendorId).map((entries) {
      final all = _sortNewestFirst(entries);
      final normalizedStudio = studioName?.trim().toLowerCase() ?? '';
      return all.where((order) {
        if (order.vendorIds.contains(vendorId)) return true;
        if (normalizedStudio.isNotEmpty &&
            order.makerNames.any(
              (m) => m.trim().toLowerCase() == normalizedStudio,
            )) {
          return true;
        }
        // Include seed-product orders so demo vendors can test order fulfillment.
        return order.vendorIds.contains('seed');
      }).toList();
    });
  }

  Stream<List<OrderRecord>> watchAllOrders() {
    if (!isAvailable) {
      return Stream<List<OrderRecord>>.value(const []);
    }
    return _store.watchAllOrders().map(_sortNewestFirst);
  }

  Future<OrderRecord> placeOrder({
    required String customerId,
    required String customerName,
    required String customerEmail,
    required UserAddress address,
    required List<CartItem> items,
    required int deliveryFee,
    required int discount,
    required String promoCode,
    required String shippingSpeed,
    required String paymentMethod,
    required String makerNote,
    bool clearCustomerCart = true,
  }) async {
    if (!isAvailable) {
      throw const OrderException(
        'Database is not configured yet.',
        code: 'not-configured',
      );
    }
    if (customerId.trim().isEmpty) {
      throw const OrderException(
        'Please sign in to place your order.',
        code: 'unauthenticated',
      );
    }
    if (items.isEmpty) {
      throw const OrderException(
        'Your cart is empty.',
        code: 'invalid-argument',
      );
    }

    final subtotal = items.fold<int>(0, (total, i) => total + i.totalPrice);
    final grandTotal = (subtotal + deliveryFee - discount).clamp(0, 9999999);

    final images = <String, String>{};
    for (final item in items) {
      final path = item.product.imagePath;
      images[path] ??= await ImageUploadService.instance.toThumbnail(path);
    }

    final orderLines = items
        .map(
          (item) => OrderLineItem(
            productId: item.product.id,
            vendorId: item.product.vendorId.trim().isNotEmpty
                ? item.product.vendorId.trim()
                : 'seed',
            title: item.product.title,
            maker: item.product.maker,
            price: item.product.price,
            quantity: item.quantity,
            selectedColor: item.selectedColor,
            imagePath: images[item.product.imagePath] ?? '',
            isPattern: item.product.isPattern,
          ),
        )
        .toList();

    final vendorIds = orderLines.map((l) => l.vendorId).toSet().toList();
    final makerNames = orderLines
        .map((l) => l.maker.trim())
        .where((m) => m.isNotEmpty)
        .toSet()
        .toList();

    final orderId = _store.allocateOrderId();
    final suffix = orderId.length >= 4
        ? orderId.substring(orderId.length - 4).toUpperCase()
        : orderId.toUpperCase();
    final orderNumber = '#LNL-$suffix';
    final trackingNumber = 'LNL-$suffix-${DateTime.now().millisecond.toString().padLeft(3, '0')}';

    final order = OrderRecord(
      id: orderId,
      orderNumber: orderNumber,
      customerId: customerId,
      customerName: customerName.trim().isNotEmpty
          ? customerName.trim()
          : address.recipientName,
      customerEmail: customerEmail.trim(),
      customerPhone: address.phone,
      recipientName: address.recipientName,
      deliveryAddressText: address.fullAddress,
      city: address.city,
      items: orderLines,
      vendorIds: vendorIds,
      makerNames: makerNames,
      primaryMaker: makerNames.isNotEmpty
          ? makerNames.first
          : 'Loop & Lace Studio',
      primaryImage: orderLines.first.imagePath,
      subtotal: subtotal,
      deliveryFee: deliveryFee,
      discount: discount,
      totalAmount: grandTotal,
      promoCode: promoCode.trim(),
      shippingSpeed: shippingSpeed,
      paymentMethod: paymentMethod,
      makerNote: makerNote.trim(),
      trackingNumber: trackingNumber,
      status: OrderStatus.pending,
      createdAt: DateTime.now(),
    );

    try {
      await _store.createOrder(
        orderId: orderId,
        data: order.toCreateMap(useServerTimestamp: _useServerTimestamps),
        customerUid: customerId,
        clearCustomerCart: clearCustomerCart,
      );

      // Best-effort customer notification
      try {
        await _store.createNotification(
          customerId,
          AppNotificationRecord(
            id: '',
            title: 'Order $orderNumber placed',
            subtitle:
                'Sent to ${order.primaryMaker} • Total Rs $grandTotal ($paymentMethod).',
            type: 'order',
          ).toCreateMap(useServerTimestamp: _useServerTimestamps),
        );
      } catch (_) {}

      await _notifyVendors(
        order,
        title: 'New order $orderNumber',
        describe: (summary) => '${order.customerName} ordered $summary.',
      );

      return order;
    } on FirebaseException catch (e) {
      throw OrderException(
        _mapFirestoreError(e, 'Unable to place your order right now.'),
        code: e.code,
      );
    } catch (_) {
      throw const OrderException(
        'Unable to place your order right now. Please try again.',
      );
    }
  }

  Future<void> updateOrderStatus({
    required OrderRecord order,
    required OrderStatus newStatus,
    bool byCustomer = false,
  }) async {
    if (!isAvailable || order.id.trim().isEmpty) {
      throw const OrderException(
        'Unable to update order status.',
        code: 'invalid-argument',
      );
    }

    try {
      final statusStr = OrderRecord.statusToString(newStatus);
      await _store.updateOrderStatus(order.id, statusStr, _nowTs());

      if (byCustomer) {
        await _notifyVendors(
          order,
          title: 'Order ${order.orderNumber} cancelled',
          describe: (summary) =>
              '${order.customerName} cancelled $summary.',
        );
      } else if (order.customerId.isNotEmpty) {
        final label = OrderRecord(
          id: order.id,
          orderNumber: order.orderNumber,
          customerId: order.customerId,
          customerName: order.customerName,
          recipientName: order.recipientName,
          deliveryAddressText: order.deliveryAddressText,
          city: order.city,
          items: order.items,
          vendorIds: order.vendorIds,
          primaryMaker: order.primaryMaker,
          primaryImage: order.primaryImage,
          subtotal: order.subtotal,
          deliveryFee: order.deliveryFee,
          totalAmount: order.totalAmount,
          status: newStatus,
        ).statusLabel;

        try {
          await _store.createNotification(
            order.customerId,
            AppNotificationRecord(
              id: '',
              title: 'Order ${order.orderNumber} is $label',
              subtitle: 'Updated by ${order.primaryMaker}.',
              type: 'order',
            ).toCreateMap(useServerTimestamp: _useServerTimestamps),
          );
        } catch (_) {}
      }
    } on FirebaseException catch (e) {
      throw OrderException(
        _mapFirestoreError(e, 'Unable to update order status.'),
        code: e.code,
      );
    } catch (_) {
      throw const OrderException(
        'Unable to update order status. Please try again.',
      );
    }
  }

  /// Best effort: tells each studio in [order] about its own items.
  Future<void> _notifyVendors(
    OrderRecord order, {
    required String title,
    required String Function(String summary) describe,
  }) async {
    for (final vendorId in order.vendorIds) {
      if (vendorId.isEmpty || vendorId == 'seed') continue;
      final lines = order.items.where((i) => i.vendorId == vendorId);
      final summary = lines.map((i) => '${i.quantity} x ${i.title}').join(', ');
      try {
        await _store.createNotification(
          vendorId,
          AppNotificationRecord(
            id: '',
            title: title,
            subtitle: describe(summary),
            type: 'order',
          ).toCreateMap(useServerTimestamp: _useServerTimestamps),
        );
      } catch (_) {}
    }
  }

  static String _mapFirestoreError(FirebaseException e, String fallback) {
    switch (e.code) {
      case 'permission-denied':
        return 'You do not have permission to update this order.';
      case 'unavailable':
        return 'Database is temporarily unavailable. Please check your connection.';
      default:
        return e.message?.isNotEmpty == true ? e.message! : fallback;
    }
  }
}
