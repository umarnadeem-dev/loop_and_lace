import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/app_models.dart';
import '../models/catalog_models.dart';
import '../models/marketplace_models.dart';
import '../models/user_profile.dart';
import '../services/catalog_service.dart';
import '../services/engagement_service.dart';
import '../services/image_upload_service.dart';
import '../services/order_service.dart';
import '../utils/image_source.dart';
import '../services/user_profile_service.dart';
import 'view_model_support.dart';

/// ViewModel for [VendorDashboardScreen].
class VendorDashboardViewModel extends ChangeNotifier {
  VendorDashboardViewModel({
    required String? vendorId,
    required this._studioName,
    OrderService? orderService,
    CatalogService? catalogService,
    EngagementService? engagementService,
  })  : _vendorId = resolveUid(vendorId),
        _orderService = orderService ?? OrderService.instance,
        _catalogService = catalogService ?? CatalogService.instance,
        _engagementService = engagementService ?? EngagementService.instance {
    _subscribe();
  }

  String _vendorId;
  String _studioName;
  final OrderService _orderService;
  final CatalogService _catalogService;
  final EngagementService _engagementService;

  StreamSubscription<List<OrderRecord>>? _ordersSub;
  StreamSubscription<List<CatalogListing>>? _catalogSub;
  StreamSubscription<List<ProductReview>>? _reviewsSub;

  List<OrderRecord> _orders = const [];
  List<CatalogListing> _listings = const [];
  List<ProductReview> _reviews = const [];

  List<OrderRecord> get orders => _orders;
  List<CatalogListing> get listings => _listings;
  List<ProductReview> get reviews => _reviews;

  int get activeEarnings => _orders
      .where((o) => o.status != OrderStatus.cancelled)
      .fold<int>(0, (sum, o) => sum + o.totalForVendor(_vendorId, _studioName));

  int get activeOrderCount =>
      _orders.where((o) => o.status != OrderStatus.cancelled).length;

  String get averageRating {
    if (_reviews.isEmpty) return 'New';
    final avg =
        _reviews.fold<double>(0, (sum, r) => sum + r.rating) / _reviews.length;
    return avg.toStringAsFixed(1);
  }

  void updateScope({
    required String? vendorId,
    required String studioName,
  }) {
    vendorId = resolveUid(vendorId);
    if (_vendorId == vendorId && _studioName == studioName) return;
    _vendorId = vendorId;
    _studioName = studioName;
    _subscribe();
  }

