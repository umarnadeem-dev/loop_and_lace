import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/app_models.dart';
import '../models/marketplace_models.dart';
import '../models/user_address.dart';
import '../services/address_service.dart';
import '../services/cart_wishlist_service.dart';
import '../services/order_service.dart';
import 'view_model_support.dart';

/// ViewModel for [CartScreen].
class CartViewModel extends ChangeNotifier {
  CartViewModel({
    required String? uid,
    CartWishlistService? cartWishlistService,
  })  : _uid = resolveUid(uid),
        _service = cartWishlistService ?? CartWishlistService.instance {
    _subscribe();
  }

  static const int deliveryFee = 250;
  static const List<String> paymentMethods = [
    'Cash on Delivery',
    'JazzCash / EasyPaisa',
    'Credit / Debit Card',
  ];

  String _uid;
  final CartWishlistService _service;
  StreamSubscription<List<CartEntry>>? _sub;

  List<CartEntry> _entries = const [];
  String _selectedPaymentMethod = 'Cash on Delivery';
  String? _busyCartId;
  bool _isLoading = true;
  bool _hasError = false;

  List<CartEntry> get entries => _entries;
  String get selectedPaymentMethod => _selectedPaymentMethod;
  String? get busyCartId => _busyCartId;
  bool get isLoading => _isLoading;
  bool get hasError => _hasError;

  int get subtotal => _entries.fold<int>(0, (s, e) => s + e.totalPrice);
  int get delivery => _entries.isEmpty ? 0 : deliveryFee;
  int get total => subtotal + delivery;
  int get totalItems => _entries.fold<int>(0, (s, e) => s + e.quantity);

  void selectPaymentMethod(String method) {
    if (_selectedPaymentMethod == method) return;
    _selectedPaymentMethod = method;
    notifyListeners();
  }

  void updateUid(String? uid) {
    uid = resolveUid(uid);
    if (_uid == uid) return;
    _uid = uid;
    _subscribe();
  }

  void _subscribe() {
    _sub?.cancel();
    _isLoading = true;
    _hasError = false;
    _sub = _service.watchCart(_uid).listen(
      (data) {
        _entries = data;
        _isLoading = false;
        _hasError = false;
        notifyListeners();
      },
      onError: (_) {
        _isLoading = false;
        _hasError = true;
        notifyListeners();
      },
    );
  }

