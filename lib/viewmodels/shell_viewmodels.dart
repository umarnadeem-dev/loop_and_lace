import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/marketplace_models.dart';
import '../models/user_profile.dart';
import '../services/auth_service.dart';
import '../services/cart_wishlist_service.dart';
import '../services/catalog_service.dart';
import '../services/user_profile_service.dart';
import '../utils/screen_catalog.dart';
import 'view_model_support.dart';

/// ViewModel for [AuthGate].
class AuthGateViewModel extends ChangeNotifier {
  AuthGateViewModel({
    AuthService? authService,
    UserProfileService? userProfileService,
  })  : _authService = authService ?? AuthService.instance,
        _userProfileService =
            userProfileService ?? UserProfileService.instance {
    _userSub = _authService.userChanges.listen(
      _onUserChanged,
      onError: (_) => _onUserChanged(null),
    );
  }

  final AuthService _authService;
  final UserProfileService _userProfileService;
  StreamSubscription<User?>? _userSub;
  StreamSubscription<UserProfile>? _profileSub;
  bool _isLoading = true;
  User? _user;
  UserProfile? _profile;
  bool _showLoginAfterLogout = false;

  /// True until the session, and the profile of a signed-in user, are known.
  bool get isLoading => _isLoading;
  User? get user => _user;
  UserProfile? get profile => _profile;

  bool get showLoginAfterLogout => _showLoginAfterLogout;
  AuthService get authService => _authService;
  UserProfileService get userProfileService => _userProfileService;

  void _onUserChanged(User? user) {
    final isSameUser = user != null && user.uid == _user?.uid;
    _user = user;
    if (!isSameUser) _profile = null;
    _isLoading = user != null && _profile == null;
    _profileSub?.cancel();
    _profileSub = user == null
        ? null
        : _userProfileService.watchUserProfile(user).listen(
            _onProfileChanged,
            // Keep the last known profile, so a dropped connection never
            // changes which role's app is shown.
            onError: (_) => _onProfileChanged(_profile ?? _basicProfile(user)),
          );
    notifyListeners();
  }

  void _onProfileChanged(UserProfile profile) {
    _profile = profile;
    _isLoading = false;
    notifyListeners();
  }

  UserProfile _basicProfile(User user) => UserProfile(
        uid: user.uid,
        name: user.displayName?.trim() ?? '',
        email: user.email?.trim() ?? '',
        photoUrl: user.photoURL,
        role: AppRole.customer,
      );

  /// Returns an error message, or null when signed out.
  Future<String?> signOut() => signOutWith(_authService);

  void showLoginScreen() {
    if (_showLoginAfterLogout) return;
    _showLoginAfterLogout = true;
    notifyListeners();
  }

  void showWelcomeScreen() {
    if (!_showLoginAfterLogout) return;
    _showLoginAfterLogout = false;
    notifyListeners();
  }

  void markAuthenticated() {
    if (!_showLoginAfterLogout) return;
    _showLoginAfterLogout = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _userSub?.cancel();
    _profileSub?.cancel();
    super.dispose();
  }
}

/// ViewModel for [CustomerMainShell].
class CustomerShellViewModel extends ChangeNotifier {
  CustomerShellViewModel({
    required int initialTabIndex,
    this._user,
    this._userProfile,
    AuthService? authService,
    UserProfileService? userProfileService,
    CartWishlistService? cartWishlistService,
    CatalogService? catalogService,
  })  : _currentTabIndex = initialTabIndex,
        _authService = authService ?? AuthService.instance,
        _userProfileService =
            userProfileService ?? UserProfileService.instance,
        _cartWishlistService =
            cartWishlistService ?? CartWishlistService.instance,
        _catalogService = catalogService ?? CatalogService.instance {
    _syncProfileState();
    _catalogService.seedInitialCatalogIfNeeded();
    _subscribe();
  }

  int _currentTabIndex;
  User? _user;
  UserProfile? _userProfile;
  final AuthService _authService;
  final UserProfileService _userProfileService;
  final CartWishlistService _cartWishlistService;
  final CatalogService _catalogService;

