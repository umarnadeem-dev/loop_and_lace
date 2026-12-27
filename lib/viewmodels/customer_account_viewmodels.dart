import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/app_models.dart';
import '../models/catalog_models.dart';
import '../models/marketplace_models.dart';
import '../models/user_address.dart';
import '../models/user_profile.dart';
import '../services/address_service.dart';
import '../services/catalog_service.dart';
import '../services/engagement_service.dart';
import 'view_model_support.dart';

/// ViewModel for [AddressListScreen].
class AddressListViewModel extends ChangeNotifier {
  AddressListViewModel({
    required String? uid,
    AddressService? addressService,
  })  : _uid = resolveUid(uid),
        _service = addressService ?? AddressService.instance {
    _subscribe();
  }

  String _uid;
  final AddressService _service;
  StreamSubscription<List<UserAddress>>? _sub;

  List<UserAddress> _addresses = const [];
  String _searchQuery = '';
  String _selectedTypeFilter = 'All';
  bool _isLoading = true;
  bool _hasError = false;
  bool _isMutating = false;

  List<UserAddress> get addresses => _addresses;
  String get searchQuery => _searchQuery;
  String get selectedTypeFilter => _selectedTypeFilter;
  bool get isLoading => _isLoading;
  bool get hasError => _hasError;
  bool get isMutating => _isMutating;

