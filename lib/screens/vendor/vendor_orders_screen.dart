import 'package:flutter/material.dart';

import '../../models/app_models.dart';
import '../../models/marketplace_models.dart';
import '../../services/auth_service.dart';
import '../../services/order_service.dart';
import '../../theme/app_theme.dart';

class VendorOrdersScreen extends StatefulWidget {
  final String? vendorId;
  final String studioName;
  final VoidCallback onNotificationTap;
  final Function(OrderItem)? onOrderTap;
  final void Function(OrderRecord)? onOrderRecordTap;
  final OrderService? orderService;

  const VendorOrdersScreen({
    super.key,
    this.vendorId,
    this.studioName = 'Sage Studio',
    required this.onNotificationTap,
    this.onOrderTap,
    this.onOrderRecordTap,
    this.orderService,
  });

  @override
  State<VendorOrdersScreen> createState() => _VendorOrdersScreenState();
}

class _VendorOrdersScreenState extends State<VendorOrdersScreen> {
  late Stream<List<OrderRecord>> _ordersStream;
  bool _isUpdating = false;

  OrderService get _service => widget.orderService ?? OrderService.instance;
  String get _resolvedVendorId => widget.vendorId?.trim().isNotEmpty == true
      ? widget.vendorId!.trim()
      : (AuthService.instance.currentUser?.uid ?? '');

  @override
  void initState() {
    super.initState();
    _ordersStream = _service.watchVendorOrders(
      _resolvedVendorId,
      studioName: widget.studioName,
    );
  }

