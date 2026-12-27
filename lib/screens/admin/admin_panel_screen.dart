import 'package:flutter/material.dart';

import '../../models/user_profile.dart';
import '../../services/admin_service.dart';
import '../../services/auth_service.dart';
import '../../services/demo_data_seeder_service.dart';
import '../../theme/app_theme.dart';
import '../../viewmodels/admin_viewmodels.dart';
import 'admin_management_screens.dart';
import 'admin_support_screens.dart';

class AdminPanelScreen extends StatefulWidget {
  final VoidCallback onVendorsTap;
  final VoidCallback onNotificationTap;
  final String? adminUid;
  final AdminService? adminService;
  final DemoDataSeederService? demoSeederService;

  const AdminPanelScreen({
    super.key,
    required this.onVendorsTap,
    required this.onNotificationTap,
    this.adminUid,
    this.adminService,
    this.demoSeederService,
  });

  @override
  State<AdminPanelScreen> createState() => _AdminPanelScreenState();
}

class _AdminPanelScreenState extends State<AdminPanelScreen> {
  late final AdminPanelViewModel _viewModel;

  String get _resolvedAdminUid => widget.adminUid?.trim().isNotEmpty == true
      ? widget.adminUid!.trim()
      : (AuthService.instance.currentUser?.uid ?? '');