  List<UserAddress> get filteredAddresses {
    final query = _searchQuery.trim().toLowerCase();
    return _addresses.where((addr) {
      if (_selectedTypeFilter != 'All' &&
          addr.addressType != _selectedTypeFilter) {
        return false;
      }
      if (query.isEmpty) return true;
      return addr.recipientName.toLowerCase().contains(query) ||
          addr.streetAddress.toLowerCase().contains(query) ||
          addr.area.toLowerCase().contains(query) ||
          addr.city.toLowerCase().contains(query) ||
          addr.postalCode.toLowerCase().contains(query) ||
          addr.floorNumber.toLowerCase().contains(query) ||
          addr.phone.toLowerCase().contains(query) ||
          addr.addressType.toLowerCase().contains(query);
    }).toList();
  }

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    notifyListeners();
  }

  void selectTypeFilter(String filter) {
    if (_selectedTypeFilter == filter) return;
    _selectedTypeFilter = filter;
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
    _sub = _service.watchAddresses(_uid).listen(
      (data) {
        _addresses = data;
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

  Future<String?> deleteAddress(String addressId) async {
    _isMutating = true;
    notifyListeners();
    try {
      await _service.deleteAddress(uid: _uid, addressId: addressId);
      return null;
    } on AddressException catch (e) {
      return e.message;
    } finally {
      _isMutating = false;
      notifyListeners();
    }
  }

  Future<String?> setDefaultAddress(UserAddress address) async {
    _isMutating = true;
    notifyListeners();
    try {
      await _service.setDefaultAddress(uid: _uid, addressId: address.id);
      return null;
    } on AddressException catch (e) {
      return e.message;
    } finally {
      _isMutating = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

/// ViewModel for the add/edit address sheet.
class AddressFormViewModel extends ChangeNotifier with SafeNotifier {
  AddressFormViewModel({
    required String? uid,
    required String initialCity,
    this._existing,
    AddressService? addressService,
  })  : _uid = resolveUid(uid),
        _service = addressService ?? AddressService.instance,
        _selectedCity = initialCity,
        _selectedType = _existing?.addressType ?? 'Home',
        _isDefault = _existing?.isDefault ?? false;

  final String _uid;
  final UserAddress? _existing;
  final AddressService _service;
  String _selectedCity;
  String _selectedType;
  bool _isDefault;
  bool _isSaving = false;
  String? _errorMessage;

  bool get isEditing => _existing != null;
  String get selectedCity => _selectedCity;
  String get selectedType => _selectedType;
  bool get isDefault => _isDefault;
  bool get isSaving => _isSaving;
  String? get errorMessage => _errorMessage;

  void selectCity(String city) {
    _selectedCity = city;
    notifyListeners();
  }

  void selectType(String type) {
    _selectedType = type;
    notifyListeners();
  }

  void setDefault(bool value) {
    _isDefault = value;
    notifyListeners();
  }

  /// Returns true when the address was stored.
  Future<bool> save({
    required String recipientName,
    required String phone,
    required String streetAddress,
    required String area,
    required String postalCode,
    required String floorNumber,
  }) async {
    _isSaving = true;
    _errorMessage = null;
    notifyListeners();

    final address = UserAddress(
      id: _existing?.id ?? '',
      addressType: _selectedType,
      recipientName: recipientName.trim(),
      phone: phone.trim(),
      streetAddress: streetAddress.trim(),
      area: area.trim(),
      city: _selectedCity,
      postalCode: postalCode.trim(),
      floorNumber: floorNumber.trim(),
      isDefault: _isDefault,
      createdAt: _existing?.createdAt,
    );
    try {
      if (isEditing) {
        await _service.updateAddress(uid: _uid, address: address);
      } else {
        await _service.addAddress(uid: _uid, address: address);
      }
      return true;
    } on AddressException catch (e) {
      _errorMessage = e.message;
    } catch (_) {
      _errorMessage = 'Unable to save address right now. Please try again.';
    } finally {
      _isSaving = false;
      notifyListeners();
    }
    return false;
  }
}

/// ViewModel for [CustomOrderScreen].
class CustomOrderViewModel extends ChangeNotifier {
  CustomOrderViewModel({
    required String? uid,
    required String? customerName,
    this._targetVendorId = '',
    this._targetMakerName = 'Any Available Maker',
    EngagementService? engagementService,
    CatalogService? catalogService,
  })  : _uid = resolveUid(uid),
        _customerName = resolveDisplayName(customerName),
        _service = engagementService ?? EngagementService.instance {
    _catSub = (catalogService ?? CatalogService.instance)
        .watchCategories()
        .listen((data) {
      final names =
          data.map((c) => c.name).where((n) => n.isNotEmpty).toList();
      if (names.isEmpty) return;
      _categories = names;
      if (!names.contains(_selectedCategory)) _selectedCategory = names.first;
      notifyListeners();
    }, onError: (_) {});
  }

  final String _uid;
  final String _customerName;
  final String _targetVendorId;
  final String _targetMakerName;
  final EngagementService _service;
  StreamSubscription<List<CategoryItem>>? _catSub;

  List<String> _categories = const [
    'Amigurumi',
    'Wearables',
    'Blankets',
    'Bags',
  ];
  List<String> get categories => _categories;

  static const List<String> swatchNames = [
    'Blush Pink',
    'Sage Green',
    'Cream',
    'Mustard',
  ];
  static const List<String> swatchHex = [
    '0xFFD4798D',
    '0xFF6B8F77',
    '0xFFF3E9D2',
    '0xFFDCA852',
  ];
  static const List<String> sizes = ['S', 'M', 'L'];

  String _selectedCategory = 'Amigurumi';
  int _selectedColorIndex = 0;
  String _selectedSize = 'M';
  String? _referenceImagePath;
  bool _isSubmitting = false;

  String get selectedCategory => _selectedCategory;
  int get selectedColorIndex => _selectedColorIndex;
  String get selectedSize => _selectedSize;
  String? get referenceImagePath => _referenceImagePath;
  bool get isSubmitting => _isSubmitting;

  void selectCategory(String category) {
    if (_selectedCategory == category || _isSubmitting) return;
    _selectedCategory = category;
    notifyListeners();
  }

  void selectColor(int index) {
    if (_selectedColorIndex == index || _isSubmitting) return;
    _selectedColorIndex = index;
    notifyListeners();
  }

  void selectSize(String size) {
    if (_selectedSize == size || _isSubmitting) return;
    _selectedSize = size;
    notifyListeners();
  }

  void setReferenceImagePath(String? path) {
    _referenceImagePath = path;
    notifyListeners();
  }

  Future<String?> submitRequest({
    required String title,
    required String description,
    required String estimatedBudget,
    required String requestedDeadline,
  }) async {
    _isSubmitting = true;
    notifyListeners();
    try {
      await _service.submitCustomOrderRequest(
        customerId: _uid,
        customerName: _customerName,
        vendorId: _targetVendorId,
        makerName: _targetMakerName,
        title: title,
        description: description,
        category: _selectedCategory,
        colorHex: swatchHex[_selectedColorIndex],
        colorName: swatchNames[_selectedColorIndex],
        size: _selectedSize,
        estimatedBudget: estimatedBudget,
        requestedDeadline: requestedDeadline,
        referenceImagePath: _referenceImagePath ?? '',
      );
      return null;
    } on EngagementException catch (e) {
      return e.message;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _catSub?.cancel();
    super.dispose();
  }
}

/// ViewModel for [CustomOrdersListScreen].
class CustomOrdersListViewModel extends ChangeNotifier {
  CustomOrdersListViewModel({
    required String? uid,
    required this._isVendorView,
    this._studioName,
    EngagementService? engagementService,
  })  : _uid = resolveUid(uid),
        _service = engagementService ?? EngagementService.instance {
    _subscribe();
  }

  String _uid;
  bool _isVendorView;
  String? _studioName;
  final EngagementService _service;
  StreamSubscription<List<CustomOrderRecord>>? _sub;

  List<CustomOrderRecord> _requests = const [];
  bool _isLoading = true;
  bool _hasError = false;
  bool _isUpdating = false;

  List<CustomOrderRecord> get requests => _requests;
  bool get isLoading => _isLoading;
  bool get hasError => _hasError;
  bool get isUpdating => _isUpdating;

  void updateScope({
    required String? uid,
    required bool isVendorView,
    String? studioName,
  }) {
    uid = resolveUid(uid);
    if (_uid == uid &&
        _isVendorView == isVendorView &&
        _studioName == studioName) {
      return;
    }
    _uid = uid;
    _isVendorView = isVendorView;
    _studioName = studioName;
    _subscribe();
  }

  void _subscribe() {
    _sub?.cancel();
    _isLoading = true;
    _hasError = false;
    final stream = _isVendorView
        ? _service.watchVendorCustomRequests(
            vendorId: _uid,
            studioName: _studioName,
          )
        : _service.watchCustomerCustomRequests(_uid);

    _sub = stream.listen(
      (data) {
        _requests = data;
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

  Future<String?> sendQuote(CustomOrderRecord req, int quotedPrice) async {
    _isUpdating = true;
    notifyListeners();
    try {
      await _service.sendCustomQuote(
        request: req,
        vendorId: _uid,
        makerName: _studioName ?? req.makerName,
        quotedPrice: quotedPrice,
      );
      return null;
    } on EngagementException catch (e) {
      return e.message;
    } finally {
      _isUpdating = false;
      notifyListeners();
    }
  }

  Future<String?> acceptQuote(CustomOrderRecord req) async {
    _isUpdating = true;
    notifyListeners();
    try {
      await _service.acceptCustomQuote(req);
      return null;
    } on EngagementException catch (e) {
      return e.message;
    } finally {
      _isUpdating = false;
      notifyListeners();
    }
  }

  Future<String?> updateStatus(
    CustomOrderRecord req,
    CustomRequestStatus status,
  ) async {
    _isUpdating = true;
    notifyListeners();
    try {
      await _service.updateCustomRequestStatus(
        requestId: req.id,
        status: status,
        request: req,
        byCustomer: !_isVendorView,
      );
      return null;
    } on EngagementException catch (e) {
      return e.message;
    } finally {
      _isUpdating = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

/// ViewModel for [VendorProfileViewScreen].
class VendorProfileViewModel extends ChangeNotifier {
  VendorProfileViewModel({
    required this._vendorName,
    this._vendorId = '',
    CatalogService? catalogService,
    EngagementService? engagementService,
  })  : _catalogService = catalogService ?? CatalogService.instance,
        _engagementService = engagementService ?? EngagementService.instance {
    _vendorsSub = _engagementService.watchActiveVendors().listen((data) {
      _vendors = data;
      notifyListeners();
    }, onError: (_) {});

    _listingsSub = _catalogService.watchListings().listen((data) {
      _listings = data;
      notifyListeners();
    }, onError: (_) {});

    _reviewsSub =
        _engagementService.watchReviews().listen((data) {
      _reviews = data
          .where((r) => _isThisStudio(r.vendorId, r.makerName))
          .toList();
      notifyListeners();
    }, onError: (_) {});
  }

  final String _vendorName;
  final String _vendorId;
  final CatalogService _catalogService;
  final EngagementService _engagementService;

  StreamSubscription<List<VendorApplication>>? _vendorsSub;
  StreamSubscription<List<CatalogListing>>? _listingsSub;
  StreamSubscription<List<ProductReview>>? _reviewsSub;

  List<VendorApplication> _vendors = const [];
  List<CatalogListing> _listings = const [];
  List<ProductReview> _reviews = const [];

  List<ProductReview> get reviews => _reviews;

  bool _isThisStudio(String vendorId, String name) {
    if (_vendorId.isNotEmpty && _vendorId != 'seed' && vendorId.isNotEmpty) {
      return vendorId == _vendorId;
    }
    return name.trim().toLowerCase() == _vendorName.trim().toLowerCase();
  }

  VendorApplication? get matchedVendor {
    final matches = _vendors.where((v) => _isThisStudio(v.uid, v.studioName));
    return matches.isNotEmpty ? matches.first : null;
  }

  /// Account that receives custom requests, or '' for demo studios.
  String get requestVendorId => matchedVendor?.uid ?? '';

  List<ProductItem> get vendorProducts {
    return _listings
        .where((l) => _isThisStudio(l.vendorId, l.maker) && !l.isPattern)
        .map((l) => l.toProductItem())
        .toList();
  }

  List<ProductItem> get vendorPatterns {
    return _listings
        .where((l) => _isThisStudio(l.vendorId, l.maker) && l.isPattern)
        .map((l) => l.toProductItem())
        .toList();
  }

  double get averageRating {
    if (_reviews.isEmpty) return 0;
    return _reviews.fold<double>(0, (s, r) => s + r.rating) / _reviews.length;
  }

  @override
  void dispose() {
    _vendorsSub?.cancel();
    _listingsSub?.cancel();
    _reviewsSub?.cancel();
    super.dispose();
  }
}

/// ViewModel for [WriteReviewScreen].
class WriteReviewViewModel extends ChangeNotifier {
  WriteReviewViewModel({
    required String? uid,
    required String? customerName,
    required this._productId,
    required this._vendorId,
    required this._productTitle,
    required this._makerName,
    EngagementService? engagementService,
  })  : _uid = resolveUid(uid),
        _customerName = resolveDisplayName(customerName),
        _service = engagementService ?? EngagementService.instance;

  final String _uid;
  final String _customerName;
  String get customerName => _customerName;
  final String _productId;
  final String _vendorId;
  final String _productTitle;
  final String _makerName;
  final EngagementService _service;

  static const List<String> ratingLabels = [
    'Poor quality',
    'Fair, needs improvement',
    'Good crochet piece',
    'Wonderful craftsmanship!',
    'Exquisite handmade masterpiece! ✿',
  ];

  static const List<String> availableTags = [
    'Neat Stitches',
    'Soft & Combed Yarn',
    'Perfect Fit',
    'Responsive Maker',
    'Eco Packaging',
    'Accurate Colors',
    'Heirloom Quality',
  ];

  int _rating = 5;
  final Set<String> _selectedTags = {'Neat Stitches', 'Soft & Combed Yarn'};
  bool _isPublic = true;
  bool _isSubmitting = false;

  int get rating => _rating;
  Set<String> get selectedTags => _selectedTags;
  bool get isPublic => _isPublic;
  bool get isSubmitting => _isSubmitting;

  void setRating(int rating) {
    if (_isSubmitting) return;
    _rating = rating.clamp(1, 5);
    notifyListeners();
  }

  void toggleTag(String tag) {
    if (_isSubmitting) return;
    if (_selectedTags.contains(tag)) {
      _selectedTags.remove(tag);
    } else {
      _selectedTags.add(tag);
    }
    notifyListeners();
  }

  void setPublic(bool value) {
    if (_isSubmitting) return;
    _isPublic = value;
    notifyListeners();
  }

  Future<({ReviewItem? review, String? error})> submitReview(
    String rawComment,
  ) async {
    final comment = rawComment.trim();
    if (comment.isEmpty) {
      return (
        review: null,
        error: 'Please write a short comment about your piece.',
      );
    }

    _isSubmitting = true;
    notifyListeners();
    try {
      final reviewId = await _service.submitReview(
        productId: _productId,
        productTitle: _productTitle,
        vendorId: _vendorId,
        makerName: _makerName,
        customerId: _uid,
        userName: _customerName,
        rating: _rating.toDouble(),
        comment: comment,
        tags: _selectedTags.toList(),
        isPublic: _isPublic,
      );
      return (
        review: ReviewItem(
          id: reviewId,
          userName: _isPublic ? _customerName : 'Anonymous Buyer',
          rating: _rating.toDouble(),
          dateText: 'Just now',
          comment: comment,
          tags: _selectedTags.toList(),
          productTitle: _productTitle,
        ),
        error: null,
      );
    } on EngagementException catch (e) {
      return (review: null, error: e.message);
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }
}

/// ViewModel for [NotificationsScreen].
class NotificationsViewModel extends ChangeNotifier {
  NotificationsViewModel({
    required String? uid,
    EngagementService? engagementService,
  })  : _uid = resolveUid(uid),
        _service = engagementService ?? EngagementService.instance {
    _subscribe();
  }

  String _uid;
  final EngagementService _service;
  StreamSubscription<List<AppNotificationRecord>>? _sub;

  List<AppNotificationRecord> _notifications = const [];
  bool _isLoading = true;
  bool _hasError = false;

  List<AppNotificationRecord> get notifications => _notifications;
  bool get isLoading => _isLoading;
  bool get hasError => _hasError;
  int get unreadCount => _notifications.where((n) => !n.isRead).length;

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
    _sub = _service.watchNotifications(_uid).listen(
      (data) {
        _notifications = data;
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

  Future<void> markAllRead() async {
    if (_uid.isEmpty) return;
    await _service.markAllNotificationsRead(_uid);
  }

  Future<void> markRead(String notifId) async {
    if (_uid.isEmpty) return;
    await _service.markNotificationRead(_uid, notifId);
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

/// ViewModel for [HelpSupportScreen].
class HelpSupportViewModel extends ChangeNotifier {
  HelpSupportViewModel({
    required String? uid,
    required String? email,
    EngagementService? engagementService,
  })  : _uid = resolveUid(uid),
        _email = resolveEmail(email),
        _service = engagementService ?? EngagementService.instance {
    _ticketsSub = _service.watchSupportTickets(_uid).listen((data) {
      _tickets = data;
      notifyListeners();
    }, onError: (_) {});
  }

  StreamSubscription<List<SupportTicket>>? _ticketsSub;
  List<SupportTicket> _tickets = const [];
  List<SupportTicket> get tickets => _tickets;

  @override
  void dispose() {
    _ticketsSub?.cancel();
    super.dispose();
  }

  final String _uid;
  final String _email;
  final EngagementService _service;

  static const List<Map<String, String>> faqs = [
    {
      'question': 'How do custom crochet orders work?',
      'answer':
          'You specify your desired colors, measurements, and reference photos in the Custom Order screen. Our verified Pakistani artisans review your request and send a tailored quote with expected completion time.',
      'category': 'Custom Orders',
    },
    {
      'question': 'What are the delivery times and charges across Pakistan?',
      'answer':
          'Standard delivery takes 3-5 working days via Trax/TCS for Rs 250 flat nationwide. Express delivery takes 1-2 days for Rs 450. Since each handmade piece is crocheted with care, maker crafting times vary (usually 3 to 7 days).',
      'category': 'Shipping',
    },
    {
      'question': 'Are the crochet patterns beginner-friendly?',
      'answer':
          'Yes! Loop & Lace is designed for crafters of all skill levels. Every pattern step includes helpful crafting tips alongside universal crochet abbreviations (sc, inc, dec, ch).',
      'category': 'Patterns',
    },
    {
      'question': 'How should I wash and care for my handmade crochet pieces?',
      'answer':
          'Always hand wash in lukewarm or cold water using mild baby detergent or wool wash. Do not wring or tumble dry. Gently press excess water with a towel and lay flat to dry in shade to maintain shape.',
      'category': 'Care & Returns',
    },
    {
      'question': 'Can I pay via Cash on Delivery (COD) or JazzCash?',
      'answer':
          'Yes, we support Cash on Delivery nationwide as well as JazzCash, EasyPaisa, and debit/credit cards through our secure artisan escrow system.',
      'category': 'Payments',
    },
  ];

  String _searchQuery = '';
  bool _isSending = false;

  bool get isSending => _isSending;

  List<Map<String, String>> get filteredFaqs {
    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) return faqs;
    return faqs
        .where(
          (faq) =>
              faq['question']!.toLowerCase().contains(query) ||
              faq['answer']!.toLowerCase().contains(query),
        )
        .toList();
  }

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    notifyListeners();
  }

  Future<String?> submitTicket(String message) async {
    _isSending = true;
    notifyListeners();
    try {
      await _service.submitSupportTicket(
        uid: _uid,
        email: _email,
        message: message,
      );
      return null;
    } on EngagementException catch (e) {
      return e.message;
    } finally {
      _isSending = false;
      notifyListeners();
    }
  }
}

/// ViewModel for [EditProfileScreen].
class EditProfileViewModel extends ChangeNotifier {
  EditProfileViewModel({
    required String initialCity,
    required String initialSkillLevel,
    required String initialFavoriteCategory,
  }) {
    final city = initialCity.trim();
    cities = {..._defaultCities, if (city.isNotEmpty) city}.toList();
    _selectedCity = city.isNotEmpty ? city : cities.first;
    _skillLevel =
        skills.contains(initialSkillLevel) ? initialSkillLevel : skills.first;
    _favoriteCategory = categories.contains(initialFavoriteCategory)
        ? initialFavoriteCategory
        : categories.first;
  }

  /// Always includes the saved city, so saving never replaces it.
  late final List<String> cities;

  static const List<String> _defaultCities = [
    'Lahore',
    'Karachi',
    'Islamabad',
    'Rawalpindi',
    'Faisalabad',
    'Multan',
    'Peshawar',
  ];
  static const List<String> skills = [
    'Beginner',
    'Intermediate',
    'Advanced Crafter',
  ];
  static const List<String> categories = [
    'Amigurumi',
    'Wearables',
    'Blankets',
    'Bags',
  ];

  late String _selectedCity;
  late String _skillLevel;
  late String _favoriteCategory;
  bool _isSaving = false;

  String get selectedCity => _selectedCity;
  String get skillLevel => _skillLevel;
  String get favoriteCategory => _favoriteCategory;
  bool get isSaving => _isSaving;

  /// Photo chosen on this screen; null keeps the saved one.
  String? _newPhoto;
  String? get newPhoto => _newPhoto;

  void setPhoto(String photo) {
    _newPhoto = photo;
    notifyListeners();
  }

  void selectCity(String city) {
    if (_selectedCity == city || _isSaving) return;
    _selectedCity = city;
    notifyListeners();
  }

  void selectSkill(String skill) {
    if (_skillLevel == skill || _isSaving) return;
    _skillLevel = skill;
    notifyListeners();
  }

  void selectCategory(String category) {
    if (_favoriteCategory == category || _isSaving) return;
    _favoriteCategory = category;
    notifyListeners();
  }

  Future<String?> saveProfile(Future<void> Function() action) async {
    _isSaving = true;
    notifyListeners();
    try {
      await action();
      return null;
    } catch (e) {
      return e.toString();
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }
}