  @override
  void didUpdateWidget(covariant VendorOrdersScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.vendorId != widget.vendorId ||
        oldWidget.studioName != widget.studioName ||
        oldWidget.orderService != widget.orderService) {
      _ordersStream = _service.watchVendorOrders(
        _resolvedVendorId,
        studioName: widget.studioName,
      );
    }
  }

  Future<void> _updateStatus(OrderRecord order, OrderStatus status) async {
    setState(() => _isUpdating = true);
    try {
      await _service.updateOrderStatus(order: order, newStatus: status);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Order ${order.orderNumber} updated to ${status.name}.',
          ),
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

  void _openOrder(OrderRecord order) {
    if (widget.onOrderRecordTap != null) {
      widget.onOrderRecordTap!(order);
    } else if (widget.onOrderTap != null) {
      widget.onOrderTap!(order.toOrderItem());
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
            final orders = snapshot.data ?? const <OrderRecord>[];
            final pendingCount =
                orders.where((o) => o.status == OrderStatus.pending).length;
            final makingCount =
                orders.where((o) => o.status == OrderStatus.making).length;
            final shippedCount = orders
                .where(
                  (o) =>
                      o.status == OrderStatus.shipped ||
                      o.status == OrderStatus.delivered,
                )
                .length;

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
                          if (Navigator.canPop(context)) ...[
                            IconButton(
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              icon:
                                  const Icon(Icons.arrow_back_ios_new, size: 18),
                              onPressed: () => Navigator.pop(context),
                            ),
                            const SizedBox(width: 10),
                          ],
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
                                'Orders',
                                style: AppTypography.serif(
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ],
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
                            border: Border.all(color: AppColors.borderLight),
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
                  Row(
                    children: [
                      _buildSummaryTile(
                        '$pendingCount',
                        'Pending',
                        AppColors.statusPending,
                        AppColors.statusPendingText,
                      ),
                      const SizedBox(width: 10),
                      _buildSummaryTile(
                        '$makingCount',
                        'Making',
                        AppColors.statusMaking,
                        AppColors.statusMakingText,
                      ),
                      const SizedBox(width: 10),
                      _buildSummaryTile(
                        '$shippedCount',
                        'Shipped',
                        AppColors.statusShipped,
                        AppColors.statusShippedText,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (_isUpdating) ...[
                    const LinearProgressIndicator(
                      color: AppColors.primary,
                      backgroundColor: AppColors.blush,
                    ),
                    const SizedBox(height: 10),
                  ],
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
                          'Unable to load orders right now.',
                          style: AppTypography.sans(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    )
                  else if (orders.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 48),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.receipt_long_outlined,
                            size: 44,
                            color: AppColors.textMuted,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'No orders yet',
                            style: AppTypography.serif(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Customer orders for your handmade items will appear here.',
                            textAlign: TextAlign.center,
                            style: AppTypography.sans(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ...orders.map((order) {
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

                      List<Widget> actions = [];
                      if (order.status == OrderStatus.pending) {
                        actions = [
                          OutlinedButton(
                            onPressed: _isUpdating
                                ? null
                                : () =>
                                    _updateStatus(order, OrderStatus.cancelled),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              minimumSize: Size.zero,
                              side: const BorderSide(color: AppColors.border),
                            ),
                            child: Text(
                              'Decline',
                              style: AppTypography.sans(fontSize: 12),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            onPressed: _isUpdating
                                ? null
                                : () =>
                                    _updateStatus(order, OrderStatus.making),
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              minimumSize: Size.zero,
                            ),
                            child: Text(
                              'Accept',
                              style: AppTypography.sans(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ];
                      } else if (order.status == OrderStatus.making) {
                        actions = [
                          ElevatedButton(
                            onPressed: _isUpdating
                                ? null
                                : () =>
                                    _updateStatus(order, OrderStatus.shipped),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.sage,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              minimumSize: Size.zero,
                            ),
                            child: Text(
                              'Mark as shipped',
                              style: AppTypography.sans(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ];
                      } else if (order.status == OrderStatus.shipped) {
                        actions = [
                          OutlinedButton(
                            onPressed: () => _openOrder(order),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              minimumSize: Size.zero,
                              side: const BorderSide(color: AppColors.border),
                            ),
                            child: Text(
                              'View',
                              style: AppTypography.sans(fontSize: 12),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            onPressed: _isUpdating
                                ? null
                                : () =>
                                    _updateStatus(order, OrderStatus.delivered),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.sage,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              minimumSize: Size.zero,
                            ),
                            child: Text(
                              'Delivered',
                              style: AppTypography.sans(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ];
                      } else {
                        actions = [
                          OutlinedButton(
                            onPressed: () => _openOrder(order),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 8,
                              ),
                              minimumSize: Size.zero,
                              side: const BorderSide(color: AppColors.border),
                            ),
                            child: Text(
                              'View',
                              style: AppTypography.sans(fontSize: 12),
                            ),
                          ),
                        ];
                      }

                      final firstItem = order.items.isNotEmpty
                          ? order.items.first.title
                          : 'Crochet Order';
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12.0),
                        child: GestureDetector(
                          onTap: () => _openOrder(order),
                          child: _buildOrderCard(
                            itemTitle: firstItem,
                            details:
                                '${order.orderNumber} • ${order.recipientName}, ${order.city}',
                            price: order.totalAmount,
                            status: order.statusLabel,
                            statusBg: statusBg,
                            statusColor: statusColor,
                            actions: actions,
                          ),
                        ),
                      );
                    }),
                  const SizedBox(height: 16),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildSummaryTile(
    String count,
    String label,
    Color bg,
    Color textColor,
  ) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.borderLight),
        ),
        child: Column(
          children: [
            Text(
              count,
              style: AppTypography.sans(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: AppTypography.sans(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOrderCard({
    required String itemTitle,
    required String details,
    required int price,
    required String status,
    required Color statusBg,
    required Color statusColor,
    required List<Widget> actions,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  itemTitle,
                  style: AppTypography.sans(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  status,
                  style: AppTypography.sans(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            details,
            style: AppTypography.sans(
              fontSize: 11,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Rs ${price.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]},')}',
                style: AppTypography.sans(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
              ),
              Row(children: actions),
            ],
          ),
        ],
      ),
    );
  }
}
