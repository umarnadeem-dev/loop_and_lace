import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'theme/app_theme.dart';
import 'widgets/bottom_nav_bars.dart';
import 'widgets/vendor_application_sheet.dart';
import 'utils/screen_catalog.dart';
import 'models/app_models.dart';
import 'models/marketplace_models.dart';
import 'models/user_profile.dart';
import 'services/auth_service.dart';
import 'services/cart_wishlist_service.dart';
import 'services/catalog_service.dart';
import 'services/firebase_initializer.dart';
import 'services/user_profile_service.dart';

// Screen imports
import 'screens/auth/auth_gate.dart';
import 'screens/customer/customer_home_screen.dart';
import 'screens/customer/collection_explore_screen.dart';
import 'screens/customer/pattern_library_screen.dart';
import 'screens/customer/pattern_detail_screen.dart';
import 'screens/customer/wishlist_screen.dart';
import 'screens/customer/custom_order_screen.dart';
import 'screens/customer/cart_screen.dart';
import 'screens/customer/checkout_screen.dart';
import 'screens/customer/order_confirmation_screen.dart';
import 'screens/customer/orders_tracking_screen.dart';
import 'screens/customer/order_detail_screen.dart';
import 'screens/customer/write_review_screen.dart';
import 'screens/customer/address_list_screen.dart';
import 'screens/customer/vendor_profile_view_screen.dart';
import 'screens/customer/help_support_screen.dart';
import 'screens/customer/edit_profile_screen.dart';
import 'screens/customer/custom_orders_list_screen.dart';
import 'screens/customer/notifications_screen.dart';
import 'screens/customer/customer_profile_screen.dart';
import 'screens/vendor/vendor_dashboard_screen.dart';
import 'screens/vendor/new_listing_screen.dart';
import 'screens/vendor/vendor_orders_screen.dart';
import 'screens/vendor/vendor_listings_screen.dart';
import 'screens/admin/admin_panel_screen.dart';
import 'screens/admin/vendor_management_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await FirebaseInitializer.initialize();
  runApp(const LoopAndLaceApp());
}

class LoopAndLaceApp extends StatelessWidget {
  final AuthService? authService;
  final UserProfileService? userProfileService;

  const LoopAndLaceApp({
    super.key,
    this.authService,
    this.userProfileService,
  });

  @override
  Widget build(BuildContext context) {
    final resolvedAuthService = authService ?? AuthService.instance;
    final resolvedProfileService =
        userProfileService ?? UserProfileService.instance;

    return MaterialApp(
      title: 'Loop & Lace - Crochet Patterns & Handmade Shop',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: AuthGate(
        authService: resolvedAuthService,
        userProfileService: resolvedProfileService,
        authenticatedBuilder: (context, user, profile, onSignedOut) {
          if (profile.role == AppRole.vendor) {
            return VendorMainShell(
              user: user,
              userProfile: profile,
              authService: resolvedAuthService,
              userProfileService: resolvedProfileService,
              onSignedOut: onSignedOut,
            );
          }
          if (profile.role == AppRole.admin) {
            return AdminMainShell(
              user: user,
              userProfile: profile,
              authService: resolvedAuthService,
              userProfileService: resolvedProfileService,
              onSignedOut: onSignedOut,
            );
          }
          return CustomerMainShell(
            user: user,
            userProfile: profile,
            authService: resolvedAuthService,
            userProfileService: resolvedProfileService,
            onSignedOut: onSignedOut,
          );
        },
      ),
      routes: {
        '/home': (context) => CustomerMainShell(
              user: resolvedAuthService.currentUser,
              authService: resolvedAuthService,
              userProfileService: resolvedProfileService,
            ),
        '/welcome': (context) => AuthFlowWrapper(
              authService: resolvedAuthService,
              userProfileService: resolvedProfileService,
            ),
        '/vendor': (context) => VendorMainShell(
              user: resolvedAuthService.currentUser,
              authService: resolvedAuthService,
              userProfileService: resolvedProfileService,
            ),
        '/admin': (context) => AdminMainShell(
              user: resolvedAuthService.currentUser,
              authService: resolvedAuthService,
              userProfileService: resolvedProfileService,
            ),
      },
    );
  }
}