  @override
  void initState() {
    super.initState();
    _viewModel = AdminPanelViewModel(
      adminUid: _resolvedAdminUid,
      adminService: widget.adminService,
      demoSeederService: widget.demoSeederService,
    );
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  String _formatCompactSales(int total) {
    if (total >= 1000000) {
      return 'Rs ${(total / 1000000).toStringAsFixed(1)}M';
    }
    if (total >= 1000) {
      return 'Rs ${(total / 1000).toStringAsFixed(1)}k';
    }
    return 'Rs $total';
  }

  Future<void> _approveVendor(VendorApplication vendor) async {
    final error = await _viewModel.approveVendor(vendor);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error ?? '${vendor.studioName} approved as vendor!',
        ),
        backgroundColor:
            error == null ? AppColors.sage : const Color(0xFFD32F2F),
      ),
    );
  }

  Future<void> _rejectVendor(VendorApplication vendor) async {
    final error = await _viewModel.rejectVendor(vendor);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error ?? '${vendor.studioName} application rejected.',
        ),
        backgroundColor:
            error == null ? AppColors.primary : const Color(0xFFD32F2F),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _viewModel,
          builder: (context, _) {
            final totalSales = _viewModel.totalSales;
            final dailyTotals = _viewModel.dailySalesTotals;
            final maxDaily = _viewModel.maxDailySales;
            final pendingApprovals = _viewModel.pendingApprovals;
            final activeVendorCount = _viewModel.activeVendorCount;
            final customerCount = _viewModel.customerCount;
            final service = _viewModel.adminService;

            return SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20.0,
                        vertical: 12.0,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Header
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Only you • Owner',
                                    style: AppTypography.sans(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Admin Panel',
                                    style: AppTypography.serif(
                                      fontSize: 22,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                              InkWell(
                                onTap: widget.onNotificationTap,
                                borderRadius: BorderRadius.circular(20),
                                child: Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: AppColors.surface,
                                    shape: BoxShape.circle,
                                    border:
                                        Border.all(color: AppColors.borderLight),
                                  ),
                                  child: const Icon(
                                    Icons.notifications_none_outlined,
                                    size: 22,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),

                          // 4 Summary Metric Cards (live Firestore stats)
                          Row(
                            children: [
                              _buildMetricCard(
                                value: _formatCompactSales(totalSales),
                                label: 'Total sales',
                                icon: Icons.show_chart,
                                iconColor: AppColors.primary,
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => AdminOrdersScreen(
                                      adminService: service,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              _buildMetricCard(
                                value: '${_viewModel.totalOrders}',
                                label: 'Orders',
                                icon: Icons.inventory_2_outlined,
                                iconColor: const Color(0xFFD47A22),
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => AdminOrdersScreen(
                                      adminService: service,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              _buildMetricCard(
                                value: '$activeVendorCount',
                                label: 'Active vendors',
                                icon: Icons.storefront_outlined,
                                iconColor: AppColors.sage,
                                onTap: widget.onVendorsTap,
                              ),
                              const SizedBox(width: 12),
                              _buildMetricCard(
                                value: '$customerCount',
                                label: 'Customers',
                                icon: Icons.people_outline,
                                iconColor: const Color(0xFF2C6496),
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => AdminUsersScreen(
                                      adminService: _viewModel.adminService,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 22),

                          // Weekly Sales Chart (computed from Firestore orders)
                          Text(
                            'Sales this week',
                            style: AppTypography.serif(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: AppColors.borderLight),
                            ),
                            child: SizedBox(
                              height: 110,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceAround,
                                children: List.generate(7, (idx) {
                                  const days = [
                                    'M',
                                    'T',
                                    'W',
                                    'T',
                                    'F',
                                    'S',
                                    'S',
                                  ];
                                  final val = dailyTotals[idx];
                                  final isPeak = val > 0 && val == maxDaily;
                                  final barHeight = val == 0
                                      ? 14.0
                                      : (20 + (val / maxDaily) * 70)
                                          .clamp(16.0, 92.0);
                                  return _buildBar(
                                    height: barHeight,
                                    day: days[idx],
                                    isPeak: isPeak,
                                  );
                                }),
                              ),
                            ),
                          ),
                          const SizedBox(height: 22),

                          // Management Shortcuts
                          Text(
                            'Marketplace management',
                            style: AppTypography.serif(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _buildQuickActionChip(
                                icon: Icons.people_outline,
                                label: 'Users',
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => AdminUsersScreen(
                                      adminService: service,
                                    ),
                                  ),
                                ),
                              ),
                              _buildQuickActionChip(
                                icon: Icons.inventory_2_outlined,
                                label: 'Products & Patterns',
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        AdminCatalogModerationScreen(
                                      adminService: service,
                                      adminUid: _resolvedAdminUid,
                                    ),
                                  ),
                                ),
                              ),
                              _buildQuickActionChip(
                                icon: Icons.local_shipping_outlined,
                                label: 'Orders',
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => AdminOrdersScreen(
                                      adminService: service,
                                    ),
                                  ),
                                ),
                              ),
                              _buildQuickActionChip(
                                icon: Icons.category_outlined,
                                label: 'Categories',
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => AdminCategoriesScreen(
                                      adminService: service,
                                    ),
                                  ),
                                ),
                              ),
                              _buildQuickActionChip(
                                icon: Icons.storefront_outlined,
                                label: 'Vendors',
                                onTap: widget.onVendorsTap,
                              ),
                              _buildQuickActionChip(
                                icon: Icons.star_outline,
                                label: 'Reviews',
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        AdminReviewsScreen(adminService: service),
                                  ),
                                ),
                              ),
                              _buildQuickActionChip(
                                icon: Icons.auto_awesome_outlined,
                                label: 'Custom requests',
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        AdminRequestsScreen(adminService: service),
                                  ),
                                ),
                              ),
                              _buildQuickActionChip(
                                icon: Icons.support_agent,
                                label: _viewModel.openTicketCount > 0
                                    ? 'Support (${_viewModel.openTicketCount})'
                                    : 'Support',
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        AdminTicketsScreen(adminService: service),
                                  ),
                                ),
                              ),
                              _buildQuickActionChip(
                                icon: Icons.campaign_outlined,
                                label: 'Announcement',
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        AdminAnnouncementScreen(adminService: service),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 22),

                          // Vendor Approvals (real Firestore pending applications)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                child: Text(
                                  'Vendor approvals (${pendingApprovals.length})',
                                  style: AppTypography.serif(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                              GestureDetector(
                                onTap: widget.onVendorsTap,
                                child: Text(
                                  'View all',
                                  style: AppTypography.sans(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          if (pendingApprovals.isEmpty)
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(16),
                                border:
                                    Border.all(color: AppColors.borderLight),
                              ),
                              child: Text(
                                'No pending vendor applications right now.',
                                textAlign: TextAlign.center,
                                style: AppTypography.sans(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            )
                          else
                            ...pendingApprovals.map(_buildApprovalRow),
                          const SizedBox(height: 16),
                        ],
                      ),
                    );
          },
        ),
      ),
    );
  }

  Widget _buildQuickActionChip({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return ActionChip(
      onPressed: onTap,
      avatar: Icon(icon, size: 16, color: AppColors.primary),
      label: Text(
        label,
        style: AppTypography.sans(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
      ),
      backgroundColor: AppColors.surface,
      side: const BorderSide(color: AppColors.borderLight),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    );
  }

  Widget _buildMetricCard({
    required String value,
    required String label,
    required IconData icon,
    required Color iconColor,
    VoidCallback? onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.borderLight),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 20, color: iconColor),
              const SizedBox(height: 8),
              Text(
                value,
                style: AppTypography.sans(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: AppTypography.sans(
                  fontSize: 11,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBar({
    required double height,
    required String day,
    required bool isPeak,
  }) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Flexible(
          child: Container(
            width: 22,
            height: height,
            decoration: BoxDecoration(
              color: isPeak ? AppColors.primary : const Color(0xFFC3D8CE),
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          day,
          style: AppTypography.sans(
            fontSize: 10,
            fontWeight: isPeak ? FontWeight.bold : FontWeight.w500,
            color: isPeak ? AppColors.primary : AppColors.textMuted,
          ),
        ),
      ],
    );
  }

  Widget _buildApprovalRow(VendorApplication vendor) {
    final letter = vendor.studioName.isNotEmpty
        ? vendor.studioName[0].toUpperCase()
        : 'S';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.blush,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
              child: Text(
                letter,
                style: AppTypography.sans(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  vendor.studioName,
                  style: AppTypography.sans(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  vendor.location,
                  style: AppTypography.sans(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: _viewModel.isUpdatingVendor
                ? null
                : () => _rejectVendor(vendor),
            child: Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: AppColors.surfaceWarm,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: const Icon(
                Icons.close,
                size: 14,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: _viewModel.isUpdatingVendor
                ? null
                : () => _approveVendor(vendor),
            child: Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: AppColors.sage,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.check, size: 14, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}
