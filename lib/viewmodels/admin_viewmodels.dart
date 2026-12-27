import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/app_models.dart';
import '../models/catalog_models.dart';
import '../models/marketplace_models.dart';
import '../models/user_profile.dart';
import '../services/admin_service.dart';
import '../services/demo_data_seeder_service.dart';
import '../services/order_service.dart';
import '../utils/screen_catalog.dart';
import 'view_model_support.dart';

/// ViewModel for [AdminPanelScreen].
class AdminPanelViewModel extends ChangeNotifier {
  AdminPanelViewModel({
    required String? adminUid,
    AdminService? adminService,
    DemoDataSeederService? demoSeederService,
  })  : _adminUid = resolveUid(adminUid),
        _adminService = adminService ?? AdminService.instance,
        _demoSeeder = demoSeederService ?? DemoDataSeederService.instance {
    _subscribe();
    _watchTickets();
    initDemoDataOnce();
  }

  final String _adminUid;
  final AdminService _adminService;
  final DemoDataSeederService _demoSeeder;

  StreamSubscription<List<OrderRecord>>? _ordersSub;
  StreamSubscription<List<VendorApplication>>? _vendorsSub;
  StreamSubscription<List<UserProfile>>? _usersSub;

  List<OrderRecord> _orders = const [];
  List<VendorApplication> _vendors = const [];
  List<UserProfile> _users = const [];
  int _openTicketCount = 0;
  StreamSubscription<List<SupportTicket>>? _ticketsSub;
  bool _isUpdatingVendor = false;

  AdminService get adminService => _adminService;
  bool get isUpdatingVendor => _isUpdatingVendor;
  int get openTicketCount => _openTicketCount;
  int get totalOrders => _orders.length;

  int get totalSales => _orders
      .where((o) => o.status != OrderStatus.cancelled)
      .fold<int>(0, (sum, o) => sum + o.totalAmount);

  /// Sales of the current week, Monday to Sunday.
  List<int> get dailySalesTotals {
    final dailyTotals = List<int>.filled(7, 0);
    final now = DateTime.now();
    final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));
    final nextMonday = DateTime(monday.year, monday.month, monday.day + 7);
    for (final o in _orders) {
      if (o.status == OrderStatus.cancelled) continue;
      final dt = (o.createdAt ?? now).toLocal();
      if (dt.isBefore(monday) || !dt.isBefore(nextMonday)) continue;
      final idx = (dt.weekday - 1).clamp(0, 6);
      dailyTotals[idx] += o.totalAmount;
    }
    return dailyTotals;
  }

  int get maxDailySales =>
      dailySalesTotals.fold<int>(1, (a, b) => a > b ? a : b);

  List<VendorApplication> get pendingApprovals =>
      _vendors.where((v) => v.isPending).toList();

  int get activeVendorCount => _vendors.where((v) => v.isActive).length;

  int get customerCount =>
      _users.where((u) => u.role == AppRole.customer).length;

  void _subscribe() {
    _ordersSub = _adminService.watchAllOrders().listen((data) {
      _orders = data;
      notifyListeners();
    }, onError: (_) {});

    _vendorsSub = _adminService.watchVendors().listen((data) {
      _vendors = data;
      notifyListeners();
    }, onError: (_) {});

    _usersSub = _adminService.watchUsers().listen((data) {
      _users = data;
      notifyListeners();
    }, onError: (_) {});
  }

  void _watchTickets() {
    _ticketsSub = _adminService.watchSupportTickets().listen((data) {
      _openTicketCount = data.where((t) => t.isOpen).length;
      notifyListeners();
    }, onError: (_) {});
  }

  Future<void> initDemoDataOnce() async {
    if (_adminUid.isEmpty || !_demoSeeder.isAvailable) return;
    try {
      await _demoSeeder.ensureDemoDataInitialized(adminUid: _adminUid);
    } catch (_) {
      // Non-blocking background initialization.
    }
  }

  Future<String?> approveVendor(VendorApplication vendor) async {
    _isUpdatingVendor = true;
    notifyListeners();
    try {
      await _adminService.approveVendor(vendor);
      await initDemoDataOnce();
      return null;
    } on AdminException catch (e) {
      return e.message;
    } finally {
      _isUpdatingVendor = false;
      notifyListeners();
    }
  }

  Future<String?> rejectVendor(VendorApplication vendor) async {
    _isUpdatingVendor = true;
    notifyListeners();
    try {
      await _adminService.suspendOrRejectVendor(vendor);
      return null;
    } on AdminException catch (e) {
      return e.message;
    } finally {
      _isUpdatingVendor = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _ordersSub?.cancel();
    _vendorsSub?.cancel();
    _usersSub?.cancel();
    _ticketsSub?.cancel();
    super.dispose();
  }
}

