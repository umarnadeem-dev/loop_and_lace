import 'package:flutter/material.dart';

import '../../models/app_models.dart';
import '../../models/marketplace_models.dart';
import '../../services/auth_service.dart';
import '../../services/order_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/crochet_image.dart';

class OrdersTrackingScreen extends StatefulWidget {
  final String? uid;
  final VoidCallback onBack;
  final Function(OrderItem)? onOrderTap;
  final void Function(OrderRecord)? onOrderRecordTap;
  final Function(OrderItem)? onRateOrder;
  final void Function(OrderRecord)? onRateOrderRecord;
  final VoidCallback? onCustomRequestsTap;
  final OrderService? orderService;

  const OrdersTrackingScreen({
    super.key,
    this.uid,
    required this.onBack,
    this.onOrderTap,
    this.onOrderRecordTap,
    this.onRateOrder,
    this.onRateOrderRecord,
    this.onCustomRequestsTap,
    this.orderService,
  });

  @override
  State<OrdersTrackingScreen> createState() => _OrdersTrackingScreenState();
}

class _OrdersTrackingScreenState extends State<OrdersTrackingScreen> {
  String _selectedTab = 'Active';
  final List<String> _tabs = ['Active', 'Delivered', 'Cancelled'];
  late Stream<List<OrderRecord>> _ordersStream;

  OrderService get _service => widget.orderService ?? OrderService.instance;
  String get _resolvedUid => widget.uid?.trim().isNotEmpty == true
      ? widget.uid!.trim()
      : (AuthService.instance.currentUser?.uid ?? '');

  @override
  void initState() {
    super.initState();
    _ordersStream = _service.watchCustomerOrders(_resolvedUid);
  }