/// Signs out the current Firebase user and returns cleanly to the Login screen.
Future<void> performAppSignOut({
  required BuildContext context,
  required AuthService authService,
  VoidCallback? onSignedOut,
}) async {
  try {
    await authService.signOut();
    onSignedOut?.call();
    if (context.mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  } on AuthException catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(e.message),
        backgroundColor: const Color(0xFFD32F2F),
      ),
    );
  }
}

/// Main Customer Experience Shell
/// Contains the primary bottom navigation: Home, Patterns, Cart, Me
class CustomerMainShell extends StatefulWidget {
  final int initialTabIndex;
  final User? user;
  final UserProfile? userProfile;
  final AuthService? authService;
  final UserProfileService? userProfileService;
  final VoidCallback? onSignedOut;

  const CustomerMainShell({
    super.key,
    this.initialTabIndex = 0,
    this.user,
    this.userProfile,
    this.authService,
    this.userProfileService,
    this.onSignedOut,
  });

  @override
  State<CustomerMainShell> createState() => _CustomerMainShellState();
}

class _CustomerMainShellState extends State<CustomerMainShell> {
  late int _currentTabIndex;

  // Customer profile state (synced from Firestore UserProfile)
  late String _customerName;
  late String _customerBio;
  late String _customerCity;
  late String _customerPhone;
  late String _skillLevel;
  late String _favCategory;

  AuthService get _authService => widget.authService ?? AuthService.instance;
  UserProfileService get _userProfileService =>
      widget.userProfileService ?? UserProfileService.instance;
  AppRole get _userRole => widget.userProfile?.role ?? AppRole.customer;

  void _syncProfileState() {
    final p = widget.userProfile;
    if (p != null) {
      _customerName = p.displayNameOrEmail;
      _customerBio = p.bio;
      _customerCity = p.city;
      _customerPhone = p.phone;
      _skillLevel = p.skillLevel;
      _favCategory = p.favoriteCategory;
    } else {
      _customerName = AuthService.displayNameOrEmail(widget.user);
      _customerBio = 'Crochet lover';
      _customerCity = 'Lahore';
      _customerPhone = '';
      _skillLevel = 'Beginner';
      _favCategory = 'Amigurumi';
    }
  }

  @override
  void initState() {
    super.initState();
    _currentTabIndex = widget.initialTabIndex;
    _syncProfileState();
    CatalogService.instance.seedInitialCatalogIfNeeded();
  }

