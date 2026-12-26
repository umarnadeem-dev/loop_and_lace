import 'package:flutter/material.dart';

import '../../models/app_models.dart';
import '../../models/catalog_models.dart';
import '../../models/marketplace_models.dart';
import '../../models/user_profile.dart';
import '../../services/admin_service.dart';
import '../../services/order_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/local_image_gallery.dart';
import '../../utils/screen_catalog.dart';
import '../../widgets/crochet_image.dart';
import '../customer/order_detail_screen.dart';

/// 1. User Management Screen (Admin)
class AdminUsersScreen extends StatefulWidget {
  final AdminService? adminService;

  const AdminUsersScreen({super.key, this.adminService});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _roleFilter = 'All';
  bool _isUpdating = false;
  late Stream<List<UserProfile>> _usersStream;

  AdminService get _service => widget.adminService ?? AdminService.instance;

  @override
  void initState() {
    super.initState();
    _usersStream = _service.watchUsers();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _toggleRole(UserProfile user) async {
    if (user.role == AppRole.admin) return;
    final targetRole =
        user.role == AppRole.vendor ? AppRole.customer : AppRole.vendor;
    setState(() => _isUpdating = true);
    try {
      await _service.setUserRole(uid: user.uid, newRole: targetRole);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${user.displayNameOrEmail} role changed to ${UserProfile.roleToString(targetRole)}.',
          ),
          backgroundColor: AppColors.sage,
        ),
      );
    } on AdminException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: const Color(0xFFD32F2F),
        ),
      );
    } finally {
      if (mounted) setState(() => _isUpdating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchController.text.trim().toLowerCase();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new,
              size: 18, color: AppColors.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'User Management',
          style: AppTypography.serif(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: Column(
            children: [
              TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: 'Search users by name or email...',
                  prefixIcon: const Icon(Icons.search, size: 18),
                  filled: true,
                  fillColor: AppColors.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: AppColors.borderLight),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: ['All', 'customer', 'vendor', 'admin'].map((role) {
                    final isSel = _roleFilter == role;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(
                          role == 'All'
                              ? 'All'
                              : '${role[0].toUpperCase()}${role.substring(1)}',
                        ),
                        selected: isSel,
                        onSelected: (_) => setState(() => _roleFilter = role),
                        selectedColor: AppColors.primary,
                        backgroundColor: AppColors.surface,
                        showCheckmark: false,
                        labelStyle: AppTypography.sans(
                          fontSize: 12,
                          color: isSel ? Colors.white : AppColors.textPrimary,
                          fontWeight:
                              isSel ? FontWeight.bold : FontWeight.w500,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 12),
              if (_isUpdating) ...[
                const LinearProgressIndicator(
                  color: AppColors.primary,
                  backgroundColor: AppColors.blush,
                ),
                const SizedBox(height: 8),
              ],
              Expanded(
                child: StreamBuilder<List<UserProfile>>(
                  stream: _usersStream,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting &&
                        !snapshot.hasData) {
                      return const Center(
                        child: CircularProgressIndicator(
                          color: AppColors.primary,
                        ),
                      );
                    }
                    final all = snapshot.data ?? const [];
                    final filtered = all.where((u) {
                      if (_roleFilter != 'All' &&
                          UserProfile.roleToString(u.role) != _roleFilter) {
                        return false;
                      }
                      if (query.isEmpty) return true;
                      return u.name.toLowerCase().contains(query) ||
                          u.email.toLowerCase().contains(query) ||
                          u.city.toLowerCase().contains(query);
                    }).toList();

                    if (filtered.isEmpty) {
                      return Center(
                        child: Text(
                          'No matching users found.',
                          style: AppTypography.sans(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      );
                    }

                    return ListView.separated(
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final user = filtered[index];
                        final roleStr = UserProfile.roleToString(user.role);
                        return Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.borderLight),
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                backgroundColor: AppColors.blush,
                                child: Text(
                                  user.displayNameOrEmail[0].toUpperCase(),
                                  style: AppTypography.serif(
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      user.displayNameOrEmail,
                                      style: AppTypography.sans(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      '${user.email} • ${user.city}',
                                      style: AppTypography.sans(
                                        fontSize: 11,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: user.role == AppRole.admin
                                      ? AppColors.blush
                                      : (user.role == AppRole.vendor
                                          ? AppColors.sageLight
                                          : AppColors.surfaceWarm),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  roleStr.toUpperCase(),
                                  style: AppTypography.sans(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                              if (user.role != AppRole.admin) ...[
                                const SizedBox(width: 8),
                                IconButton(
                                  tooltip: user.role == AppRole.vendor
                                      ? 'Demote to Customer'
                                      : 'Set as Vendor',
                                  icon: Icon(
                                    user.role == AppRole.vendor
                                        ? Icons.person_outline
                                        : Icons.storefront_outlined,
                                    size: 18,
                                    color: AppColors.primary,
                                  ),
                                  onPressed: _isUpdating
                                      ? null
                                      : () => _toggleRole(user),
                                ),
                              ],
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 2. Product & Pattern Moderation Screen (Admin)
class AdminCatalogModerationScreen extends StatefulWidget {
  final AdminService? adminService;

  const AdminCatalogModerationScreen({super.key, this.adminService});

  @override
  State<AdminCatalogModerationScreen> createState() =>
      _AdminCatalogModerationScreenState();
}

class _AdminCatalogModerationScreenState
    extends State<AdminCatalogModerationScreen> {
  String _typeFilter = 'All';
  bool _isUpdating = false;
  late Stream<List<CatalogListing>> _listingsStream;

  AdminService get _service => widget.adminService ?? AdminService.instance;

  @override
  void initState() {
    super.initState();
    _listingsStream = _service.watchAllListings();
  }

  Future<void> _toggleVisibility(CatalogListing item) async {
    setState(() => _isUpdating = true);
    try {
      await _service.setListingActive(
        productId: item.id,
        isActive: !item.isActive,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            !item.isActive
                ? '${item.title} restored to marketplace.'
                : '${item.title} hidden from marketplace.',
          ),
          backgroundColor: AppColors.sage,
        ),
      );
    } on AdminException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: const Color(0xFFD32F2F),
        ),
      );
    } finally {
      if (mounted) setState(() => _isUpdating = false);
    }
  }

  Future<void> _confirmDelete(CatalogListing item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Remove Listing'),
        content: Text(
          'Permanently delete "${item.title}" by ${item.maker}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Delete',
              style: TextStyle(color: Color(0xFFD32F2F)),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isUpdating = true);
    try {
      await _service.deleteListing(item.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Listing removed from catalog.'),
          backgroundColor: AppColors.sage,
        ),
      );
    } on AdminException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: const Color(0xFFD32F2F),
        ),
      );
    } finally {
      if (mounted) setState(() => _isUpdating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new,
              size: 18, color: AppColors.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Catalog Moderation',
          style: AppTypography.serif(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: Column(
            children: [
              Row(
                children: ['All', 'Products', 'Patterns'].map((tab) {
                  final isSel = _typeFilter == tab;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(tab),
                      selected: isSel,
                      onSelected: (_) => setState(() => _typeFilter = tab),
                      selectedColor: AppColors.primary,
                      backgroundColor: AppColors.surface,
                      showCheckmark: false,
                      labelStyle: AppTypography.sans(
                        fontSize: 12,
                        color: isSel ? Colors.white : AppColors.textPrimary,
                        fontWeight: isSel ? FontWeight.bold : FontWeight.w500,
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              if (_isUpdating) ...[
                const LinearProgressIndicator(
                  color: AppColors.primary,
                  backgroundColor: AppColors.blush,
                ),
                const SizedBox(height: 8),
              ],
              Expanded(
                child: StreamBuilder<List<CatalogListing>>(
                  stream: _listingsStream,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting &&
                        !snapshot.hasData) {
                      return const Center(
                        child: CircularProgressIndicator(
                          color: AppColors.primary,
                        ),
                      );
                    }
                    final all = snapshot.data ?? const [];
                    final filtered = all.where((item) {
                      if (_typeFilter == 'Products') return !item.isPattern;
                      if (_typeFilter == 'Patterns') return item.isPattern;
                      return true;
                    }).toList();

                    if (filtered.isEmpty) {
                      return Center(
                        child: Text(
                          'No listings to moderate.',
                          style: AppTypography.sans(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      );
                    }

                    return ListView.separated(
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final item = filtered[index];
                        return Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: item.isActive
                                  ? AppColors.borderLight
                                  : const Color(0xFFEF9A9A),
                            ),
                          ),
                          child: Row(
                            children: [
                              CrochetImage(
                                imagePath: item.imagePath,
                                width: 54,
                                height: 54,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.title,
                                      style: AppTypography.serif(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      '${item.maker} • ${item.category} • Rs ${item.price}',
                                      style: AppTypography.sans(
                                        fontSize: 11,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    Text(
                                      item.isActive ? 'Visible' : 'Hidden',
                                      style: AppTypography.sans(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: item.isActive
                                            ? AppColors.sageDark
                                            : const Color(0xFFC62828),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: item.isActive ? 'Hide' : 'Restore',
                                icon: Icon(
                                  item.isActive
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                  size: 18,
                                  color: AppColors.primary,
                                ),
                                onPressed: _isUpdating
                                    ? null
                                    : () => _toggleVisibility(item),
                              ),
                              IconButton(
                                tooltip: 'Delete',
                                icon: const Icon(
                                  Icons.delete_outline,
                                  size: 18,
                                  color: Color(0xFFD32F2F),
                                ),
                                onPressed: _isUpdating
                                    ? null
                                    : () => _confirmDelete(item),
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 3. Order Overview & Management Screen (Admin)
class AdminOrdersScreen extends StatefulWidget {
  final AdminService? adminService;
  final OrderService? orderService;

  const AdminOrdersScreen({
    super.key,
    this.adminService,
    this.orderService,
  });

  @override
  State<AdminOrdersScreen> createState() => _AdminOrdersScreenState();
}

class _AdminOrdersScreenState extends State<AdminOrdersScreen> {
  String _statusFilter = 'All';
  bool _isUpdating = false;
  late Stream<List<OrderRecord>> _ordersStream;

  AdminService get _adminService =>
      widget.adminService ?? AdminService.instance;
  OrderService get _orderService =>
      widget.orderService ?? OrderService.instance;

  @override
  void initState() {
    super.initState();
    _ordersStream = _adminService.watchAllOrders();
  }

  Future<void> _setStatus(OrderRecord order, OrderStatus newStatus) async {
    setState(() => _isUpdating = true);
    try {
      await _orderService.updateOrderStatus(order: order, newStatus: newStatus);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${order.orderNumber} updated to ${newStatus.name}.'),
          backgroundColor: AppColors.sage,
        ),
      );
    } on OrderException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: const Color(0xFFD32F2F),
        ),
      );
    } finally {
      if (mounted) setState(() => _isUpdating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new,
              size: 18, color: AppColors.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'All Marketplace Orders',
          style: AppTypography.serif(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: Column(
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    'All',
                    'Pending',
                    'Making',
                    'Shipped',
                    'Delivered',
                    'Cancelled',
                  ].map((tab) {
                    final isSel = _statusFilter == tab;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(tab),
                        selected: isSel,
                        onSelected: (_) => setState(() => _statusFilter = tab),
                        selectedColor: AppColors.primary,
                        backgroundColor: AppColors.surface,
                        showCheckmark: false,
                        labelStyle: AppTypography.sans(
                          fontSize: 12,
                          color: isSel ? Colors.white : AppColors.textPrimary,
                          fontWeight: isSel ? FontWeight.bold : FontWeight.w500,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 12),
              if (_isUpdating) ...[
                const LinearProgressIndicator(
                  color: AppColors.primary,
                  backgroundColor: AppColors.blush,
                ),
                const SizedBox(height: 8),
              ],
              Expanded(
                child: StreamBuilder<List<OrderRecord>>(
                  stream: _ordersStream,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting &&
                        !snapshot.hasData) {
                      return const Center(
                        child: CircularProgressIndicator(
                          color: AppColors.primary,
                        ),
                      );
                    }
                    final all = snapshot.data ?? const [];
                    final filtered = all.where((o) {
                      if (_statusFilter == 'All') return true;
                      return o.statusLabel.toLowerCase() ==
                          _statusFilter.toLowerCase();
                    }).toList();

                    if (filtered.isEmpty) {
                      return Center(
                        child: Text(
                          'No matching orders.',
                          style: AppTypography.sans(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      );
                    }

                    return ListView.separated(
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final order = filtered[index];
                        return Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.borderLight),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    '${order.orderNumber} • ${order.customerName}',
                                    style: AppTypography.sans(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.blush,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      order.statusLabel,
                                      style: AppTypography.sans(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${order.primaryMaker} • ${order.dateText} • Rs ${order.totalAmount}',
                                style: AppTypography.sans(
                                  fontSize: 11,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  OutlinedButton(
                                    onPressed: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (ctx) => OrderDetailScreen(
                                            order: order.toOrderItem(),
                                            orderRecord: order,
                                            orderService: _orderService,
                                            allowCustomerCancel: false,
                                            onBack: () => Navigator.pop(ctx),
                                          ),
                                        ),
                                      );
                                    },
                                    child: const Text('Inspect'),
                                  ),
                                  DropdownButton<OrderStatus>(
                                    value: order.status,
                                    underline: const SizedBox.shrink(),
                                    items: OrderStatus.values.map((s) {
                                      return DropdownMenuItem(
                                        value: s,
                                        child: Text(
                                          s.name[0].toUpperCase() +
                                              s.name.substring(1),
                                          style: AppTypography.sans(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                    onChanged: _isUpdating
                                        ? null
                                        : (val) {
                                            if (val != null &&
                                                val != order.status) {
                                              _setStatus(order, val);
                                            }
                                          },
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 4. Category Management Screen (Admin)
class AdminCategoriesScreen extends StatefulWidget {
  final AdminService? adminService;

  const AdminCategoriesScreen({super.key, this.adminService});

  @override
  State<AdminCategoriesScreen> createState() => _AdminCategoriesScreenState();
}

class _AdminCategoriesScreenState extends State<AdminCategoriesScreen> {
  late Stream<List<CategoryItem>> _categoriesStream;
  bool _isMutating = false;

  AdminService get _service => widget.adminService ?? AdminService.instance;

  @override
  void initState() {
    super.initState();
    _categoriesStream = _service.watchCategories();
  }

  Future<void> _showCategoryDialog({CategoryItem? existing}) async {
    final nameController = TextEditingController(text: existing?.name ?? '');
    final orderController = TextEditingController(
      text: (existing?.order ?? 5).toString(),
    );
    String selectedImage = existing?.imagePath ??
        LocalImageGallery.categoryImages.first.assetPath;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: Text(
            existing == null ? 'Add Category' : 'Edit Category',
            style: AppTypography.serif(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: 'Category Name'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: orderController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Display Order'),
                ),
                const SizedBox(height: 12),
                Text(
                  'Category Image',
                  style: AppTypography.sans(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: LocalImageGallery.categoryImages.map((opt) {
                    final isSel = selectedImage == opt.assetPath;
                    return GestureDetector(
                      onTap: () =>
                          setDialogState(() => selectedImage = opt.assetPath),
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isSel
                                ? AppColors.primary
                                : Colors.transparent,
                            width: 2,
                          ),
                        ),
                        child: CrochetImage(
                          imagePath: opt.assetPath,
                          width: 48,
                          height: 48,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogCtx, true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    final name = nameController.text.trim();
    final order = int.tryParse(orderController.text.trim()) ?? 5;
    nameController.dispose();
    orderController.dispose();

    if (saved != true || !mounted) return;
    setState(() => _isMutating = true);
    try {
      await _service.saveCategory(
        existingId: existing?.id,
        name: name,
        imagePath: selectedImage,
        order: order,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Category "$name" saved!'),
          backgroundColor: AppColors.sage,
        ),
      );
    } on AdminException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: const Color(0xFFD32F2F),
        ),
      );
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _deleteCategory(CategoryItem cat) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Delete Category'),
        content: Text('Delete category "${cat.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Delete',
              style: TextStyle(color: Color(0xFFD32F2F)),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isMutating = true);
    try {
      await _service.deleteCategory(cat.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Category deleted.'),
          backgroundColor: AppColors.sage,
        ),
      );
    } on AdminException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: const Color(0xFFD32F2F),
        ),
      );
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new,
              size: 18, color: AppColors.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Categories',
          style: AppTypography.serif(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.add, color: AppColors.primary),
            onPressed: _isMutating ? null : () => _showCategoryDialog(),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: Column(
            children: [
              if (_isMutating) ...[
                const LinearProgressIndicator(
                  color: AppColors.primary,
                  backgroundColor: AppColors.blush,
                ),
                const SizedBox(height: 8),
              ],
              Expanded(
                child: StreamBuilder<List<CategoryItem>>(
                  stream: _categoriesStream,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting &&
                        !snapshot.hasData) {
                      return const Center(
                        child: CircularProgressIndicator(
                          color: AppColors.primary,
                        ),
                      );
                    }
                    final categories = snapshot.data ?? const [];
                    if (categories.isEmpty) {
                      return Center(
                        child: Text(
                          'No categories yet. Tap + to add one.',
                          style: AppTypography.sans(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      );
                    }
                    return ListView.separated(
                      itemCount: categories.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final cat = categories[index];
                        return Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.borderLight),
                          ),
                          child: Row(
                            children: [
                              CrochetImage(
                                imagePath: cat.imagePath,
                                width: 46,
                                height: 46,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      cat.name,
                                      style: AppTypography.sans(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      'Order #${cat.order}',
                                      style: AppTypography.sans(
                                        fontSize: 11,
                                        color: AppColors.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.edit_outlined,
                                  size: 18,
                                  color: AppColors.primary,
                                ),
                                onPressed: _isMutating
                                    ? null
                                    : () => _showCategoryDialog(existing: cat),
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.delete_outline,
                                  size: 18,
                                  color: Color(0xFFD32F2F),
                                ),
                                onPressed: _isMutating
                                    ? null
                                    : () => _deleteCategory(cat),
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: _isMutating ? null : () => _showCategoryDialog(),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add Category'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