  StreamSubscription<VendorApplication?>? _vendorSub;
  StreamSubscription<List<CartEntry>>? _cartSub;

  late String _customerName;
  late String _customerBio;
  late String _customerCity;
  late String _customerPhone;
  late String _skillLevel;
  late String _favCategory;

  VendorApplication? _vendorApplication;
  int _cartCount = 0;

  int get currentTabIndex => _currentTabIndex;
  String get uid => _user?.uid ?? _userProfile?.uid ?? '';
  String get customerEmail => _user?.email ?? _userProfile?.email ?? '';
  String get customerName => _customerName;
  String get customerBio => _customerBio;
  String get customerCity => _customerCity;
  String get customerPhone => _customerPhone;
  String get skillLevel => _skillLevel;
  String get favCategory => _favCategory;
  AppRole get userRole => _userProfile?.role ?? AppRole.customer;
  String? _newPhotoUrl;
  String? get photoUrl => _newPhotoUrl ?? _userProfile?.photoUrl ?? _user?.photoURL;
  VendorApplication? get vendorApplication => _vendorApplication;
  int get cartCount => _cartCount;
  AuthService get authService => _authService;
  UserProfileService get userProfileService => _userProfileService;

  String get homeGreetingName {
    final trimmed = _customerName.trim();
    if (trimmed.isEmpty) {
      return AuthService.greetingLabel(_user);
    }
    if (trimmed.contains('@')) return trimmed;
    return trimmed.split(RegExp(r'\s+')).first;
  }

  String get vendorMenuLabel {
    if (userRole == AppRole.vendor || userRole == AppRole.admin) {
      return 'Switch to Vendor Studio';
    }
    final app = _vendorApplication;
    if (app != null && app.isPending) {
      return 'Vendor application (Pending)';
    }
    if (app != null && app.isSuspended) {
      return 'Vendor status (Suspended)';
    }
    return 'Become a vendor';
  }

  /// Returns an error message, or null when signed out.
  Future<String?> signOut() => signOutWith(_authService);

  void setTab(int index) {
    if (_currentTabIndex == index) return;
    _currentTabIndex = index;
    notifyListeners();
  }

  void updateUserContext({User? user, UserProfile? userProfile}) {
    final uidChanged =
        (user?.uid ?? userProfile?.uid) != (_user?.uid ?? _userProfile?.uid);
    _user = user;
    _userProfile = userProfile;
    _newPhotoUrl = null;
    _syncProfileState();
    if (uidChanged) {
      _subscribe();
    } else {
      notifyListeners();
    }
  }

  void _syncProfileState() {
    final p = _userProfile;
    if (p != null) {
      _customerName = p.displayNameOrEmail;
      _customerBio = p.bio;
      _customerCity = p.city;
      _customerPhone = p.phone;
      _skillLevel = p.skillLevel;
      _favCategory = p.favoriteCategory;
    } else {
      _customerName = AuthService.displayNameOrEmail(_user);
      _customerBio = 'Crochet lover';
      _customerCity = 'Lahore';
      _customerPhone = '';
      _skillLevel = 'Beginner';
      _favCategory = 'Amigurumi';
    }
  }

  void _subscribe() {
    _vendorSub?.cancel();
    _cartSub?.cancel();

    if (uid.isNotEmpty) {
      _vendorSub =
          _userProfileService.watchVendorApplication(uid).listen((app) {
        _vendorApplication = app;
        notifyListeners();
      }, onError: (_) {});

      _cartSub = _cartWishlistService.watchCart(uid).listen((entries) {
        _cartCount = entries.fold<int>(0, (sum, e) => sum + e.quantity);
        notifyListeners();
      }, onError: (_) {});
    }
  }