/// ViewModel for [VendorManagementScreen].
class VendorManagementViewModel extends ChangeNotifier {
  VendorManagementViewModel({AdminService? adminService})
      : _adminService = adminService ?? AdminService.instance {
    _sub = _adminService.watchVendors().listen(
      (data) {
        _allVendors = data;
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

  final AdminService _adminService;
  StreamSubscription<List<VendorApplication>>? _sub;

  static const List<String> filters = ['All', 'Active', 'Pending', 'Suspended'];

  List<VendorApplication> _allVendors = const [];
  String _selectedFilter = 'All';
  String _searchQuery = '';
  bool _isLoading = true;
  bool _hasError = false;
  bool _isUpdating = false;

  String get selectedFilter => _selectedFilter;
  bool get isLoading => _isLoading;
  bool get hasError => _hasError;
  bool get isUpdating => _isUpdating;

  int get activeCount => _allVendors.where((v) => v.isActive).length;
  int get pendingCount => _allVendors.where((v) => v.isPending).length;

  List<VendorApplication> get filteredVendors {
    final q = _searchQuery.trim().toLowerCase();
    return _allVendors.where((v) {
      final matchesFilter = _selectedFilter == 'All' ||
          v.status.toLowerCase() == _selectedFilter.toLowerCase();
      final matchesSearch = q.isEmpty ||
          v.studioName.toLowerCase().contains(q) ||
          v.location.toLowerCase().contains(q);
      return matchesFilter && matchesSearch;
    }).toList();
  }

  void setFilter(String filter) {
    if (_selectedFilter == filter) return;
    _selectedFilter = filter;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    notifyListeners();
  }

  Future<String?> approveVendor(VendorApplication vendor) async {
    _isUpdating = true;
    notifyListeners();
    try {
      await _adminService.approveVendor(vendor);
      return null;
    } on AdminException catch (e) {
      return e.message;
    } finally {
      _isUpdating = false;
      notifyListeners();
    }
  }

  Future<String?> suspendVendor(VendorApplication vendor) async {
    _isUpdating = true;
    notifyListeners();
    try {
      await _adminService.suspendOrRejectVendor(vendor);
      return null;
    } on AdminException catch (e) {
      return e.message;
    } finally {
      _isUpdating = false;
      notifyListeners();
    }
  }

  /// Runs an admin action; returns an error message or null on success.
  Future<String?> _run(Future<void> Function() action) async {
    _isUpdating = true;
    notifyListeners();
    try {
      await action();
      return null;
    } on AdminException catch (e) {
      return e.message;
    } finally {
      _isUpdating = false;
      notifyListeners();
    }
  }

  Future<String?> updateVendor(
    VendorApplication vendor, {
    required String studioName,
    required String bio,
    required String location,
  }) =>
      _run(() async => _adminService.updateVendorProfile(
            vendor: vendor,
            studioName: studioName,
            bio: bio,
            location: location,
          ));

  Future<String?> deleteVendor(VendorApplication vendor) =>
      _run(() => _adminService.deleteVendor(vendor));

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

/// ViewModel for [AdminUsersScreen].
class AdminUsersViewModel extends ChangeNotifier {
  AdminUsersViewModel({AdminService? adminService})
      : _adminService = adminService ?? AdminService.instance {
    _sub = _adminService.watchUsers().listen((data) {
      _users = data;
      _isLoading = false;
      _hasError = false;
      notifyListeners();
    }, onError: (_) {
      _isLoading = false;
      _hasError = true;
      notifyListeners();
    });
  }

  final AdminService _adminService;
  StreamSubscription<List<UserProfile>>? _sub;

  List<UserProfile> _users = const [];
  String _searchQuery = '';
  String _roleFilter = 'All';
  bool _isLoading = true;
  bool _hasError = false;
  bool _isUpdating = false;

  String get roleFilter => _roleFilter;
  bool get isLoading => _isLoading;
  bool get hasError => _hasError;
  bool get isUpdating => _isUpdating;

  List<UserProfile> get filteredUsers {
    final query = _searchQuery.trim().toLowerCase();
    return _users.where((u) {
      if (_roleFilter != 'All' &&
          UserProfile.roleToString(u.role) != _roleFilter) {
        return false;
      }
      if (query.isEmpty) return true;
      return u.name.toLowerCase().contains(query) ||
          u.email.toLowerCase().contains(query) ||
          u.city.toLowerCase().contains(query);
    }).toList();
  }

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    notifyListeners();
  }

  void setRoleFilter(String role) {
    if (_roleFilter == role) return;
    _roleFilter = role;
    notifyListeners();
  }

  Future<String?> toggleUserRole(UserProfile user) async {
    if (user.role == AppRole.admin) return null;
    final targetRole =
        user.role == AppRole.vendor ? AppRole.customer : AppRole.vendor;
    _isUpdating = true;
    notifyListeners();
    try {
      await _adminService.setUserRole(uid: user.uid, newRole: targetRole);
      return null;
    } on AdminException catch (e) {
      return e.message;
    } finally {
      _isUpdating = false;
      notifyListeners();
    }
  }

  /// Runs an admin action; returns an error message or null on success.
  Future<String?> _run(Future<void> Function() action) async {
    _isUpdating = true;
    notifyListeners();
    try {
      await action();
      return null;
    } on AdminException catch (e) {
      return e.message;
    } finally {
      _isUpdating = false;
      notifyListeners();
    }
  }

  Future<String?> updateDetails(
    UserProfile user, {
    required String name,
    required String phone,
    required String city,
    required String bio,
  }) =>
      _run(() async => _adminService.updateUserDetails(
            uid: user.uid,
            name: name,
            phone: phone,
            city: city,
            bio: bio,
          ));

  Future<String?> setBlocked(UserProfile user, bool blocked) =>
      _run(() async => _adminService.setUserBlocked(user, blocked));

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

/// ViewModel for [AdminCatalogModerationScreen].
class AdminCatalogModerationViewModel extends ChangeNotifier {
  AdminCatalogModerationViewModel({AdminService? adminService})
      : _adminService = adminService ?? AdminService.instance {
    _sub = _adminService.watchAllListings().listen((data) {
      _listings = data;
      _isLoading = false;
      _hasError = false;
      notifyListeners();
    }, onError: (_) {
      _isLoading = false;
      _hasError = true;
      notifyListeners();
    });
    _vendorsSub = _adminService.watchVendors().listen((data) {
      _activeVendors = data.where((v) => v.isActive).toList();
      notifyListeners();
    }, onError: (_) {});
  }

  final AdminService _adminService;
  StreamSubscription<List<CatalogListing>>? _sub;

  static const List<String> filters = [
    'All',
    'Products',
    'Patterns',
    'Hidden',
  ];

  StreamSubscription<List<VendorApplication>>? _vendorsSub;
  List<VendorApplication> _activeVendors = const [];
  List<CatalogListing> _listings = const [];
  String _searchQuery = '';
  String _typeFilter = 'All';
  bool _isLoading = true;
  bool _hasError = false;
  bool _isUpdating = false;

  String get typeFilter => _typeFilter;
  bool get isLoading => _isLoading;
  bool get hasError => _hasError;
  bool get isUpdating => _isUpdating;

  List<CatalogListing> get filteredListings {
    final q = _searchQuery.trim().toLowerCase();
    return _listings.where((l) {
      if (!'${l.title} ${l.maker} ${l.category}'.toLowerCase().contains(q)) {
        return false;
      }
      if (_typeFilter == 'Products') return !l.isPattern;
      if (_typeFilter == 'Patterns') return l.isPattern;
      if (_typeFilter == 'Hidden') return !l.isVisible;
      return true;
    }).toList();
  }

  /// Studios an admin can publish a listing for.
  List<VendorApplication> get activeVendors => _activeVendors;

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void setTypeFilter(String filter) {
    if (_typeFilter == filter) return;
    _typeFilter = filter;
    notifyListeners();
  }

  Future<String?> toggleVisibility(CatalogListing item) async {
    _isUpdating = true;
    notifyListeners();
    try {
      await _adminService.setListingActive(
        productId: item.id,
        isActive: !item.isActive || item.hiddenByAdmin,
      );
      return null;
    } on AdminException catch (e) {
      return e.message;
    } finally {
      _isUpdating = false;
      notifyListeners();
    }
  }

  Future<String?> deleteListing(CatalogListing item) async {
    _isUpdating = true;
    notifyListeners();
    try {
      await _adminService.deleteListing(item.id);
      return null;
    } on AdminException catch (e) {
      return e.message;
    } finally {
      _isUpdating = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _vendorsSub?.cancel();
    super.dispose();
  }
}

/// ViewModel for [AdminOrdersScreen].
class AdminOrdersViewModel extends ChangeNotifier {
  AdminOrdersViewModel({
    AdminService? adminService,
    OrderService? orderService,
  })  : _adminService = adminService ?? AdminService.instance,
        _orderService = orderService ?? OrderService.instance {
    _sub = _adminService.watchAllOrders().listen((data) {
      _orders = data;
      _isLoading = false;
      _hasError = false;
      notifyListeners();
    }, onError: (_) {
      _isLoading = false;
      _hasError = true;
      notifyListeners();
    });
  }

  final AdminService _adminService;
  final OrderService _orderService;
  StreamSubscription<List<OrderRecord>>? _sub;

  List<OrderRecord> _orders = const [];
  String _statusFilter = 'All';
  String _searchQuery = '';
  bool _isLoading = true;
  bool _hasError = false;
  bool _isUpdating = false;

  String get statusFilter => _statusFilter;
  bool get isLoading => _isLoading;
  bool get hasError => _hasError;
  bool get isUpdating => _isUpdating;
  OrderService get orderService => _orderService;

  List<OrderRecord> get filteredOrders {
    final q = _searchQuery.trim().toLowerCase();
    return _orders.where((o) {
      if (_statusFilter != 'All' &&
          o.statusLabel.toLowerCase() != _statusFilter.toLowerCase()) {
        return false;
      }
      return '${o.orderNumber} ${o.customerName} ${o.makerNames.join(' ')} ${o.city}'
          .toLowerCase()
          .contains(q);
    }).toList();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  Future<String?> deleteOrder(OrderRecord order) async {
    _isUpdating = true;
    notifyListeners();
    try {
      await _adminService.deleteOrder(order.id);
      return null;
    } on AdminException catch (e) {
      return e.message;
    } finally {
      _isUpdating = false;
      notifyListeners();
    }
  }

  void setStatusFilter(String filter) {
    if (_statusFilter == filter) return;
    _statusFilter = filter;
    notifyListeners();
  }

  Future<String?> setOrderStatus(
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

/// ViewModel for [AdminCategoriesScreen].
class AdminCategoriesViewModel extends ChangeNotifier {
  AdminCategoriesViewModel({AdminService? adminService})
      : _adminService = adminService ?? AdminService.instance {
    _sub = _adminService.watchCategories().listen((data) {
      _categories = data;
      _isLoading = false;
      _hasError = false;
      notifyListeners();
    }, onError: (_) {
      _isLoading = false;
      _hasError = true;
      notifyListeners();
    });
  }

  final AdminService _adminService;
  StreamSubscription<List<CategoryItem>>? _sub;

  List<CategoryItem> _categories = const [];
  bool _isLoading = true;
  bool _hasError = false;
  bool _isMutating = false;

  List<CategoryItem> get categories => _categories;
  bool get isLoading => _isLoading;
  bool get hasError => _hasError;
  bool get isMutating => _isMutating;

  Future<String?> saveCategory({
    String? existingId,
    required String name,
    required String imagePath,
    required int order,
  }) async {
    _isMutating = true;
    notifyListeners();
    try {
      await _adminService.saveCategory(
        existingId: existingId,
        name: name,
        imagePath: imagePath,
        order: order,
      );
      return null;
    } on AdminException catch (e) {
      return e.message;
    } finally {
      _isMutating = false;
      notifyListeners();
    }
  }

  Future<String?> deleteCategory(CategoryItem cat) async {
    _isMutating = true;
    notifyListeners();
    try {
      await _adminService.deleteCategory(cat.id);
      return null;
    } on AdminException catch (e) {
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