  void _subscribe() {
    _ordersSub?.cancel();
    _catalogSub?.cancel();
    _reviewsSub?.cancel();

    _ordersSub = _orderService
        .watchVendorOrders(_vendorId, studioName: _studioName)
        .listen((data) {
      _orders = data;
      notifyListeners();
    }, onError: (_) {});

    _catalogSub =
        _catalogService
            .watchListings(vendorId: _vendorId, includeHidden: true)
            .listen((data) {
      _listings = data;
      notifyListeners();
    }, onError: (_) {});

    _reviewsSub = _engagementService
        .watchReviews(vendorId: _vendorId, makerName: _studioName)
        .listen((data) {
      _reviews = data;
      notifyListeners();
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _ordersSub?.cancel();
    _catalogSub?.cancel();
    _reviewsSub?.cancel();
    super.dispose();
  }
}

/// ViewModel for [StudioProfileScreen].
class StudioProfileViewModel extends ChangeNotifier with SafeNotifier {
  StudioProfileViewModel({
    required this._studio,
    UserProfileService? userProfileService,
  })  : _service = userProfileService ?? UserProfileService.instance,
        _imagePath = _studio.imagePath;

  final VendorApplication _studio;
  final UserProfileService _service;
  String _imagePath;
  bool _isSaving = false;

  String get imagePath => _imagePath;
  bool get isSaving => _isSaving;

  void setImage(String imagePath) {
    _imagePath = imagePath;
    notifyListeners();
  }

  /// Returns an error message, or null when the studio was saved.
  Future<String?> save({
    required String studioName,
    required String bio,
    required String location,
  }) async {
    _isSaving = true;
    notifyListeners();
    try {
      await _service.updateStudioProfile(
        studio: _studio,
        studioName: studioName,
        bio: bio,
        location: location,
        imagePath: _imagePath,
      );
      return null;
    } on UserProfileException catch (e) {
      return e.message;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }
}

/// ViewModel for [VendorApplicationSheet].
class VendorApplicationViewModel extends ChangeNotifier with SafeNotifier {
  VendorApplicationViewModel({
    required this._uid,
    UserProfileService? userProfileService,
  }) : _service = userProfileService ?? UserProfileService.instance;

  final String _uid;
  final UserProfileService _service;
  bool _isSubmitting = false;
  String? _errorMessage;

  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;

  /// Returns true when the application was sent.
  Future<bool> submit({
    required String studioName,
    required String bio,
    required String location,
  }) async {
    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _service.submitVendorApplication(
        uid: _uid,
        studioName: studioName.trim(),
        bio: bio.trim(),
        location: location.trim(),
      );
      return true;
    } on UserProfileException catch (e) {
      _errorMessage = e.message;
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }
}

/// ViewModel for [VendorListingsScreen].
class VendorListingsViewModel extends ChangeNotifier {
  VendorListingsViewModel({
    required String? vendorId,
    CatalogService? catalogService,
  })  : _vendorId = resolveUid(vendorId),
        _catalogService = catalogService ?? CatalogService.instance {
    _subscribe();
  }

  String _vendorId;
  final CatalogService _catalogService;
  StreamSubscription<List<CatalogListing>>? _sub;

  List<CatalogListing> _allListings = const [];
  String _selectedTab = 'All';
  bool _isLoading = true;
  bool _hasError = false;
  bool _isDeleting = false;

  static const List<String> tabs = [
    'All',
    'Physical Items',
    'Digital Patterns',
    'Hidden',
  ];

  String get selectedTab => _selectedTab;
  bool get hasAnyListings => _allListings.isNotEmpty;
  bool get isLoading => _isLoading;
  bool get hasError => _hasError;
  bool get isDeleting => _isDeleting;
  CatalogService get catalogService => _catalogService;

  List<CatalogListing> get filteredListings {
    if (_selectedTab == 'Physical Items') {
      return _allListings.where((l) => !l.isPattern).toList();
    }
    if (_selectedTab == 'Digital Patterns') {
      return _allListings.where((l) => l.isPattern).toList();
    }
    if (_selectedTab == 'Hidden') {
      return _allListings.where((l) => !l.isVisible).toList();
    }
    return _allListings;
  }

  void selectTab(String tab) {
    if (_selectedTab == tab) return;
    _selectedTab = tab;
    notifyListeners();
  }

  void updateVendorId(String? vendorId) {
    vendorId = resolveUid(vendorId);
    if (_vendorId == vendorId) return;
    _vendorId = vendorId;
    _subscribe();
  }

  void _subscribe() {
    _sub?.cancel();
    _isLoading = true;
    _hasError = false;
    _sub = _catalogService
        .watchListings(vendorId: _vendorId, includeHidden: true)
        .listen(
      (data) {
        _allListings = data;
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

  Future<String?> toggleVisibility(CatalogListing item) async {
    _isDeleting = true;
    notifyListeners();
    try {
      await _catalogService.setListingActive(
        vendorId: _vendorId,
        listing: item,
        isActive: !item.isActive,
      );
      return null;
    } on CatalogException catch (e) {
      return e.message;
    } finally {
      _isDeleting = false;
      notifyListeners();
    }
  }

  Future<String?> deleteListing(CatalogListing item) async {
    _isDeleting = true;
    notifyListeners();
    try {
      await _catalogService.deleteListing(
        vendorId: _vendorId,
        listing: item,
      );
      return null;
    } on CatalogException catch (e) {
      return e.message;
    } catch (_) {
      return 'Unable to delete listing right now.';
    } finally {
      _isDeleting = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

/// ViewModel for [NewListingScreen].
class NewListingViewModel extends ChangeNotifier {
  NewListingViewModel({
    required String? vendorId,
    required this._studioName,
    this.existingListing,
    List<VendorApplication>? studios,
    CatalogService? catalogService,
    ImageUploadService? imageUploadService,
  })  : _vendorId = resolveUid(vendorId),
        _catalogService = catalogService ?? CatalogService.instance,
        _imageUploadService =
            imageUploadService ?? ImageUploadService.instance {
    _setUpStudios(studios);
    final existing = existingListing;
    _listingType = (existing?.isPattern ?? false) ? 'Pattern' : 'Product';
    _selectedCategory = existing?.category ?? 'Amigurumi';
    _selectedDifficulty = existing?.difficulty ?? 'Beginner';
    if (existing != null) {
      if (existing.imageUrls.isNotEmpty) {
        _selectedImagePaths.addAll(
          existing.imageUrls.where(ImageSource.isValid),
        );
      } else if (ImageSource.isValid(existing.imagePath)) {
        _selectedImagePaths.add(existing.imagePath);
      }
    }
    _catSub = _catalogService.watchCategories().listen((cats) {
      _categories = cats;
      // A new listing starts on a category that really exists.
      final names = categoryNames;
      if (!isEditing && !names.contains(_selectedCategory)) {
        _selectedCategory = names.first;
      }
      notifyListeners();
    }, onError: (_) {});
  }

  static const int maxImages = 4;

  /// Set only for admins, who choose the studio a listing belongs to.
  List<({String id, String name})> _studioOptions = const [];
  String _selectedStudioId = '';

  List<({String id, String name})> get studioOptions => _studioOptions;
  String get selectedStudioId => _selectedStudioId;
  String get selectedStudioName => _studioOptions
      .firstWhere(
        (s) => s.id == _selectedStudioId,
        orElse: () => (id: _vendorId, name: _studioName),
      )
      .name;

  void _setUpStudios(List<VendorApplication>? studios) {
    final existing = existingListing;
    _selectedStudioId = existing?.vendorId ?? _vendorId;
    if (studios == null) return;
    final byId = <String, String>{
      _vendorId: _studioName,
      for (final s in studios) s.uid: s.studioName,
    };
    if (existing != null) {
      byId.putIfAbsent(existing.vendorId, () => existing.maker);
    }
    _studioOptions = [
      for (final e in byId.entries) (id: e.key, name: e.value),
    ];
  }

  void selectStudio(String id) {
    if (_selectedStudioId == id || _isSubmitting) return;
    _selectedStudioId = id;
    notifyListeners();
  }

  /// Category choices, always including the one saved on this listing.
  List<String> get categoryNames {
    final names = _categories
        .map((c) => c.name)
        .where((name) => name.isNotEmpty)
        .toList();
    if (names.isEmpty) {
      names.addAll(const ['Amigurumi', 'Wearables', 'Blankets', 'Bags']);
    }
    final saved = existingListing?.category ?? '';
    if (saved.isNotEmpty && !names.contains(saved)) names.add(saved);
    return names;
  }

  final String _vendorId;
  final String _studioName;
  final CatalogListing? existingListing;
  final CatalogService _catalogService;
  final ImageUploadService _imageUploadService;
  StreamSubscription<List<CategoryItem>>? _catSub;

  late String _listingType;
  late String _selectedCategory;
  late String _selectedDifficulty;
  final List<String> _selectedImagePaths = [];
  List<CategoryItem> _categories = const [];
  bool _isSubmitting = false;
  bool _isLoadingSteps = false;
  bool _stepsUnavailable = false;
  bool _isUploading = false;
  String? _errorMessage;

  bool get isEditing => existingListing != null;
  String get listingType => _listingType;
  String get selectedCategory => _selectedCategory;
  String get selectedDifficulty => _selectedDifficulty;
  List<String> get selectedImagePaths => List.unmodifiable(_selectedImagePaths);
  List<CategoryItem> get categories => _categories;
  bool get isSubmitting => _isSubmitting;
  bool get isUploading => _isUploading;
  bool get isLoadingSteps => _isLoadingSteps;
  String? get errorMessage => _errorMessage;

  void setListingType(String type) {
    if (_listingType == type || _isSubmitting) return;
    _listingType = type;
    notifyListeners();
  }

  void setCategory(String category) {
    if (_selectedCategory == category || _isSubmitting) return;
    _selectedCategory = category;
    notifyListeners();
  }

  void setDifficulty(String difficulty) {
    if (_selectedDifficulty == difficulty || _isSubmitting) return;
    _selectedDifficulty = difficulty;
    notifyListeners();
  }

  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    notifyListeners();
  }

  void setError(String? message) {
    _errorMessage = message;
    notifyListeners();
  }

  void toggleImagePath(String assetPath) {
    if (_selectedImagePaths.contains(assetPath)) {
      _selectedImagePaths.remove(assetPath);
    } else if (_selectedImagePaths.length < maxImages) {
      _selectedImagePaths.add(assetPath);
    }
    notifyListeners();
  }

  /// Opens the device's file dialog and adds the chosen photos.
  Future<void> uploadImages() async {
    if (_isUploading || _isSubmitting) return;
    final free = maxImages - _selectedImagePaths.length;
    if (free < 1) {
      setError('A listing can have up to $maxImages photos.');
      return;
    }
    _errorMessage = null;
    _isUploading = true;
    notifyListeners();
    try {
      final images = await _imageUploadService.pickImages(limit: free);
      for (final image in images) {
        if (!_selectedImagePaths.contains(image)) {
          _selectedImagePaths.add(image);
        }
      }
    } on ImageUploadException catch (e) {
      _errorMessage = e.message;
    } finally {
      _isUploading = false;
      notifyListeners();
    }
  }

  /// Moves a photo to the front, where it is used as the cover.
  void makeCover(int index) {
    if (index < 1 || index >= _selectedImagePaths.length) return;
    _selectedImagePaths.insert(0, _selectedImagePaths.removeAt(index));
    notifyListeners();
  }

  void removeImageAt(int index) {
    if (index < 0 || index >= _selectedImagePaths.length) return;
    _selectedImagePaths.removeAt(index);
    notifyListeners();
  }

  Future<List<PatternStepModel>> loadExistingSteps() async {
    final existing = existingListing;
    if (existing == null) return const [];
    _isLoadingSteps = true;
    notifyListeners();
    try {
      return await _catalogService.getPatternSteps(existing.id);
    } catch (_) {
      _stepsUnavailable = true;
      return const [];
    } finally {
      _isLoadingSteps = false;
      notifyListeners();
    }
  }

  Future<bool> saveListing({
    required String title,
    required String priceText,
    required String hookSize,
    required String yarnType,
    required String makingTime,
    required String instructions,
    required List<({String instruction, String tip})> rawSteps,
  }) async {
    _errorMessage = null;

    if (_selectedImagePaths.isEmpty) {
      _errorMessage =
          'Please add at least one photo from your device or the gallery.';
      notifyListeners();
      return false;
    }

    // Saving replaces all steps, so never save before they were loaded.
    if (_isLoadingSteps || _stepsUnavailable) {
      _errorMessage = _isLoadingSteps
          ? 'Still loading the pattern steps. Please try again in a moment.'
          : 'The pattern steps could not be loaded. Please reopen this listing.';
      notifyListeners();
      return false;
    }

    final parsedPrice = int.tryParse(
      priceText.replaceAll(RegExp(r'[^0-9]'), ''),
    );
    if (parsedPrice == null || parsedPrice < 0) {
      _errorMessage = 'Please enter a valid price in PKR.';
      notifyListeners();
      return false;
    }

    final isPattern = _listingType == 'Pattern';
    final nonEmptySteps = rawSteps
        .where((s) => s.instruction.trim().isNotEmpty)
        .toList();
    final totalSteps = nonEmptySteps.length;
    final steps = [
      for (var i = 0; i < totalSteps; i++)
        PatternStepModel(
          stepNumber: i + 1,
          instruction: nonEmptySteps[i].instruction.trim(),
          craftingTip: nonEmptySteps[i].tip.trim(),
        ),
    ];

    final listingPayload = CatalogListing(
      id: existingListing?.id ?? '',
      vendorId: _selectedStudioId,
      maker: _studioOptions.isNotEmpty
          ? selectedStudioName
          : (existingListing?.maker ?? _studioName),
      title: title.trim(),
      price: parsedPrice,
      rating: existingListing?.rating ?? 5.0,
      reviewsCount: existingListing?.reviewsCount ?? 0,
      imagePath: _selectedImagePaths.first,
      imageUrls: List<String>.from(_selectedImagePaths),
      category: _selectedCategory,
      hookSize: hookSize.trim().isNotEmpty ? hookSize.trim() : '3.5 mm',
      yarnType: yarnType.trim().isNotEmpty ? yarnType.trim() : 'Cotton DK',
      difficulty: _selectedDifficulty,
      makingTime: makingTime.trim().isNotEmpty
          ? makingTime.trim()
          : (isPattern ? 'Instant PDF + Guide' : '3 days'),
      instructions: instructions.trim(),
      isPattern: isPattern,
      isActive: existingListing?.isActive ?? true,
      isFavorite: existingListing?.isFavorite ?? false,
    );

    _isSubmitting = true;
    notifyListeners();

    try {
      if (isEditing) {
        await _catalogService.updateListing(
          vendorId: existingListing!.vendorId.isNotEmpty
              ? existingListing!.vendorId
              : _vendorId,
          newVendorId: _studioOptions.isNotEmpty ? _selectedStudioId : null,
          existingListing: existingListing!,
          updatedListing: listingPayload,
          steps: steps,
        );
      } else {
        await _catalogService.createListing(
          vendorId: _selectedStudioId,
          maker: selectedStudioName,
          listing: listingPayload,
          steps: steps,
        );
      }
      _isSubmitting = false;
      notifyListeners();
      return true;
    } on CatalogException catch (e) {
      _isSubmitting = false;
      _errorMessage = e.message;
      notifyListeners();
      return false;
    } catch (_) {
      _isSubmitting = false;
      _errorMessage = 'Unable to save listing right now. Please try again.';
      notifyListeners();
      return false;
    }
  }

  @override
  void dispose() {
    _catSub?.cancel();
    super.dispose();
  }
}

/// ViewModel for [VendorOrdersScreen].
class VendorOrdersViewModel extends ChangeNotifier {
  VendorOrdersViewModel({
    required String? vendorId,
    required this._studioName,
    OrderService? orderService,
  })  : _vendorId = resolveUid(vendorId),
        _orderService = orderService ?? OrderService.instance {
    _subscribe();
  }

  String _vendorId;
  String _studioName;
  final OrderService _orderService;
  StreamSubscription<List<OrderRecord>>? _sub;

  List<OrderRecord> _orders = const [];
  bool _isLoading = true;
  bool _hasError = false;
  bool _isUpdating = false;

  List<OrderRecord> get orders => _orders;
  bool get isLoading => _isLoading;
  bool get hasError => _hasError;
  bool get isUpdating => _isUpdating;

  /// What the customer pays for this studio's items in [order].
  int amountFor(OrderRecord order) =>
      order.totalForVendor(_vendorId, _studioName);

  int get pendingCount =>
      _orders.where((o) => o.status == OrderStatus.pending).length;
  int get makingCount =>
      _orders.where((o) => o.status == OrderStatus.making).length;
  int get shippedCount => _orders
      .where(
        (o) =>
            o.status == OrderStatus.shipped || o.status == OrderStatus.delivered,
      )
      .length;

  void updateScope({
    required String? vendorId,
    required String studioName,
  }) {
    vendorId = resolveUid(vendorId);
    if (_vendorId == vendorId && _studioName == studioName) return;
    _vendorId = vendorId;
    _studioName = studioName;
    _subscribe();
  }

  void _subscribe() {
    _sub?.cancel();
    _isLoading = true;
    _hasError = false;
    _sub = _orderService
        .watchVendorOrders(_vendorId, studioName: _studioName)
        .listen(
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

  Future<String?> updateOrderStatus(
    OrderRecord order,
    OrderStatus newStatus,
  ) async {
    _isUpdating = true;
    notifyListeners();
    try {
      await _orderService.updateOrderStatus(order: order, newStatus: newStatus);
      return null;
    } on OrderException catch (e) {
      return e.message;
    } catch (_) {
      return 'Unable to update order status.';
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
