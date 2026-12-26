import 'package:flutter/material.dart';

import '../../models/app_models.dart';
import '../../models/catalog_models.dart';
import '../../models/marketplace_models.dart';
import '../../services/auth_service.dart';
import '../../services/catalog_service.dart';
import '../../services/engagement_service.dart';
import '../../services/order_service.dart';
import '../../theme/app_theme.dart';

class VendorDashboardScreen extends StatefulWidget {
  final String? vendorId;
  final VoidCallback onNewListingTap;
  final VoidCallback onOrdersTap;
  final VoidCallback? onListingsTap;
  final VoidCallback? onCustomOrdersTap;
  final VoidCallback onNotificationTap;
  final String studioName;
  final OrderService? orderService;
  final CatalogService? catalogService;
  final EngagementService? engagementService;

  const VendorDashboardScreen({
    super.key,
    this.vendorId,
    required this.onNewListingTap,
    required this.onOrdersTap,
    this.onListingsTap,
    this.onCustomOrdersTap,
    required this.onNotificationTap,
    this.studioName = 'Sage Studio',
    this.orderService,
    this.catalogService,
    this.engagementService,
  });

  @override
  State<VendorDashboardScreen> createState() => _VendorDashboardScreenState();
}

class _VendorDashboardScreenState extends State<VendorDashboardScreen> {
  late Stream<List<OrderRecord>> _ordersStream;
  late Stream<List<CatalogListing>> _catalogStream;
  late Stream<List<ProductReview>> _reviewsStream;

  OrderService get _orderService => widget.orderService ?? OrderService.instance;
  CatalogService get _catalogService =>
      widget.catalogService ?? CatalogService.instance;
  EngagementService get _engagementService =>
      widget.engagementService ?? EngagementService.instance;

  String get _resolvedVendorId => widget.vendorId?.trim().isNotEmpty == true
      ? widget.vendorId!.trim()
      : (AuthService.instance.currentUser?.uid ?? '');

  @override
  void initState() {
    super.initState();
    _initStreams();
  }

  void _initStreams() {
    _ordersStream = _orderService.watchVendorOrders(
      _resolvedVendorId,
      studioName: widget.studioName,
    );
    _catalogStream =
        _catalogService.watchListings(vendorId: _resolvedVendorId);
    _reviewsStream = _engagementService.watchReviews(
      vendorId: _resolvedVendorId,
      makerName: widget.studioName,
    );
  }