  Future<String?> changeQuantity(CartEntry entry, int newQty) async {
    _busyCartId = entry.id;
    notifyListeners();
    try {
      await _service.updateCartQuantity(
        uid: _uid,
        cartItemId: entry.id,
        quantity: newQty,
      );
      return null;
    } on CartWishlistException catch (e) {
      return e.message;
    } finally {
      _busyCartId = null;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

/// ViewModel for [CheckoutScreen].
class CheckoutViewModel extends ChangeNotifier {
  CheckoutViewModel({
    required String? uid,
    required this._cartItems,
    required this._customerName,
    required this._customerEmail,
    String? initialPaymentMethod,
    AddressService? addressService,
    OrderService? orderService,
  })  : _uid = resolveUid(uid),
        _addressService = addressService ?? AddressService.instance,
        _orderService = orderService ?? OrderService.instance {
    final initial = (initialPaymentMethod ?? '').trim();
    _selectedPaymentMethod = paymentOptions.any((o) => o['title'] == initial)
        ? initial
        : 'Cash on Delivery';
    _subscribeAddresses();
  }

  static const List<Map<String, dynamic>> deliveryOptions = [
    {
      'title': 'Standard Courier Delivery',
      'days': '3-5 business days',
      'cost': 250,
      'badge': 'Safe & Tracked',
    },
    {
      'title': 'Express Maker Dispatch',
      'days': '1-2 business days',
      'cost': 450,
      'badge': 'Priority',
    },
  ];

  static const List<Map<String, dynamic>> paymentOptions = [
    {
      'title': 'Cash on Delivery',
      'subtitle': 'Pay in cash when parcel arrives at your doorstep',
    },
    {
      'title': 'JazzCash / EasyPaisa',
      'subtitle': 'Instant mobile wallet payment to maker escrow',
    },
    {
      'title': 'Credit / Debit Card',
      'subtitle': 'Visa, Mastercard & UnionPay accepted',
    },
  ];

  String _uid;
  final List<CartItem> _cartItems;
  final String _customerName;
  final String _customerEmail;
  final AddressService _addressService;
  final OrderService _orderService;
  StreamSubscription<List<UserAddress>>? _addrSub;

  List<UserAddress> _addresses = const [];
  String? _selectedAddressId;
  String _selectedPaymentMethod = 'Cash on Delivery';
  int _deliveryOptionIndex = 0;
  bool _promoApplied = false;
  String _promoCode = '';
  int _discount = 0;
  bool _isLoadingAddresses = true;
  bool _isPlacingOrder = false;

  List<UserAddress> get addresses => _addresses;
  String get selectedPaymentMethod => _selectedPaymentMethod;
  int get deliveryOptionIndex => _deliveryOptionIndex;
  bool get promoApplied => _promoApplied;
  int get discount => _discount;
  bool get isLoadingAddresses => _isLoadingAddresses;
  bool get isPlacingOrder => _isPlacingOrder;
  /// False for a signed-out preview, where nothing can be stored.
  bool get canSaveOrders => _orderService.isAvailable && _uid.isNotEmpty;

  UserAddress? get selectedAddress {
    if (_addresses.isEmpty) return null;
    if (_selectedAddressId != null) {
      final matches = _addresses.where((a) => a.id == _selectedAddressId);
      if (matches.isNotEmpty) return matches.first;
    }
    final defaults = _addresses.where((a) => a.isDefault);
    return defaults.isNotEmpty ? defaults.first : _addresses.first;
  }

  int get subtotal => _cartItems.fold<int>(0, (s, item) => s + item.totalPrice);
  int get deliveryFee => deliveryOptions[_deliveryOptionIndex]['cost'] as int;
  int get grandTotal => (subtotal + deliveryFee - _discount).clamp(0, 9999999);

  void selectAddress(String id) {
    _selectedAddressId = id;
    notifyListeners();
  }

  void selectDeliveryOption(int index) {
    if (_deliveryOptionIndex == index) return;
    _deliveryOptionIndex = index;
    notifyListeners();
  }

  void selectPaymentMethod(String method) {
    if (_selectedPaymentMethod == method) return;
    _selectedPaymentMethod = method;
    notifyListeners();
  }

  bool applyPromo(String rawCode) {
    final code = rawCode.trim().toUpperCase();
    if (code == 'LOOP10' || code == 'CROCHET') {
      _promoApplied = true;
      _promoCode = code;
      _discount = (subtotal * 0.10).round();
      notifyListeners();
      return true;
    }
    if (code == 'LOOP200' || code == 'YARN200' || code == 'CRAFT10') {
      _promoApplied = true;
      _promoCode = code;
      _discount = 200;
      notifyListeners();
      return true;
    }
    return false;
  }

  void removePromo() {
    _promoApplied = false;
    _promoCode = '';
    _discount = 0;
    notifyListeners();
  }

  void updateUid(String? uid) {
    uid = resolveUid(uid);
    if (_uid == uid) return;
    _uid = uid;
    _subscribeAddresses();
  }

  void _subscribeAddresses() {
    _addrSub?.cancel();
    _isLoadingAddresses = true;
    _addrSub = _addressService.watchAddresses(_uid).listen(
      (list) {
        _addresses = list;
        _isLoadingAddresses = false;
        notifyListeners();
      },
      onError: (_) {
        _isLoadingAddresses = false;
        notifyListeners();
      },
    );
  }

  Future<({OrderRecord? order, String? error})> placeOrder({
    required String makerNote,
  }) async {
    final address = selectedAddress;
    if (address == null) {
      return (
        order: null,
        error: 'Please add a delivery address before placing your order.',
      );
    }

    _isPlacingOrder = true;
    notifyListeners();

    try {
      final order = await _orderService.placeOrder(
        customerId: _uid,
        customerName: _customerName.isNotEmpty
            ? _customerName
            : address.recipientName,
        customerEmail: _customerEmail,
        address: address,
        items: _cartItems,
        deliveryFee: deliveryFee,
        discount: _discount,
        promoCode: _promoApplied ? _promoCode : '',
        shippingSpeed: deliveryOptions[_deliveryOptionIndex]['title'] as String,
        paymentMethod: _selectedPaymentMethod,
        makerNote: makerNote,
      );
      return (order: order, error: null);
    } on OrderException catch (e) {
      return (order: null, error: e.message);
    } finally {
      _isPlacingOrder = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _addrSub?.cancel();
    super.dispose();
  }
}

/// ViewModel for [OrdersTrackingScreen].
class OrdersTrackingViewModel extends ChangeNotifier {
  OrdersTrackingViewModel({
    required String? uid,
    OrderService? orderService,
  })  : _uid = resolveUid(uid),
        _service = orderService ?? OrderService.instance {
    _subscribe();
  }

  String _uid;
  final OrderService _service;
  StreamSubscription<List<OrderRecord>>? _sub;

  static const List<String> tabs = ['Active', 'Delivered', 'Cancelled'];

  List<OrderRecord> _orders = const [];
  String _selectedTab = 'Active';
  bool _isLoading = true;
  bool _hasError = false;

  String get selectedTab => _selectedTab;
  bool get isLoading => _isLoading;
  bool get hasError => _hasError;

  List<OrderRecord> get filteredOrders {
    return _orders.where((o) {
      if (_selectedTab == 'Active') {
        return o.status == OrderStatus.pending ||
            o.status == OrderStatus.making ||
            o.status == OrderStatus.shipped;
      }
      if (_selectedTab == 'Delivered') {
        return o.status == OrderStatus.delivered;
      }
      return o.status == OrderStatus.cancelled;
    }).toList();
  }

  void selectTab(String tab) {
    if (_selectedTab == tab) return;
    _selectedTab = tab;
    notifyListeners();
  }

  void updateUid(String? uid) {
    uid = resolveUid(uid);
    if (_uid == uid) return;
    _uid = uid;
    _subscribe();
  }

  void _subscribe() {
    _sub?.cancel();
    _isLoading = true;
    _hasError = false;
    _sub = _service.watchCustomerOrders(_uid).listen(
      (data) {
        _orders = data;
        _isLoading = false;
        _hasError = false;
        notifyListeners();
      },
      onError: (_) {
        _isLoading = false;
        _hasError = true;
        notifyListeners();
      },
    );
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

/// ViewModel for [OrderDetailScreen].
class OrderDetailViewModel extends ChangeNotifier {
  OrderDetailViewModel({
    required OrderStatus initialStatus,
    this.orderRecord,
    OrderService? orderService,
  })  : _currentStatus = initialStatus,
        _orderService = orderService ?? OrderService.instance;

  final OrderRecord? orderRecord;
  final OrderService _orderService;

  OrderStatus _currentStatus;
  bool _isUpdating = false;

  OrderStatus get currentStatus => _currentStatus;
  bool get isUpdating => _isUpdating;

  Future<String?> cancelOrder() async {
    final record = orderRecord;
    if (record == null) return null;
    _isUpdating = true;
    notifyListeners();
    try {
      await _orderService.updateOrderStatus(
        order: record,
        newStatus: OrderStatus.cancelled,
        byCustomer: true,
      );
      _currentStatus = OrderStatus.cancelled;
      return null;
    } on OrderException catch (e) {
      return e.message;
    } finally {
      _isUpdating = false;
      notifyListeners();
    }
  }
}
