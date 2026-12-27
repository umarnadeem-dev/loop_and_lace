import 'package:flutter/material.dart';

import '../../models/app_models.dart';
import '../../models/catalog_models.dart';
import '../../models/marketplace_models.dart';
import '../../models/user_profile.dart';
import '../../services/admin_service.dart';
import '../../services/auth_service.dart';
import '../../services/catalog_service.dart';
import '../../services/order_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/local_image_gallery.dart';
import '../../utils/screen_catalog.dart';
import '../../viewmodels/admin_viewmodels.dart';
import '../../widgets/crochet_image.dart';
import '../../widgets/profile_avatar.dart';
import '../../widgets/single_image_picker_sheet.dart';
import '../customer/order_detail_screen.dart';
import '../vendor/new_listing_screen.dart';
import 'admin_widgets.dart';

/// 1. User Management Screen (Admin)
class AdminUsersScreen extends StatefulWidget {
  final AdminService? adminService;

  const AdminUsersScreen({super.key, this.adminService});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  final TextEditingController _searchController = TextEditingController();
  late final AdminUsersViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = AdminUsersViewModel(adminService: widget.adminService);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _editUser(UserProfile user) async {
    final values = await showAdminTextDialog(
      context,
      title: 'Edit User',
      fields: {
        'Full name': user.name,
        'Phone': user.phone,
        'City': user.city,
        'Bio': user.bio,
      },
    );
    if (values == null) return;
    final error = await _viewModel.updateDetails(
      user,
      name: values[0],
      phone: values[1],
      city: values[2],
      bio: values[3],
    );
    if (mounted) showAdminResult(context, error, 'User details saved.');
  }

  Future<void> _toggleBlocked(UserProfile user) async {
    final block = !user.isBlocked;
    if (block) {
      final confirmed = await confirmAdminAction(
        context,
        title: 'Block Account',
        message:
            '${user.displayNameOrEmail} will no longer be able to use the app until you unblock them.',
        action: 'Block',
      );
      if (!confirmed) return;
    }
    final error = await _viewModel.setBlocked(user, block);
    if (mounted) {
      showAdminResult(
        context,
        error,
        '${user.displayNameOrEmail} ${block ? 'blocked' : 'unblocked'}.',
      );
    }
  }