  @override
  void didUpdateWidget(covariant CustomerMainShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.user?.uid != oldWidget.user?.uid ||
        widget.user?.displayName != oldWidget.user?.displayName ||
        widget.user?.email != oldWidget.user?.email ||
        widget.userProfile?.name != oldWidget.userProfile?.name ||
        widget.userProfile?.bio != oldWidget.userProfile?.bio ||
        widget.userProfile?.city != oldWidget.userProfile?.city ||
        widget.userProfile?.phone != oldWidget.userProfile?.phone ||
        widget.userProfile?.role != oldWidget.userProfile?.role ||
        widget.userProfile?.skillLevel != oldWidget.userProfile?.skillLevel ||
        widget.userProfile?.favoriteCategory !=
            oldWidget.userProfile?.favoriteCategory) {
      _syncProfileState();
    }
  }

  String get _homeGreetingName {
    final trimmed = _customerName.trim();
    if (trimmed.isEmpty) {
      return AuthService.greetingLabel(widget.user);
    }
    if (trimmed.contains('@')) {
      return trimmed;
    }
    return trimmed.split(RegExp(r'\s+')).first;
  }

  String get _uid => widget.user?.uid ?? widget.userProfile?.uid ?? '';
  String get _customerEmail =>
      widget.user?.email ?? widget.userProfile?.email ?? '';

  void _navigateToTab(int index) {
    setState(() {
      _currentTabIndex = index;
    });
  }

  void _openNotifications() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => NotificationsScreen(
          uid: _uid,
          onBack: () => Navigator.pop(context),
        ),
      ),
    );
  }

  void _openCustomOrder({String? targetMakerName, String? targetVendorId}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CustomOrderScreen(
          uid: _uid,
          customerName: _customerName,
          targetMakerName: targetMakerName,
          targetVendorId: targetVendorId,
          onBack: () => Navigator.pop(context),
          onRequestSent: () => Navigator.pop(context),
        ),
      ),
    );
  }

  void _openVendorProfile(String makerName) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => VendorProfileViewScreen(
          vendorName: makerName,
          onBack: () => Navigator.pop(context),
          onProductTap: (product) => _openProductDetail(product),
          onRequestCustomTap: () => _openCustomOrder(targetMakerName: makerName),
        ),
      ),
    );
  }

  void _openProductDetail(ProductItem product) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PatternDetailScreen(
          uid: _uid,
          product: product,
          initialStep: 1,
          onBack: () => Navigator.pop(context),
          onMakerTap: (maker) => _openVendorProfile(maker),
          onAddToCart: () {
            Navigator.pop(context);
            _navigateToTab(2); // Go to Cart
          },
        ),
      ),
    );
  }

  void _openOrderRecordDetail(OrderRecord orderRecord) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => OrderDetailScreen(
          order: orderRecord.toOrderItem(),
          orderRecord: orderRecord,
          onBack: () => Navigator.pop(context),
          onRateOrder: () => _openWriteReviewForOrder(orderRecord),
          onChatWithMaker: () => _openVendorProfile(orderRecord.primaryMaker),
        ),
      ),
    );
  }

  void _openWriteReviewForOrder(OrderRecord orderRecord) {
    final firstItem =
        orderRecord.items.isNotEmpty ? orderRecord.items.first : null;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => WriteReviewScreen(
          uid: _uid,
          customerName: _customerName,
          productId: firstItem?.productId ?? '',
          vendorId: orderRecord.primaryVendorId,
          productTitle: firstItem?.title ?? orderRecord.orderNumber,
          makerName: orderRecord.primaryMaker,
          imagePath: orderRecord.primaryImage,
          onBack: () => Navigator.pop(context),
        ),
      ),
    );
  }

  void _openOrdersTracking() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => OrdersTrackingScreen(
          uid: _uid,
          onBack: () => Navigator.pop(context),
          onOrderRecordTap: _openOrderRecordDetail,
          onRateOrderRecord: _openWriteReviewForOrder,
          onCustomRequestsTap: _openCustomOrdersList,
        ),
      ),
    );
  }

  void _openCustomOrdersList() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CustomOrdersListScreen(
          uid: _uid,
          isVendorView: false,
          onBack: () => Navigator.pop(context),
          onNewCustomOrderTap: _openCustomOrder,
        ),
      ),
    );
  }

  void _openAddresses() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AddressListScreen(
          uid: widget.user?.uid ?? widget.userProfile?.uid,
          initialRecipientName: _customerName,
          initialPhone: _customerPhone,
          initialCity: _customerCity,
          onBack: () => Navigator.pop(context),
        ),
      ),
    );
  }

  void _openHelpSupport() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => HelpSupportScreen(
          uid: _uid,
          userEmail: _customerEmail,
          onBack: () => Navigator.pop(context),
        ),
      ),
    );
  }

  void _openEditProfile() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => EditProfileScreen(
          initialName: _customerName,
          initialBio: _customerBio,
          initialCity: _customerCity,
          initialPhone: _customerPhone,
          initialSkillLevel: _skillLevel,
          initialFavoriteCategory: _favCategory,
          onBack: () => Navigator.pop(context),
          onSave: (name, bio, city, phone, skillLevel, favCategory) async {
            final uid = widget.user?.uid ?? widget.userProfile?.uid;
            if (uid != null && uid.isNotEmpty && _userProfileService.isAvailable) {
              await _userProfileService.updateProfile(
                uid: uid,
                name: name,
                bio: bio,
                city: city,
                phone: phone,
                skillLevel: skillLevel,
                favoriteCategory: favCategory,
              );
            }
            if (mounted) {
              setState(() {
                _customerName = name.isNotEmpty ? name : _customerName;
                _customerBio = bio;
                _customerCity = city;
                _customerPhone = phone;
                _skillLevel = skillLevel;
                _favCategory = favCategory;
              });
            }
            await _authService.updateDisplayName(name).catchError((_) {});
          },
        ),
      ),
    );
  }

  Future<void> _handleVendorMenuTap(VendorApplication? application) async {
    if (_userRole == AppRole.vendor || _userRole == AppRole.admin) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => VendorMainShell(
            user: widget.user,
            userProfile: widget.userProfile,
            authService: _authService,
            userProfileService: _userProfileService,
            onSignedOut: widget.onSignedOut,
          ),
        ),
      );
      return;
    }

    if (application != null && application.isPending) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Your vendor application for "${application.studioName}" is pending admin approval.',
          ),
          backgroundColor: AppColors.primary,
        ),
      );
      return;
    }

    if (application != null && application.isSuspended) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Your vendor account is currently suspended. Please contact support.',
          ),
          backgroundColor: Color(0xFFD32F2F),
        ),
      );
      return;
    }

    final uid = widget.user?.uid ?? widget.userProfile?.uid;
    if (uid == null || uid.isEmpty) return;

    final submitted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => VendorApplicationSheet(
        uid: uid,
        initialName: _customerName,
        initialCity: _customerCity,
        userProfileService: _userProfileService,
      ),
    );

    if (submitted == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Vendor application submitted! An admin will review it shortly.',
          ),
          backgroundColor: AppColors.sage,
        ),
      );
    }
  }

  void _openCheckout(
    List<CartItem> cartItems, {
    String paymentMethod = 'Cash on Delivery',
  }) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CheckoutScreen(
          cartItems: cartItems,
          uid: _uid,
          customerName: _customerName,
          customerEmail: _customerEmail,
          initialPaymentMethod: paymentMethod,
          initialRecipientName: _customerName,
          initialPhone: _customerPhone,
          initialCity: _customerCity,
          onBack: () => Navigator.pop(context),
          onOrderCreated: (OrderRecord createdOrder) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => OrderConfirmationScreen(
                  order: createdOrder,
                  onTrackOrder: () {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(
                        builder: (context) => OrdersTrackingScreen(
                          uid: _uid,
                          onBack: () => Navigator.pop(context),
                          onOrderRecordTap: _openOrderRecordDetail,
                          onRateOrderRecord: _openWriteReviewForOrder,
                          onCustomRequestsTap: _openCustomOrdersList,
                        ),
                      ),
                    );
                  },
                  onContinueShopping: () {
                    Navigator.pop(context);
                    _navigateToTab(0);
                  },
                ),
              ),
            );
          },
          onOrderPlaced: () {},
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> pages = [
      // Tab 0: Home Screen
      CustomerHomeScreen(
        uid: _uid,
        userName: _homeGreetingName,
        userEmail: _customerEmail.isNotEmpty ? _customerEmail : null,
        onProductTap: (product) => _openProductDetail(product),
        onMakerTap: (maker) => _openVendorProfile(maker),
        onNotificationsTap: _openNotifications,
        onExploreBannerTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => CollectionExploreScreen(
                uid: _uid,
                onBack: () => Navigator.pop(context),
                onProductTap: (product) => _openProductDetail(product),
                onMakerTap: (maker) => _openVendorProfile(maker),
                onCustomOrderTap: () => _openCustomOrder(),
              ),
            ),
          );
        },
        onCustomOrderTap: () => _openCustomOrder(),
        onSeeAllTrendingTap: () => _navigateToTab(1), // Switch to Patterns tab
      ),

      // Tab 1: Pattern Library
      PatternLibraryScreen(
        onPatternSelect: (pattern) => _openProductDetail(pattern),
        onNotificationTap: _openNotifications,
      ),

      // Tab 2: My Cart
      CartScreen(
        uid: _uid,
        onNotificationTap: _openNotifications,
        onProceedToCheckout: (cartItems) => _openCheckout(cartItems),
        onProceedToCheckoutWithMethod: (cartItems, paymentMethod) =>
            _openCheckout(cartItems, paymentMethod: paymentMethod),
        onPlaceOrder: () {},
      ),

      // Tab 3: Profile (Me)
      StreamBuilder<VendorApplication?>(
        stream: (widget.user?.uid ?? widget.userProfile?.uid) != null
            ? _userProfileService.watchVendorApplication(
                widget.user?.uid ?? widget.userProfile!.uid,
              )
            : Stream<VendorApplication?>.value(null),
        builder: (context, vendorSnap) {
          final vendorApp = vendorSnap.data;
          String vendorLabel = 'Become a vendor';
          if (_userRole == AppRole.vendor || _userRole == AppRole.admin) {
            vendorLabel = 'Switch to Vendor Studio';
          } else if (vendorApp != null && vendorApp.isPending) {
            vendorLabel = 'Vendor application (Pending)';
          } else if (vendorApp != null && vendorApp.isSuspended) {
            vendorLabel = 'Vendor status (Suspended)';
          }

          return CustomerProfileScreen(
            userName: _customerName,
            userEmail: widget.user?.email ?? widget.userProfile?.email,
            userBio: _customerBio,
            photoUrl: widget.userProfile?.photoUrl ?? widget.user?.photoURL,
            vendorActionLabel: vendorLabel,
            onMyOrdersTap: _openOrdersTracking,
            onCustomOrdersTap: _openCustomOrdersList,
            onAddressesTap: _openAddresses,
            onHelpSupportTap: _openHelpSupport,
            onEditProfileTap: _openEditProfile,
            onSavedPatternsTap: () => _navigateToTab(1),
            onWishlistTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => WishlistScreen(
                    uid: _uid,
                    onBack: () => Navigator.pop(context),
                    onAddToCart: (p) {
                      Navigator.pop(context);
                      _navigateToTab(2);
                    },
                  ),
                ),
              );
            },
            onBecomeVendorTap: () => _handleVendorMenuTap(vendorApp),
            onAdminTap: _userRole == AppRole.admin
                ? () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => AdminMainShell(
                          user: widget.user,
                          userProfile: widget.userProfile,
                          authService: _authService,
                          userProfileService: _userProfileService,
                          onSignedOut: widget.onSignedOut,
                        ),
                      ),
                    );
                  }
                : null,
            onLogoutTap: () => performAppSignOut(
              context: context,
              authService: _authService,
              onSignedOut: widget.onSignedOut,
            ),
          );
        },
      ),
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      body: IndexedStack(
        index: _currentTabIndex,
        children: pages,
      ),
      bottomNavigationBar: StreamBuilder<List<CartEntry>>(
        stream: CartWishlistService.instance.watchCart(_uid),
        builder: (context, cartSnap) {
          final cartCount = (cartSnap.data ?? const <CartEntry>[])
              .fold<int>(0, (sum, entry) => sum + entry.quantity);
          return CustomBottomNav(
            currentIndex: _currentTabIndex,
            onTap: _navigateToTab,
            items: [
              BottomNavItemData(
                icon: Icons.home_outlined,
                selectedIcon: Icons.home,
                label: 'Home',
              ),
              BottomNavItemData(
                icon: Icons.menu_book_outlined,
                selectedIcon: Icons.menu_book,
                label: 'Patterns',
              ),
              BottomNavItemData(
                icon: Icons.shopping_bag_outlined,
                selectedIcon: Icons.shopping_bag,
                label: 'Cart',
                badgeCount: cartCount,
              ),
              BottomNavItemData(
                icon: Icons.person_outline,
                selectedIcon: Icons.person,
                label: 'Me',
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Vendor Experience Shell
/// Contains Vendor bottom navigation: Studio, Patterns, Me
class VendorMainShell extends StatefulWidget {
  final User? user;
  final UserProfile? userProfile;
  final AuthService? authService;
  final UserProfileService? userProfileService;
  final VoidCallback? onSignedOut;

  const VendorMainShell({
    super.key,
    this.user,
    this.userProfile,
    this.authService,
    this.userProfileService,
    this.onSignedOut,
  });

  @override
  State<VendorMainShell> createState() => _VendorMainShellState();
}

class _VendorMainShellState extends State<VendorMainShell> {
  int _currentTabIndex = 0;

  AuthService get _authService => widget.authService ?? AuthService.instance;
  UserProfileService get _userProfileService =>
      widget.userProfileService ?? UserProfileService.instance;

  String get _vendorId => widget.user?.uid ?? widget.userProfile?.uid ?? '';
  String get _studioName => widget.userProfile != null
      ? widget.userProfile!.displayNameOrEmail
      : (widget.user != null
          ? AuthService.displayNameOrEmail(widget.user)
          : 'Sage Studio');

  @override
  void initState() {
    super.initState();
    CatalogService.instance.seedInitialCatalogIfNeeded();
  }

  void _openNewListing() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => NewListingScreen(
          vendorId: _vendorId,
          studioName: _studioName,
          onBack: () => Navigator.pop(context),
          onPublish: () => Navigator.pop(context),
        ),
      ),
    );
  }

  void _openListingsCatalog() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => VendorListingsScreen(
          vendorId: _vendorId,
          studioName: _studioName,
          onBack: () => Navigator.pop(context),
          onNewListingTap: _openNewListing,
        ),
      ),
    );
  }

  void _openVendorNotifications() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => NotificationsScreen(
          uid: _vendorId,
          onBack: () => Navigator.pop(context),
        ),
      ),
    );
  }

  void _openVendorCustomOrders() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CustomOrdersListScreen(
          uid: _vendorId,
          isVendorView: true,
          studioName: _studioName,
          onBack: () => Navigator.pop(context),
          onNewCustomOrderTap: () {},
        ),
      ),
    );
  }

  void _openVendorOrders() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => VendorOrdersScreen(
          vendorId: _vendorId,
          studioName: _studioName,
          onNotificationTap: _openVendorNotifications,
          onOrderRecordTap: (orderRecord) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => OrderDetailScreen(
                  order: orderRecord.toOrderItem(),
                  orderRecord: orderRecord,
                  allowCustomerCancel: false,
                  onBack: () => Navigator.pop(context),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> pages = [
      // Tab 0: Vendor Studio Dashboard
      VendorDashboardScreen(
        vendorId: _vendorId,
        studioName: _studioName,
        onNewListingTap: _openNewListing,
        onListingsTap: _openListingsCatalog,
        onOrdersTap: _openVendorOrders,
        onCustomOrdersTap: _openVendorCustomOrders,
        onNotificationTap: _openVendorNotifications,
      ),

      // Tab 1: Pattern Library (Vendor view)
      PatternLibraryScreen(
        onPatternSelect: (pattern) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => PatternDetailScreen(
                uid: _vendorId,
                product: pattern,
                initialStep: 1,
                onBack: () => Navigator.pop(context),
              ),
            ),
          );
        },
        onNotificationTap: _openVendorNotifications,
      ),

      // Tab 2: Vendor Profile
      CustomerProfileScreen(
        userName: widget.userProfile != null
            ? widget.userProfile!.displayNameOrEmail
            : (widget.user != null
                ? AuthService.displayNameOrEmail(widget.user)
                : 'Sage Studio'),
        userEmail: widget.user?.email ?? widget.userProfile?.email,
        userBio: widget.userProfile?.bio ?? 'Verified Artisan • Lahore',
        photoUrl: widget.userProfile?.photoUrl ?? widget.user?.photoURL,
        vendorActionLabel: 'Switch to Customer App',
        onMyOrdersTap: _openVendorOrders,
        onCustomOrdersTap: _openVendorCustomOrders,
        onAddressesTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => AddressListScreen(
                uid: _vendorId,
                initialRecipientName: _studioName,
                initialPhone: widget.userProfile?.phone,
                initialCity: widget.userProfile?.city,
                onBack: () => Navigator.pop(context),
              ),
            ),
          );
        },
        onHelpSupportTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => HelpSupportScreen(
                uid: _vendorId,
                userEmail: widget.user?.email ?? widget.userProfile?.email,
                onBack: () => Navigator.pop(context),
              ),
            ),
          );
        },
        onSavedPatternsTap: () {
          setState(() {
            _currentTabIndex = 1;
          });
        },
        onWishlistTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => WishlistScreen(
                uid: _vendorId,
                onBack: () => Navigator.pop(context),
                onAddToCart: (p) {},
              ),
            ),
          );
        },
        onBecomeVendorTap: () {
          // Switch back to customer app
          if (Navigator.canPop(context)) {
            Navigator.pop(context);
          } else {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => CustomerMainShell(
                  user: widget.user,
                  userProfile: widget.userProfile,
                  authService: _authService,
                  userProfileService: _userProfileService,
                  onSignedOut: widget.onSignedOut,
                ),
              ),
            );
          }
        },
        onLogoutTap: () => performAppSignOut(
          context: context,
          authService: _authService,
          onSignedOut: widget.onSignedOut,
        ),
      ),
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      body: IndexedStack(
        index: _currentTabIndex,
        children: pages,
      ),
      bottomNavigationBar: CustomBottomNav(
        currentIndex: _currentTabIndex,
        onTap: (index) {
          setState(() {
            _currentTabIndex = index;
          });
        },
        items: [
          BottomNavItemData(
            icon: Icons.storefront_outlined,
            selectedIcon: Icons.storefront,
            label: 'Studio',
          ),
          BottomNavItemData(
            icon: Icons.menu_book_outlined,
            selectedIcon: Icons.menu_book,
            label: 'Patterns',
          ),
          BottomNavItemData(
            icon: Icons.person_outline,
            selectedIcon: Icons.person,
            label: 'Me',
          ),
        ],
      ),
    );
  }
}