  @override
  void didUpdateWidget(covariant VendorDashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.vendorId != widget.vendorId ||
        oldWidget.studioName != widget.studioName) {
      _initStreams();
    }
  }

  String _formatRs(int amount) {
    return 'Rs ${amount.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]},')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: StreamBuilder<List<OrderRecord>>(
          stream: _ordersStream,
          builder: (context, orderSnap) {
            final orders = orderSnap.data ?? const <OrderRecord>[];
            final activeEarnings = orders
                .where((o) => o.status != OrderStatus.cancelled)
                .fold<int>(0, (sum, o) => sum + o.totalAmount);

            return StreamBuilder<List<CatalogListing>>(
              stream: _catalogStream,
              builder: (context, catalogSnap) {
                final listings = catalogSnap.data ?? const <CatalogListing>[];

                return StreamBuilder<List<ProductReview>>(
                  stream: _reviewsStream,
                  builder: (context, reviewSnap) {
                    final reviews = reviewSnap.data ?? const <ProductReview>[];
                    final avgRating = reviews.isNotEmpty
                        ? (reviews.fold<double>(0, (s, r) => s + r.rating) /
                                reviews.length)
                            .toStringAsFixed(1)
                        : '5.0';

                    return SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20.0,
                        vertical: 12.0,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    widget.studioName,
                                    style: AppTypography.sans(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Vendor Studio',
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

                          // Hero Earnings Card (live Firestore total)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [
                                  Color(0xFF8B254D),
                                  Color(0xFFA1355E),
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(22),
                              boxShadow: [
                                BoxShadow(
                                  color:
                                      AppColors.primary.withValues(alpha: 0.25),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Total studio earnings',
                                  style: AppTypography.sans(
                                    fontSize: 12,
                                    color: Colors.white.withValues(alpha: 0.85),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  _formatRs(activeEarnings),
                                  style: AppTypography.serif(
                                    fontSize: 28,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.trending_up,
                                      size: 13,
                                      color: Colors.white,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      '${orders.where((o) => o.status != OrderStatus.cancelled).length} active/completed orders',
                                      style: AppTypography.sans(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),

                          // 3 Quick Stat Badges
                          Row(
                            children: [
                              _buildStatTile(
                                value: '${orders.length}',
                                label: 'Orders',
                                icon: Icons.shopping_bag_outlined,
                                onTap: widget.onOrdersTap,
                              ),
                              const SizedBox(width: 10),
                              _buildStatTile(
                                value: '${listings.length}',
                                label: 'Catalog',
                                icon: Icons.menu_book_outlined,
                                onTap: widget.onListingsTap,
                              ),
                              const SizedBox(width: 10),
                              _buildStatTile(
                                value: avgRating,
                                label: 'Rating',
                                icon: Icons.star_outline,
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),

                          GestureDetector(
                            onTap: widget.onNewListingTap,
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              decoration: BoxDecoration(
                                color: AppColors.blush.withValues(alpha: 0.4),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: AppColors.primaryLight
                                      .withValues(alpha: 0.6),
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  '+ New product / pattern',
                                  style: AppTypography.sans(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (widget.onCustomOrdersTap != null) ...[
                            const SizedBox(height: 10),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: widget.onCustomOrdersTap,
                                icon: const Icon(
                                  Icons.auto_awesome,
                                  size: 16,
                                  color: AppColors.primary,
                                ),
                                label: Text(
                                  'Manage Custom Order Requests',
                                  style: AppTypography.sans(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.primary,
                                  ),
                                ),
                                style: OutlinedButton.styleFrom(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 12),
                                  side: const BorderSide(
                                    color: AppColors.border,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 24),

                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Recent orders',
                                style: AppTypography.serif(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              GestureDetector(
                                onTap: widget.onOrdersTap,
                                child: Text(
                                  'See all',
                                  style: AppTypography.sans(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          if (orders.isEmpty)
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(18),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(14),
                                border:
                                    Border.all(color: AppColors.borderLight),
                              ),
                              child: Text(
                                'No studio orders received yet.',
                                textAlign: TextAlign.center,
                                style: AppTypography.sans(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            )
                          else
                            ...orders.take(4).map((order) {
                              final firstTitle = order.items.isNotEmpty
                                  ? order.items.first.title
                                  : 'Crochet Order';
                              Color statusBg = AppColors.statusPending;
                              Color statusColor = AppColors.statusPendingText;
                              if (order.status == OrderStatus.shipped) {
                                statusBg = AppColors.statusShipped;
                                statusColor = AppColors.statusShippedText;
                              } else if (order.status == OrderStatus.making) {
                                statusBg = AppColors.statusMaking;
                                statusColor = AppColors.statusMakingText;
                              } else if (order.status == OrderStatus.delivered) {
                                statusBg = AppColors.statusActive;
                                statusColor = AppColors.statusActiveText;
                              } else if (order.status == OrderStatus.cancelled) {
                                statusBg = const Color(0xFFFFEBEE);
                                statusColor = const Color(0xFFC62828);
                              }
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: GestureDetector(
                                  onTap: widget.onOrdersTap,
                                  child: _buildRecentOrderRow(
                                    title: firstTitle,
                                    orderId:
                                        '${order.orderNumber} • ${order.customerName}',
                                    status: order.statusLabel,
                                    statusBg: statusBg,
                                    statusColor: statusColor,
                                  ),
                                ),
                              );
                            }),
                          const SizedBox(height: 16),
                        ],
                      ),
                    );
                  },
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildStatTile({
    required String value,
    required String label,
    required IconData icon,
    VoidCallback? onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.borderLight),
          ),
          child: Column(
            children: [
              Icon(icon, size: 20, color: AppColors.textMuted),
              const SizedBox(height: 6),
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

  Widget _buildRecentOrderRow({
    required String title,
    required String orderId,
    required String status,
    required Color statusBg,
    required Color statusColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.sans(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  orderId,
                  style: AppTypography.sans(
                    fontSize: 11,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: statusBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              status,
              style: AppTypography.sans(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: statusColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