  Future<void> _toggleRole(UserProfile user) async {
    if (user.role == AppRole.admin) return;
    final targetRole =
        user.role == AppRole.vendor ? AppRole.customer : AppRole.vendor;
    final error = await _viewModel.toggleUserRole(user);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error ??
              '${user.displayNameOrEmail} role changed to ${UserProfile.roleToString(targetRole)}.',
        ),
        backgroundColor:
            error == null ? AppColors.sage : const Color(0xFFD32F2F),
      ),
    );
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
          child: ListenableBuilder(
            listenable: _viewModel,
            builder: (context, _) {
              final filtered = _viewModel.filteredUsers;
              return Column(
                children: [
                  TextField(
                    controller: _searchController,
                    onChanged: _viewModel.setSearchQuery,
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: 'Search users by name or email...',
                      prefixIcon: const Icon(Icons.search, size: 18),
                      filled: true,
                      fillColor: AppColors.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide:
                            const BorderSide(color: AppColors.borderLight),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: ['All', 'customer', 'vendor', 'admin']
                          .map((role) {
                        final isSel = _viewModel.roleFilter == role;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(
                              role == 'All'
                                  ? 'All'
                                  : '${role[0].toUpperCase()}${role.substring(1)}',
                            ),
                            selected: isSel,
                            onSelected: (_) => _viewModel.setRoleFilter(role),
                            selectedColor: AppColors.primary,
                            backgroundColor: AppColors.surface,
                            showCheckmark: false,
                            labelStyle: AppTypography.sans(
                              fontSize: 12,
                              color: isSel
                                  ? Colors.white
                                  : AppColors.textPrimary,
                              fontWeight:
                                  isSel ? FontWeight.bold : FontWeight.w500,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_viewModel.isUpdating) ...[
                    const LinearProgressIndicator(
                      color: AppColors.primary,
                      backgroundColor: AppColors.blush,
                    ),
                    const SizedBox(height: 8),
                  ],
                  Expanded(
                    child: _viewModel.isLoading
                        ? const Center(
                            child: CircularProgressIndicator(
                              color: AppColors.primary,
                            ),
                          )
                        : filtered.isEmpty
                            ? Center(
                                child: Text(
                                  _viewModel.hasError
                                      ? 'Unable to load this list. Please check your connection and admin access.'
                                      : 'No matching users found.',
                                  style: AppTypography.sans(
                                    fontSize: 13,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              )
                            : ListView.separated(
                                itemCount: filtered.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (context, index) {
                                  final user = filtered[index];
                                  final roleStr =
                                      UserProfile.roleToString(user.role);
                                  return Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: AppColors.surface,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                          color: AppColors.borderLight),
                                    ),
                                    child: Row(
                                      children: [
                                        ProfileAvatar(
                                          name: user.displayNameOrEmail,
                                          imagePath: user.photoUrl,
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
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
                                                  color:
                                                      AppColors.textSecondary,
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
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                          child: Text(
                                            user.isBlocked
                                                ? 'BLOCKED'
                                                : roleStr.toUpperCase(),
                                            style: AppTypography.sans(
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                        ),
                                        PopupMenuButton<String>(
                                          tooltip: 'Manage user',
                                          enabled: !_viewModel.isUpdating,
                                          icon: const Icon(
                                            Icons.more_vert,
                                            size: 18,
                                            color: AppColors.primary,
                                          ),
                                          onSelected: (action) =>
                                              switch (action) {
                                            'edit' => _editUser(user),
                                            'role' => _toggleRole(user),
                                            _ => _toggleBlocked(user),
                                          },
                                          itemBuilder: (_) => [
                                            const PopupMenuItem(
                                              value: 'edit',
                                              child: Text('Edit details'),
                                            ),
                                            if (user.role !=
                                                AppRole.admin) ...[
                                              PopupMenuItem(
                                                value: 'role',
                                                child: Text(
                                                  user.role == AppRole.vendor
                                                      ? 'Change to customer'
                                                      : 'Change to vendor',
                                                ),
                                              ),
                                              PopupMenuItem(
                                                value: 'block',
                                                child: Text(
                                                  user.isBlocked
                                                      ? 'Unblock account'
                                                      : 'Block account',
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// 2. Product & Pattern Moderation Screen (Admin)
class AdminCatalogModerationScreen extends StatefulWidget {
  final AdminService? adminService;
  final CatalogService? catalogService;
  final String? adminUid;

  const AdminCatalogModerationScreen({
    super.key,
    this.adminService,
    this.catalogService,
    this.adminUid,
  });

  @override
  State<AdminCatalogModerationScreen> createState() =>
      _AdminCatalogModerationScreenState();
}

class _AdminCatalogModerationScreenState
    extends State<AdminCatalogModerationScreen> {
  late final AdminCatalogModerationViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = AdminCatalogModerationViewModel(
      adminService: widget.adminService,
    );
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  /// Opens the listing form; [existing] is null for a new listing.
  void _openForm([CatalogListing? existing]) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (ctx) => NewListingScreen(
          vendorId: widget.adminUid?.trim().isNotEmpty == true
              ? widget.adminUid
              : AuthService.instance.currentUser?.uid,
          studioName: 'Loop & Lace Studio',
          existingListing: existing,
          studios: _viewModel.activeVendors,
          catalogService: widget.catalogService,
          onBack: () => Navigator.pop(ctx),
          onPublish: () => Navigator.pop(ctx),
        ),
      ),
    );
  }

  Future<void> _toggleVisibility(CatalogListing item) async {
    final error = await _viewModel.toggleVisibility(item);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error ??
              (!item.isActive || item.hiddenByAdmin
                  ? '${item.title} restored to marketplace.'
                  : '${item.title} hidden from marketplace.'),
        ),
        backgroundColor:
            error == null ? AppColors.sage : const Color(0xFFD32F2F),
      ),
    );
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

    final error = await _viewModel.deleteListing(item);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(error ?? 'Listing removed from catalog.'),
        backgroundColor:
            error == null ? AppColors.sage : const Color(0xFFD32F2F),
      ),
    );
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
          'Products & Patterns',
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
          child: ListenableBuilder(
            listenable: _viewModel,
            builder: (context, _) {
              final filtered = _viewModel.filteredListings;
              return Column(
                children: [
                  AdminSearchField(
                    hint: 'Search by title, studio, or category...',
                    onChanged: _viewModel.setSearchQuery,
                  ),
                  const SizedBox(height: 10),
                  AdminFilterChips(
                    filters: AdminCatalogModerationViewModel.filters,
                    selected: _viewModel.typeFilter,
                    onSelected: _viewModel.setTypeFilter,
                  ),
                  const SizedBox(height: 12),
                  if (_viewModel.isUpdating) ...[
                    const LinearProgressIndicator(
                      color: AppColors.primary,
                      backgroundColor: AppColors.blush,
                    ),
                    const SizedBox(height: 8),
                  ],
                  Expanded(
                    child: _viewModel.isLoading
                        ? const Center(
                            child: CircularProgressIndicator(
                              color: AppColors.primary,
                            ),
                          )
                        : filtered.isEmpty
                            ? Center(
                                child: Text(
                                  _viewModel.hasError
                                      ? 'Unable to load this list. Please check your connection and admin access.'
                                      : 'No listings to moderate.',
                                  style: AppTypography.sans(
                                    fontSize: 13,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              )
                            : ListView.separated(
                                itemCount: filtered.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (context, index) {
                                  final item = filtered[index];
                                  return Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: AppColors.surface,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: item.isVisible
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
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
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
                                                  color:
                                                      AppColors.textSecondary,
                                                ),
                                              ),
                                              Text(
                                                item.isVisible
                                                    ? 'Visible'
                                                    : item.vendorSuspended
                                                        ? 'Studio suspended'
                                                        : 'Hidden',
                                                style: AppTypography.sans(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.bold,
                                                  color: item.isVisible
                                                      ? AppColors.sageDark
                                                      : const Color(0xFFC62828),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        IconButton(
                                          tooltip: 'Edit',
                                          icon: const Icon(
                                            Icons.edit_outlined,
                                            size: 18,
                                            color: AppColors.primary,
                                          ),
                                          onPressed: _viewModel.isUpdating
                                              ? null
                                              : () => _openForm(item),
                                        ),
                                        IconButton(
                                          tooltip:
                                              item.isActive && !item.hiddenByAdmin
                                                  ? 'Hide'
                                                  : 'Restore',
                                          icon: Icon(
                                            item.isActive && !item.hiddenByAdmin
                                                ? Icons.visibility_off_outlined
                                                : Icons.visibility_outlined,
                                            size: 18,
                                            color: AppColors.primary,
                                          ),
                                          onPressed: _viewModel.isUpdating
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
                                          onPressed: _viewModel.isUpdating
                                              ? null
                                              : () => _confirmDelete(item),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: _openForm,
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Add Product or Pattern'),
                    ),
                  ),
                ],
              );
            },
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
  late final AdminOrdersViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = AdminOrdersViewModel(
      adminService: widget.adminService,
      orderService: widget.orderService,
    );
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _deleteOrder(OrderRecord order) async {
    final confirmed = await confirmAdminAction(
      context,
      title: 'Delete Order',
      message:
          'Permanently delete order ${order.orderNumber} of ${order.customerName}? To stop an order but keep its record, set it to Cancelled instead.',
    );
    if (!confirmed) return;
    final error = await _viewModel.deleteOrder(order);
    if (mounted) showAdminResult(context, error, 'Order deleted.');
  }

  Future<void> _setStatus(OrderRecord order, OrderStatus newStatus) async {
    final error = await _viewModel.setOrderStatus(order, newStatus);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error ?? '${order.orderNumber} updated to ${newStatus.name}.',
        ),
        backgroundColor:
            error == null ? AppColors.sage : const Color(0xFFD32F2F),
      ),
    );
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
          child: ListenableBuilder(
            listenable: _viewModel,
            builder: (context, _) {
              final filtered = _viewModel.filteredOrders;
              return Column(
                children: [
                  AdminSearchField(
                    hint: 'Search by order number, customer, or studio...',
                    onChanged: _viewModel.setSearchQuery,
                  ),
                  const SizedBox(height: 10),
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
                        final isSel = _viewModel.statusFilter == tab;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(tab),
                            selected: isSel,
                            onSelected: (_) => _viewModel.setStatusFilter(tab),
                            selectedColor: AppColors.primary,
                            backgroundColor: AppColors.surface,
                            showCheckmark: false,
                            labelStyle: AppTypography.sans(
                              fontSize: 12,
                              color:
                                  isSel ? Colors.white : AppColors.textPrimary,
                              fontWeight:
                                  isSel ? FontWeight.bold : FontWeight.w500,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_viewModel.isUpdating) ...[
                    const LinearProgressIndicator(
                      color: AppColors.primary,
                      backgroundColor: AppColors.blush,
                    ),
                    const SizedBox(height: 8),
                  ],
                  Expanded(
                    child: _viewModel.isLoading
                        ? const Center(
                            child: CircularProgressIndicator(
                              color: AppColors.primary,
                            ),
                          )
                        : filtered.isEmpty
                            ? Center(
                                child: Text(
                                  _viewModel.hasError
                                      ? 'Unable to load this list. Please check your connection and admin access.'
                                      : 'No matching orders.',
                                  style: AppTypography.sans(
                                    fontSize: 13,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              )
                            : ListView.separated(
                                itemCount: filtered.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 10),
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
                                  Expanded(
                                    child: Text(
                                      '${order.orderNumber} • ${order.customerName}',
                                      style: AppTypography.sans(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.textPrimary,
                                      ),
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
                                            orderService: _viewModel.orderService,
                                            allowCustomerCancel: false,
                                            onBack: () => Navigator.pop(ctx),
                                          ),
                                        ),
                                      );
                                    },
                                    child: const Text('Inspect'),
                                  ),
                                  const Spacer(),
                                  IconButton(
                                    tooltip: 'Delete order',
                                    icon: const Icon(
                                      Icons.delete_outline,
                                      size: 18,
                                      color: adminDanger,
                                    ),
                                    onPressed: _viewModel.isUpdating
                                        ? null
                                        : () => _deleteOrder(order),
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
                                    onChanged: _viewModel.isUpdating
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
                    ),
                  ),
                ],
              );
            },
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
  late final AdminCategoriesViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = AdminCategoriesViewModel(adminService: widget.adminService);
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _showCategoryDialog({CategoryItem? existing}) async {
    final nameController = TextEditingController(text: existing?.name ?? '');
    final orderController = TextEditingController(
      text: (existing?.order ?? _viewModel.categories.length + 1).toString(),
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
                Row(
                  children: [
                    CrochetImage(
                      imagePath: selectedImage,
                      width: 64,
                      height: 64,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    const SizedBox(width: 12),
                    OutlinedButton(
                      onPressed: () async {
                        final image = await showSingleImagePicker(
                          dialogCtx,
                          title: 'Category image',
                        );
                        if (image != null && dialogCtx.mounted) {
                          setDialogState(() => selectedImage = image);
                        }
                      },
                      child: const Text('Change image'),
                    ),
                  ],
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
    final error = await _viewModel.saveCategory(
      existingId: existing?.id,
      name: name,
      imagePath: selectedImage,
      order: order,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(error ?? 'Category "$name" saved!'),
        backgroundColor:
            error == null ? AppColors.sage : const Color(0xFFD32F2F),
      ),
    );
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

    final error = await _viewModel.deleteCategory(cat);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(error ?? 'Category deleted.'),
        backgroundColor:
            error == null ? AppColors.sage : const Color(0xFFD32F2F),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final isMutating = _viewModel.isMutating;
        final categories = _viewModel.categories;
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
                onPressed: isMutating ? null : () => _showCategoryDialog(),
              ),
            ],
          ),
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: Column(
                children: [
                  if (isMutating) ...[
                    const LinearProgressIndicator(
                      color: AppColors.primary,
                      backgroundColor: AppColors.blush,
                    ),
                    const SizedBox(height: 8),
                  ],
                  Expanded(
                    child: _viewModel.isLoading
                        ? const Center(
                            child: CircularProgressIndicator(
                              color: AppColors.primary,
                            ),
                          )
                        : categories.isEmpty
                            ? Center(
                                child: Text(
                                  _viewModel.hasError
                                      ? 'Unable to load this list. Please check your connection and admin access.'
                                      : 'No categories yet. Tap + to add one.',
                                  style: AppTypography.sans(
                                    fontSize: 13,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              )
                            : ListView.separated(
                                itemCount: categories.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (context, index) {
                                  final cat = categories[index];
                                  return Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: AppColors.surface,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                          color: AppColors.borderLight),
                                    ),
                                    child: Row(
                                      children: [
                                        CrochetImage(
                                          imagePath: cat.imagePath,
                                          width: 46,
                                          height: 46,
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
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
                                          onPressed: isMutating
                                              ? null
                                              : () => _showCategoryDialog(
                                                  existing: cat),
                                        ),
                                        IconButton(
                                          icon: const Icon(
                                            Icons.delete_outline,
                                            size: 18,
                                            color: Color(0xFFD32F2F),
                                          ),
                                          onPressed: isMutating
                                              ? null
                                              : () => _deleteCategory(cat),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: isMutating ? null : () => _showCategoryDialog(),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Add Category'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