  @override
  void didUpdateWidget(covariant OrdersTrackingScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uid != widget.uid ||
        oldWidget.orderService != widget.orderService) {
      _ordersStream = _service.watchCustomerOrders(_resolvedUid);
    }
  }

  String _formatRs(int amount) {
    return 'Rs ${amount.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},')}';
  }

  void _openOrder(OrderRecord record) {
    if (widget.onOrderRecordTap != null) {
      widget.onOrderRecordTap!(record);
    } else if (widget.onOrderTap != null) {
      widget.onOrderTap!(record.toOrderItem());
    }
  }

  void _rateOrder(OrderRecord record) {
    if (widget.onRateOrderRecord != null) {
      widget.onRateOrderRecord!(record);
    } else if (widget.onRateOrder != null) {
      widget.onRateOrder!(record.toOrderItem());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: StreamBuilder<List<OrderRecord>>(
          stream: _ordersStream,
          builder: (context, snapshot) {
            final allOrders = snapshot.data ?? const <OrderRecord>[];
            final activeOrders = allOrders
                .where(
                  (o) =>
                      o.status == OrderStatus.pending ||
                      o.status == OrderStatus.making ||
                      o.status == OrderStatus.shipped,
                )
                .toList();
            final deliveredOrders = allOrders
                .where((o) => o.status == OrderStatus.delivered)
                .toList();
            final cancelledOrders = allOrders
                .where((o) => o.status == OrderStatus.cancelled)
                .toList();

            List<OrderRecord> currentList = activeOrders;
            if (_selectedTab == 'Delivered') currentList = deliveredOrders;
            if (_selectedTab == 'Cancelled') currentList = cancelledOrders;

            return SingleChildScrollView(
              padding:
                  const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          IconButton(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            icon: const Icon(Icons.arrow_back_ios_new, size: 18),
                            onPressed: widget.onBack,
                          ),
                          const SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'My orders',
                                style: AppTypography.serif(
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              Text(
                                'Track your handmade goods',
                                style: AppTypography.sans(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      if (widget.onCustomRequestsTap != null)
                        InkWell(
                          onTap: widget.onCustomRequestsTap,
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.blush,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color:
                                    AppColors.primaryLight.withValues(alpha: 0.3),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.auto_awesome,
                                  size: 14,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Custom Quotes',
                                  style: AppTypography.sans(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  Row(
                    children: _tabs.map((tab) {
                      final isSelected = _selectedTab == tab;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8.0),
                        child: ChoiceChip(
                          label: Text(tab),
                          selected: isSelected,
                          onSelected: (selected) {
                            if (selected) {
                              setState(() {
                                _selectedTab = tab;
                              });
                            }
                          },
                          labelStyle: AppTypography.sans(
                            fontSize: 12,
                            fontWeight:
                                isSelected ? FontWeight.w600 : FontWeight.w500,
                            color: isSelected
                                ? Colors.white
                                : AppColors.textPrimary,
                          ),
                          backgroundColor: AppColors.surface,
                          selectedColor: AppColors.primary,
                          showCheckmark: false,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(
                              color: isSelected
                                  ? AppColors.primary
                                  : AppColors.border,
                            ),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),

                  if (snapshot.connectionState == ConnectionState.waiting &&
                      !snapshot.hasData)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 48),
                      child: Center(
                        child: CircularProgressIndicator(
                          color: AppColors.primary,
                        ),
                      ),
                    )
                  else if (snapshot.hasError)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 40),
                      child: Center(
                        child: Text(
                          'Unable to load your orders right now.',
                          style: AppTypography.sans(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    )
                  else ...[
                    if (_selectedTab == 'Active' && activeOrders.isNotEmpty) ...[
                      _buildActiveHeroCard(activeOrders.first),
                      const SizedBox(height: 16),
                    ],
                    if (currentList.isEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 40),
                        child: Center(
                          child: Column(
                            children: [
                              const Icon(
                                Icons.inbox_outlined,
                                size: 40,
                                color: AppColors.textMuted,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'No ${_selectedTab.toLowerCase()} orders',
                                style: AppTypography.sans(
                                  fontSize: 13,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      ...currentList.map((order) {
                        final firstItem = order.items.isNotEmpty
                            ? order.items.first.title
                            : 'Handmade Order';
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12.0),
                          child: GestureDetector(
                            onTap: () => _openOrder(order),
                            child: _buildPastOrderCard(
                              imagePath: order.primaryImage,
                              title: firstItem,
                              subtitle:
                                  '${order.orderNumber} • ${order.primaryMaker}',
                              statusText: order.statusLabel,
                              statusBg: order.status == OrderStatus.delivered
                                  ? AppColors.statusActive
                                  : (order.status == OrderStatus.shipped
                                      ? AppColors.statusShipped
                                      : order.status == OrderStatus.cancelled
                                          ? const Color(0xFFFFEBEE)
                                          : AppColors.statusPending),
                              statusTextColor: order.status ==
                                      OrderStatus.delivered
                                  ? AppColors.statusActiveText
                                  : (order.status == OrderStatus.shipped
                                      ? AppColors.statusShippedText
                                      : order.status == OrderStatus.cancelled
                                          ? const Color(0xFFC62828)
                                          : AppColors.statusPendingText),
                              actionWidget: order.status == OrderStatus.delivered
                                  ? OutlinedButton(
                                      onPressed: () => _rateOrder(order),
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 4,
                                        ),
                                        minimumSize: Size.zero,
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                        side: const BorderSide(
                                          color: AppColors.border,
                                        ),
                                      ),
                                      child: Text(
                                        'Rate order',
                                        style: AppTypography.sans(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                    )
                                  : null,
                            ),
                          ),
                        );
                      }),
                  ],
                  const SizedBox(height: 16),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildActiveHeroCard(OrderRecord order) {
    return GestureDetector(
      onTap: () => _openOrder(order),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.borderLight),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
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
                      'Order ${order.orderNumber}',
                      style: AppTypography.sans(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      order.dateText,
                      style: AppTypography.sans(
                        fontSize: 11,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.statusPending,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    order.statusLabel,
                    style: AppTypography.sans(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppColors.statusPendingText,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            _buildStepperTracker(order.status),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: order.items.take(3).map((item) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: CrochetImage(
                        imagePath: item.imagePath,
                        width: 36,
                        height: 36,
                        borderRadius: BorderRadius.circular(8),
                      ),
                    );
                  }).toList(),
                ),
                Row(
                  children: [
                    Text(
                      _formatRs(order.totalAmount),
                      style: AppTypography.sans(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(
                      Icons.chevron_right,
                      size: 18,
                      color: AppColors.textMuted,
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepperTracker(OrderStatus status) {
    final steps = ['Confirmed', 'Making', 'Shipped', 'Delivered'];
    int activeIndex = 0;
    if (status == OrderStatus.making) activeIndex = 1;
    if (status == OrderStatus.shipped) activeIndex = 2;
    if (status == OrderStatus.delivered) activeIndex = 3;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: List.generate(steps.length, (index) {
        final isCompleted = index < activeIndex;
        final isCurrent = index == activeIndex;

        return Column(
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: isCompleted
                    ? AppColors.sage
                    : isCurrent
                        ? AppColors.primary
                        : AppColors.border,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: isCompleted
                    ? const Icon(Icons.check, size: 12, color: Colors.white)
                    : isCurrent
                        ? Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                            ),
                          )
                        : null,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              steps[index],
              style: AppTypography.sans(
                fontSize: 10,
                fontWeight: isCurrent ? FontWeight.bold : FontWeight.w500,
                color: isCurrent
                    ? AppColors.textPrimary
                    : isCompleted
                        ? AppColors.sage
                        : AppColors.textMuted,
              ),
            ),
          ],
        );
      }),
    );
  }

  Widget _buildPastOrderCard({
    required String imagePath,
    required String title,
    required String subtitle,
    required String statusText,
    required Color statusBg,
    required Color statusTextColor,
    Widget? actionWidget,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Row(
        children: [
          CrochetImage(
            imagePath: imagePath,
            width: 48,
            height: 48,
            borderRadius: BorderRadius.circular(10),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.sans(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  subtitle,
                  style: AppTypography.sans(
                    fontSize: 11,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  statusText,
                  style: AppTypography.sans(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: statusTextColor,
                  ),
                ),
              ),
              if (actionWidget != null) ...[
                const SizedBox(height: 6),
                actionWidget,
              ],
            ],
          ),
        ],
      ),
    );
  }
}