/// Admin Experience Shell
/// Contains Admin bottom navigation: Admin, App, Me
class AdminMainShell extends StatefulWidget {
  final User? user;
  final UserProfile? userProfile;
  final AuthService? authService;
  final UserProfileService? userProfileService;
  final VoidCallback? onSignedOut;

  const AdminMainShell({
    super.key,
    this.user,
    this.userProfile,
    this.authService,
    this.userProfileService,
    this.onSignedOut,
  });

  @override
  State<AdminMainShell> createState() => _AdminMainShellState();
}

class _AdminMainShellState extends State<AdminMainShell> {
  int _currentTabIndex = 0;

  AuthService get _authService => widget.authService ?? AuthService.instance;
  UserProfileService get _userProfileService =>
      widget.userProfileService ?? UserProfileService.instance;

  String get _adminUid => widget.user?.uid ?? widget.userProfile?.uid ?? '';
  String get _adminEmail => widget.user?.email ?? widget.userProfile?.email ?? '';

  void _openAdminNotifications() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => NotificationsScreen(
          uid: _adminUid,
          onBack: () => Navigator.pop(context),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> pages = [
      // Tab 0: Admin Panel
      AdminPanelScreen(
        adminUid: _adminUid,
        onVendorsTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => VendorManagementScreen(
                onNotificationTap: _openAdminNotifications,
              ),
            ),
          );
        },
        onNotificationTap: _openAdminNotifications,
      ),

      // Tab 1: App (Switch back to Customer mode)
      const SizedBox(),

      // Tab 2: Admin Profile
      CustomerProfileScreen(
        userName: widget.userProfile != null
            ? widget.userProfile!.displayNameOrEmail
            : (widget.user != null
                ? AuthService.displayNameOrEmail(widget.user)
                : 'Admin (Superuser)'),
        userEmail: widget.user?.email ?? widget.userProfile?.email,
        userBio: 'Loop & Lace System Administrator',
        photoUrl: widget.userProfile?.photoUrl ?? widget.user?.photoURL,
        vendorActionLabel: 'Switch to Customer App',
        onMyOrdersTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => VendorManagementScreen(
                onNotificationTap: _openAdminNotifications,
              ),
            ),
          );
        },
        onSavedPatternsTap: () {},
        onWishlistTap: () {},
        onAddressesTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => AddressListScreen(
                uid: _adminUid,
                onBack: () => Navigator.pop(context),
              ),
            ),
          );
        },
        onHelpSupportTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => HelpSupportScreen(
                uid: _adminUid,
                userEmail: _adminEmail,
                onBack: () => Navigator.pop(context),
              ),
            ),
          );
        },
        onBecomeVendorTap: () {
          if (Navigator.canPop(context)) {
            Navigator.pop(context);
          }
        },
        onLogoutTap: () => performAppSignOut(
          context: context,
          authService: _authService,
          onSignedOut: widget.onSignedOut,
        ),
      ),
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      body: IndexedStack(
        index: _currentTabIndex,
        children: pages,
      ),
      bottomNavigationBar: CustomBottomNav(
        currentIndex: _currentTabIndex,
        onTap: (index) {
          if (index == 1) {
            // "App" tab returns back to Customer Shop
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            } else {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => CustomerMainShell(
                    user: widget.user,
                    userProfile: widget.userProfile,
                    authService: _authService,
                    userProfileService: _userProfileService,
                    onSignedOut: widget.onSignedOut,
                  ),
                ),
              );
            }
            return;
          }
          setState(() {
            _currentTabIndex = index;
          });
        },
        items: [
          BottomNavItemData(
            icon: Icons.shield_outlined,
            selectedIcon: Icons.shield,
            label: 'Admin',
          ),
          BottomNavItemData(
            icon: Icons.phone_android_outlined,
            selectedIcon: Icons.phone_android,
            label: 'App',
          ),
          BottomNavItemData(
            icon: Icons.person_outline,
            selectedIcon: Icons.person,
            label: 'Me',
          ),
        ],
      ),
    );
  }
}
