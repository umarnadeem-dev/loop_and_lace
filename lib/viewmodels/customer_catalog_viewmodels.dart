import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/app_models.dart';
import '../models/catalog_models.dart';
import '../models/marketplace_models.dart';
import '../services/cart_wishlist_service.dart';
import '../services/catalog_service.dart';
import '../services/engagement_service.dart';
import 'view_model_support.dart';

Future<ActionResult> _toggleFavorite(
  CartWishlistService service,
  String uid,
  ProductItem product,
) async {
  try {
    final added = await service.toggleFavorite(uid: uid, product: product);
    return (
      message: added
          ? '${product.title} saved to wishlist'
          : '${product.title} removed from wishlist',
      isError: false,
    );
  } on CartWishlistException catch (e) {
    return (message: e.message, isError: true);
  }
}

/// ViewModel for [CustomerHomeScreen].
class CustomerHomeViewModel extends ChangeNotifier {
  CustomerHomeViewModel({
    required String? uid,
    CatalogService? catalogService,
    CartWishlistService? cartWishlistService,
  })  : _uid = resolveUid(uid),
        _catalogService = catalogService ?? CatalogService.instance,
        _cartWishlistService =
            cartWishlistService ?? CartWishlistService.instance {
    _subscribeCatalog();
    _subscribeFavorites();
  }

  String _uid;
  final CatalogService _catalogService;
  final CartWishlistService _cartWishlistService;

  StreamSubscription<List<CategoryItem>>? _catSub;
  StreamSubscription<List<CatalogListing>>? _prodSub;
  StreamSubscription<Set<String>>? _favSub;

  List<CategoryItem> _categories = const [];
  List<CatalogListing> _products = const [];
  Set<String> _favoriteIds = const {};
  String _selectedCategory = 'All';
  String _searchQuery = '';
  bool _isLoadingProducts = true;
  bool _hasProductsError = false;

  List<CategoryItem> get categories => _categories;
  Set<String> get favoriteIds => _favoriteIds;
  String get selectedCategory => _selectedCategory;
  String get searchQuery => _searchQuery;
  bool get isLoadingProducts => _isLoadingProducts;
  bool get hasProductsError => _hasProductsError;

  List<String> get categoryChips => [
        'All',
        ..._categories.map((c) => c.name).where((n) => n.isNotEmpty),
      ];

  List<ProductItem> get filteredProducts {
    final q = _searchQuery.trim().toLowerCase();
    return _products
        .map((c) => c.toProductItem())
        .where((p) {
          final matchesCategory = _selectedCategory == 'All' ||
              p.category.toLowerCase() == _selectedCategory.toLowerCase();
          final matchesQuery = q.isEmpty ||
              p.title.toLowerCase().contains(q) ||
              p.maker.toLowerCase().contains(q) ||
              p.category.toLowerCase().contains(q);
          return matchesCategory && matchesQuery;
        })
        .toList();
  }

  void selectCategory(String category) {
    if (_selectedCategory == category) return;
    _selectedCategory = category;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    notifyListeners();
  }

  void updateUid(String? uid) {
    uid = resolveUid(uid);
    if (_uid == uid) return;
    _uid = uid;
    _subscribeFavorites();
  }

  void _subscribeCatalog() {
    _catSub?.cancel();
    _prodSub?.cancel();
    _isLoadingProducts = true;
    _hasProductsError = false;

    _catSub = _catalogService.watchCategories().listen((data) {
      _categories = data;
      notifyListeners();
    }, onError: (_) {});

    _prodSub = _catalogService.watchListings(isPattern: false).listen(
      (data) {
        _products = data;
        _isLoadingProducts = false;
        _hasProductsError = false;
        notifyListeners();
      },
      onError: (_) {
        _isLoadingProducts = false;
        _hasProductsError = true;
        notifyListeners();
      },
    );
  }

  void _subscribeFavorites() {
    _favSub?.cancel();
    _favSub = _cartWishlistService.watchFavoriteIds(_uid).listen((ids) {
      _favoriteIds = ids;
      notifyListeners();
    }, onError: (_) {});
  }

  Future<ActionResult?> toggleFavorite(ProductItem product) async {
    if (_uid.isEmpty || !_cartWishlistService.isAvailable) {
      product.isFavorite = !product.isFavorite;
      notifyListeners();
      return null;
    }
    return _toggleFavorite(_cartWishlistService, _uid, product);
  }

  @override
  void dispose() {
    _catSub?.cancel();
    _prodSub?.cancel();
    _favSub?.cancel();
    super.dispose();
  }
}

