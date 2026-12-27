import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/app_models.dart';
import '../models/marketplace_models.dart';
import '../models/user_profile.dart';
import '../services/admin_service.dart';
import '../utils/screen_catalog.dart';

/// Shared loading, error, and saving state of the admin list screens.
abstract class AdminListViewModel<T> extends ChangeNotifier {
  AdminListViewModel({AdminService? adminService})
    : service = adminService ?? AdminService.instance {
    _sub = watch().listen(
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

  @protected
  final AdminService service;
  StreamSubscription<List<T>>? _sub;

  List<T> _items = const [];
  String _filter = 'All';
  String _query = '';
  bool _isLoading = true;
  bool _hasError = false;
  bool _isUpdating = false;

  List<String> get filters;
  String get filter => _filter;
  bool get isLoading => _isLoading;
  bool get hasError => _hasError;
  bool get isUpdating => _isUpdating;

  @protected
  Stream<List<T>> watch();

  @protected
  bool matchesFilter(T item, String filter);

  @protected
  String searchText(T item);

  List<T> get visibleItems {
    final query = _query.trim().toLowerCase();
    return _items
        .where((i) => _filter == 'All' || matchesFilter(i, _filter))
        .where((i) => searchText(i).toLowerCase().contains(query))
        .toList();
  }

  void setFilter(String value) {
    _filter = value;
    notifyListeners();
  }

  void setQuery(String value) {
    _query = value;
    notifyListeners();
  }

  /// Runs an admin action; returns an error message or null on success.
  Future<String?> run(Future<void> Function() action) async {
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

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

class AdminReviewsViewModel extends AdminListViewModel<ProductReview> {
  AdminReviewsViewModel({super.adminService});

  @override
  List<String> get filters => const [
    'All',
    '1-2 stars',
    '3 stars',
    '4-5 stars',
  ];

  @override
  Stream<List<ProductReview>> watch() => service.watchReviews();

  @override
  bool matchesFilter(ProductReview item, String filter) => switch (filter) {
    '1-2 stars' => item.rating < 3,
    '3 stars' => item.rating >= 3 && item.rating < 4,
    _ => item.rating >= 4,
  };

  @override
  String searchText(ProductReview item) =>
      '${item.productTitle} ${item.makerName} ${item.userName} ${item.comment}';

  Future<String?> delete(ProductReview review) =>
      run(() => service.deleteReview(review));
}

class AdminRequestsViewModel extends AdminListViewModel<CustomOrderRecord> {
  AdminRequestsViewModel({super.adminService}) {
    _vendorsSub = service.watchVendors().listen((data) {
      _activeVendors = data.where((v) => v.isActive).toList();
      notifyListeners();
    }, onError: (_) {});
  }

  StreamSubscription<List<VendorApplication>>? _vendorsSub;
  List<VendorApplication> _activeVendors = const [];
  List<VendorApplication> get activeVendors => _activeVendors;

  @override
  List<String> get filters => const [
    'All',
    'Reviewing',
    'Quote Ready',
    'In Making',
    'Completed',
    'Declined',
  ];

  @override
  Stream<List<CustomOrderRecord>> watch() => service.watchCustomRequests();

  @override
  bool matchesFilter(CustomOrderRecord item, String filter) =>
      item.statusLabel == filter;

  @override
  String searchText(CustomOrderRecord item) =>
      '${item.title} ${item.customerName} ${item.makerName} ${item.category}';

  Future<String?> assign(CustomOrderRecord item, VendorApplication vendor) =>
      run(() => service.assignCustomRequest(item, vendor));

  Future<String?> setStatus(
    CustomOrderRecord item,
    CustomRequestStatus status,
  ) => run(() => service.setCustomRequestStatus(item, status));

  Future<String?> delete(CustomOrderRecord item) =>
      run(() => service.deleteCustomRequest(item.id));

  @override
  void dispose() {
    _vendorsSub?.cancel();
    super.dispose();
  }
}

class AdminTicketsViewModel extends AdminListViewModel<SupportTicket> {
  AdminTicketsViewModel({super.adminService});

  @override
  List<String> get filters => const ['All', 'Open', 'Resolved'];

  @override
  Stream<List<SupportTicket>> watch() => service.watchSupportTickets();

  @override
  bool matchesFilter(SupportTicket item, String filter) =>
      item.isOpen == (filter == 'Open');

  @override
  String searchText(SupportTicket item) =>
      '${item.email} ${item.message} ${item.adminReply}';

  Future<String?> reply(SupportTicket ticket, String text) =>
      run(() async => service.replyToTicket(ticket, text));

  Future<String?> setOpen(SupportTicket ticket, bool open) =>
      run(() => service.setTicketOpen(ticket, open));

  Future<String?> delete(SupportTicket ticket) =>
      run(() => service.deleteTicket(ticket.id));
}

class AdminAnnouncementViewModel extends ChangeNotifier {
  AdminAnnouncementViewModel({AdminService? adminService})
    : _service = adminService ?? AdminService.instance;

  final AdminService _service;

  static const Map<String, AppRole?> audiences = {
    'Everyone': null,
    'Customers': AppRole.customer,
    'Vendors': AppRole.vendor,
  };

  String _audience = 'Everyone';
  bool _isSending = false;

  String get audience => _audience;
  bool get isSending => _isSending;

  void setAudience(String value) {
    _audience = value;
    notifyListeners();
  }

  Future<({int sent, String? error})> send(String title, String message) async {
    _isSending = true;
    notifyListeners();
    try {
      final sent = await _service.sendAnnouncement(
        title: title,
        message: message,
        audience: audiences[_audience],
      );
      return (sent: sent, error: null);
    } on AdminException catch (e) {
      return (sent: 0, error: e.message);
    } finally {
      _isSending = false;
      notifyListeners();
    }
  }
}