  Future<void> saveEditedProfile({
    required String name,
    required String bio,
    required String city,
    required String phone,
    required String skillLevel,
    required String favoriteCategory,
    String? photoUrl,
  }) async {
    if (uid.isNotEmpty && _userProfileService.isAvailable) {
      await _userProfileService.updateProfile(
        uid: uid,
        name: name,
        bio: bio,
        city: city,
        phone: phone,
        skillLevel: skillLevel,
        favoriteCategory: favoriteCategory,
        photoUrl: photoUrl,
      );
    }
    if (photoUrl != null) _newPhotoUrl = photoUrl;
    _customerName = name.isNotEmpty ? name : _customerName;
    _customerBio = bio;
    _customerCity = city;
    _customerPhone = phone;
    _skillLevel = skillLevel;
    _favCategory = favoriteCategory;
    notifyListeners();
    await _authService.updateDisplayName(name).catchError((_) {});
  }

  @override
  void dispose() {
    _vendorSub?.cancel();
    _cartSub?.cancel();
    super.dispose();
  }
}

/// Tab state and the live profile of the signed-in vendor or admin.
abstract class _StaffShellViewModel extends ChangeNotifier {
  _StaffShellViewModel({
    this.user,
    UserProfile? userProfile,
    AuthService? authService,
    UserProfileService? userProfileService,
  })  : _profile = userProfile,
        authService = authService ?? AuthService.instance,
        userProfileService =
            userProfileService ?? UserProfileService.instance {
    final currentUser = user;
    if (currentUser != null && this.userProfileService.isAvailable) {
      _profileSub =
          this.userProfileService.watchUserProfile(currentUser).listen((data) {
        _profile = data;
        notifyListeners();
      }, onError: (_) {});
    }
  }

  final User? user;
  final AuthService authService;
  final UserProfileService userProfileService;
  StreamSubscription<UserProfile>? _profileSub;
  UserProfile? _profile;
  int _currentTabIndex = 0;

  UserProfile? get profile => _profile;
  int get currentTabIndex => _currentTabIndex;
  String get uid => user?.uid ?? _profile?.uid ?? '';
  String get email => user?.email ?? _profile?.email ?? '';
  String? get photoUrl => _profile?.photoUrl ?? user?.photoURL;
  String get displayName =>
      _profile?.displayNameOrEmail ?? AuthService.displayNameOrEmail(user);

  /// Returns an error message, or null when signed out.
  Future<String?> signOut() => signOutWith(authService);

  void setTab(int index) {
    if (_currentTabIndex == index) return;
    _currentTabIndex = index;
    notifyListeners();
  }

  Future<void> saveProfile({
    required String name,
    required String bio,
    required String city,
    required String phone,
    required String skillLevel,
    required String favoriteCategory,
    String? photoUrl,
  }) async {
    await userProfileService.updateProfile(
      uid: uid,
      name: name,
      bio: bio,
      city: city,
      phone: phone,
      skillLevel: skillLevel,
      favoriteCategory: favoriteCategory,
      photoUrl: photoUrl,
    );
    await authService.updateDisplayName(name).catchError((_) {});
  }

  @override
  void dispose() {
    _profileSub?.cancel();
    super.dispose();
  }
}

/// ViewModel for [VendorMainShell].
class VendorShellViewModel extends _StaffShellViewModel {
  VendorShellViewModel({
    super.user,
    super.userProfile,
    super.authService,
    super.userProfileService,
    CatalogService? catalogService,
  }) {
    (catalogService ?? CatalogService.instance).seedInitialCatalogIfNeeded();
    if (uid.isNotEmpty) {
      _studioSub = userProfileService.watchVendorApplication(uid).listen((app) {
        _studio = app;
        notifyListeners();
      }, onError: (_) {});
    }
  }

  StreamSubscription<VendorApplication?>? _studioSub;
  VendorApplication? _studio;

  /// The storefront document, or null for an admin without a studio.
  VendorApplication? get studio => _studio;

  String get studioName {
    final name = _studio?.studioName ?? '';
    return name.isNotEmpty ? name : displayName;
  }

  @override
  void dispose() {
    _studioSub?.cancel();
    super.dispose();
  }
}

/// ViewModel for [AdminMainShell].
class AdminShellViewModel extends _StaffShellViewModel {
  AdminShellViewModel({
    super.user,
    super.userProfile,
    super.authService,
    super.userProfileService,
  });
}