/// ViewModel for [CollectionExploreScreen].
class CollectionExploreViewModel extends ChangeNotifier {
  CollectionExploreViewModel({
    required String? uid,
    CatalogService? catalogService,
    CartWishlistService? cartWishlistService,
  })  : _uid = resolveUid(uid),
        _catalogService = catalogService ?? CatalogService.instance,
        _cartWishlistService =
            cartWishlistService ?? CartWishlistService.instance {
    _listingsSub = _catalogService.watchListings().listen(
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
    _favSub = _cartWishlistService.watchFavoriteIds(_uid).listen((ids) {
      _favoriteIds = ids;
      notifyListeners();
    }, onError: (_) {});
  }

  final String _uid;
  final CatalogService _catalogService;
  final CartWishlistService _cartWishlistService;

  StreamSubscription<List<CatalogListing>>? _listingsSub;
  StreamSubscription<Set<String>>? _favSub;

  static const List<String> filters = ['All', 'Handmade', 'Patterns'];

  List<CatalogListing> _allListings = const [];
  Set<String> _favoriteIds = const {};
  String _selectedFilter = 'All';
  bool _isLoading = true;
  bool _hasError = false;

  String get selectedFilter => _selectedFilter;
  Set<String> get favoriteIds => _favoriteIds;
  bool get isLoading => _isLoading;
  bool get hasError => _hasError;

  List<ProductItem> get filteredItems {
    return _allListings.where((item) {
      if (_selectedFilter == 'Handmade') return !item.isPattern;
      if (_selectedFilter == 'Patterns') return item.isPattern;
      return true;
    }).map((e) => e.toProductItem()).toList();
  }

  void selectFilter(String filter) {
    if (_selectedFilter == filter) return;
    _selectedFilter = filter;
    notifyListeners();
  }

  Future<ActionResult?> toggleFavorite(ProductItem product) async {
    if (_uid.isEmpty || !_cartWishlistService.isAvailable) {
      product.isFavorite = !product.isFavorite;
      notifyListeners();
      return null;
    }
    return _toggleFavorite(_cartWishlistService, _uid, product);
  }

  @override
  void dispose() {
    _listingsSub?.cancel();
    _favSub?.cancel();
    super.dispose();
  }
}

/// ViewModel for [PatternLibraryScreen].
class PatternLibraryViewModel extends ChangeNotifier {
  String _searchQuery = '';

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  PatternLibraryViewModel({CatalogService? catalogService})
      : _catalogService = catalogService ?? CatalogService.instance {
    _sub = _catalogService.watchListings(isPattern: true).listen(
      (data) {
        _patterns = data;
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

  final CatalogService _catalogService;
  StreamSubscription<List<CatalogListing>>? _sub;

  static const List<String> difficulties = [
    'All',
    'Beginner',
    'Intermediate',
    'Advanced',
  ];

  List<CatalogListing> _patterns = const [];
  String _selectedDifficulty = 'All';
  bool _isLoading = true;
  bool _hasError = false;

  String get selectedDifficulty => _selectedDifficulty;
  bool get isLoading => _isLoading;
  bool get hasError => _hasError;

  List<ProductItem> get filteredPatterns {
    return _patterns
        .map((c) => c.toProductItem())
        .where(
          (p) =>
              _selectedDifficulty == 'All' ||
              p.difficulty.toLowerCase() == _selectedDifficulty.toLowerCase(),
        )
        .where(
          (p) => '${p.title} ${p.maker} ${p.category}'
              .toLowerCase()
              .contains(_searchQuery.trim().toLowerCase()),
        )
        .toList();
  }

  void selectDifficulty(String difficulty) {
    if (_selectedDifficulty == difficulty) return;
    _selectedDifficulty = difficulty;
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

/// ViewModel for [PatternDetailScreen].
class PatternDetailViewModel extends ChangeNotifier {
  PatternDetailViewModel({
    required String? uid,
    required this._product,
    required int initialStep,
    CatalogService? catalogService,
    CartWishlistService? cartWishlistService,
    EngagementService? engagementService,
  })  : _uid = resolveUid(uid),
        _initialStep = initialStep,
        _currentStep = initialStep < 1 ? 1 : initialStep,
        _catalogService = catalogService ?? CatalogService.instance,
        _cartWishlistService =
            cartWishlistService ?? CartWishlistService.instance,
        _engagementService = engagementService ?? EngagementService.instance {
    _subscribe();
    loadSavedProgress();
  }

  String _uid;
  ProductItem _product;
  final int _initialStep;
  final CatalogService _catalogService;
  final CartWishlistService _cartWishlistService;
  final EngagementService _engagementService;

  StreamSubscription<List<PatternStepModel>>? _stepsSub;
  StreamSubscription<Set<String>>? _favSub;
  StreamSubscription<List<ProductReview>>? _reviewsSub;

  static const List<String> swatchNames = [
    'Blush Pink',
    'Sage Green',
    'Cream',
    'Mustard',
  ];

  int _currentStep;
  int _selectedColorIndex = 0;
  bool _isAddingToCart = false;
  List<PatternStepModel> _steps = const [];
  Set<String> _favoriteIds = const {};
  List<ProductReview> _reviews = const [];

  int get currentStep => _currentStep;
  int get selectedColorIndex => _selectedColorIndex;
  bool get isAddingToCart => _isAddingToCart;
  List<PatternStepModel> get steps => _steps;
  bool get isFavorite => _favoriteIds.contains(_product.id);

  StreamSubscription<List<CatalogListing>>? _listingSub;
  CatalogListing? _listing;

  /// The product as it is now; wishlists only keep an older copy.
  ProductItem get product => _listing?.toProductItem() ?? _product;

  List<String> get images {
    final all = _listing?.imageUrls ?? const <String>[];
    return all.isNotEmpty ? all : [_product.imagePath];
  }

  String get description => _listing?.instructions ?? '';
  String get makingTime => _listing?.makingTime ?? '';
  List<ProductReview> get reviews => _reviews;

  void selectColor(int index) {
    if (_selectedColorIndex == index) return;
    _selectedColorIndex = index;
    notifyListeners();
  }

  void updateScope({required String? uid, required ProductItem product}) {
    uid = resolveUid(uid);
    if (_uid == uid && _product.id == product.id) return;
    _uid = uid;
    _product = product;
    _subscribe();
    loadSavedProgress();
  }

  void _subscribe() {
    _stepsSub?.cancel();
    _favSub?.cancel();
    _reviewsSub?.cancel();
    _listingSub?.cancel();
    _listing = null;

    _listingSub = _catalogService.watchListings().listen((data) {
      final matches = data.where((l) => l.id == _product.id);
      _listing = matches.isEmpty ? null : matches.first;
      notifyListeners();
    }, onError: (_) {});

    _stepsSub = _catalogService.watchPatternSteps(_product.id).listen((data) {
      _steps = data;
      notifyListeners();
    }, onError: (_) {});

    _favSub = _cartWishlistService.watchFavoriteIds(_uid).listen((ids) {
      _favoriteIds = ids;
      notifyListeners();
    }, onError: (_) {});

    _reviewsSub =
        _engagementService.watchReviews(productId: _product.id).listen((data) {
      _reviews = data;
      notifyListeners();
    }, onError: (_) {});
  }

  Future<void> loadSavedProgress() async {
    if (_uid.isEmpty || !_cartWishlistService.isAvailable) return;
    final saved = await _cartWishlistService.getPatternProgress(
      uid: _uid,
      productId: _product.id,
    );
    if (saved != null && saved > 0 && _initialStep == 1) {
      _currentStep = saved;
      notifyListeners();
    }
  }

  Future<void> updateStep(int nextStep, int totalSteps) async {
    _currentStep = nextStep;
    notifyListeners();
    await _cartWishlistService.savePatternProgress(
      uid: _uid,
      productId: _product.id,
      currentStep: nextStep,
      totalSteps: totalSteps,
    );
  }

  Future<ActionResult?> toggleFavorite() async {
    if (_uid.isEmpty || !_cartWishlistService.isAvailable) return null;
    return _toggleFavorite(_cartWishlistService, _uid, product);
  }

  Future<String?> addToCart() async {
    if (_uid.isEmpty || !_cartWishlistService.isAvailable) {
      return 'Please sign in to add items to your cart.';
    }
    _isAddingToCart = true;
    notifyListeners();
    try {
      await _cartWishlistService.addToCart(
        uid: _uid,
        product: product,
        selectedColor: swatchNames[_selectedColorIndex],
      );
      return null;
    } on CartWishlistException catch (e) {
      return e.message;
    } finally {
      _isAddingToCart = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _stepsSub?.cancel();
    _favSub?.cancel();
    _reviewsSub?.cancel();
    _listingSub?.cancel();
    super.dispose();
  }
}

/// ViewModel for [WishlistScreen].
class WishlistViewModel extends ChangeNotifier {
  WishlistViewModel({
    required String? uid,
    CartWishlistService? cartWishlistService,
  })  : _uid = resolveUid(uid),
        _service = cartWishlistService ?? CartWishlistService.instance {
    _subscribe();
  }

  String _uid;
  final CartWishlistService _service;
  StreamSubscription<List<ProductItem>>? _sub;

  List<ProductItem> _items = const [];
  bool _isLoading = true;
  bool _hasError = false;
  String? _busyProductId;

  List<ProductItem> get items => _items;
  bool get isLoading => _isLoading;
  bool get hasError => _hasError;
  String? get busyProductId => _busyProductId;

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
    _sub = _service.watchWishlist(_uid).listen(
      (data) {
        _items = data;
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

  Future<String?> removeFavorite(ProductItem product) async {
    _busyProductId = product.id;
    notifyListeners();
    try {
      await _service.removeFromWishlist(uid: _uid, productId: product.id);
      return null;
    } on CartWishlistException catch (e) {
      return e.message;
    } finally {
      _busyProductId = null;
      notifyListeners();
    }
  }

  Future<String?> addToCart(ProductItem product) async {
    _busyProductId = product.id;
    notifyListeners();
    try {
      await _service.addToCart(uid: _uid, product: product);
      return null;
    } on CartWishlistException catch (e) {
      return e.message;
    } finally {
      _busyProductId = null;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
