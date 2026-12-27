import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/app_models.dart';
import '../../models/marketplace_models.dart';
import '../../services/order_service.dart';
import '../../theme/app_theme.dart';
import '../../viewmodels/customer_commerce_viewmodels.dart';
import '../../widgets/crochet_image.dart';

class OrderDetailScreen extends StatefulWidget {
  final OrderItem order;
  final OrderRecord? orderRecord;
  final OrderService? orderService;
  final bool allowCustomerCancel;
  final VoidCallback onBack;
  final VoidCallback? onRateOrder;
  final VoidCallback? onChatWithMaker;

  const OrderDetailScreen({
    super.key,
    required this.order,
    this.orderRecord,
    this.orderService,
    this.allowCustomerCancel = true,
    required this.onBack,
    this.onRateOrder,
    this.onChatWithMaker,
  });

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  late final OrderDetailViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = OrderDetailViewModel(
      initialStatus: widget.orderRecord?.status ?? widget.order.status,
      orderRecord: widget.orderRecord,
      orderService: widget.orderService,
    );
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  String _formatRs(int amount) {
    return 'Rs ${amount.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},')}';
  }

  Future<void> _cancelOrder() async {
    final record = widget.orderRecord;
    if (record == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(
          'Cancel Order',
          style: AppTypography.serif(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
        content: Text(
          'Are you sure you want to cancel order ${record.orderNumber}?',
          style: AppTypography.sans(
            fontSize: 13,
            color: AppColors.textSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Keep Order'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: const Text(
              'Cancel Order',
              style: TextStyle(color: Color(0xFFD32F2F)),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final error = await _viewModel.cancelOrder();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(error ?? 'Order cancelled.'),
        backgroundColor:
            error == null ? AppColors.primary : const Color(0xFFD32F2F),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final record = widget.orderRecord;
    final orderNumber = record?.orderNumber ?? widget.order.orderId;
    final dateText = record?.dateText ?? widget.order.dateText;
    final tracking = record?.trackingNumber.isNotEmpty == true
        ? record!.trackingNumber
        : '';
    final makerName = record?.primaryMaker ?? 'Sage Studio';
    final paymentMethod = record?.paymentMethod ?? 'Cash on Delivery';
    final deliveryFee = record?.deliveryFee ?? 250;
    final subtotal = record?.subtotal ??
        (widget.order.totalAmount - 250).clamp(0, widget.order.totalAmount);
    final total = record?.totalAmount ?? widget.order.totalAmount;
    final addressText = record?.deliveryAddressText.isNotEmpty == true
        ? '${record!.recipientName}\n${record.deliveryAddressText}\nPhone: ${record.customerPhone}'
        : '${widget.order.buyerName}\n${widget.order.city}';

    final lineItems = record?.items ??
        widget.order.itemNames
            .map(
              (title) => OrderLineItem(
                productId: '',
                vendorId: '',
                title: title,
                maker: makerName,
                price: total,
                quantity: 1,
                selectedColor: 'Blush Pink',
                imagePath: widget.order.primaryImage,
              ),
            )
            .toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new,
            size: 18,
            color: AppColors.textPrimary,
          ),
          onPressed: widget.onBack,
        ),
        title: Text(
          'Order Details',
          style: AppTypography.serif(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
        centerTitle: false,
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _viewModel,
          builder: (context, _) {
            final currentStatus = _viewModel.currentStatus;
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top Status Hero Card
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.borderLight),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.03),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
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
                                  orderNumber,
                                  style: AppTypography.sans(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  dateText,
                                  style: AppTypography.sans(
                                    fontSize: 11,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: _getStatusBg(currentStatus),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Text(
                                _statusLabel(currentStatus),
                                style: AppTypography.sans(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: _getStatusTextColor(currentStatus),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        _buildTrackingTimeline(currentStatus, record?.createdAt),
                      ],
                    ),
                  ),
              const SizedBox(height: 20),

              // Courier Dispatch Info
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surfaceWarm,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: const BoxDecoration(
                        color: AppColors.surface,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.local_shipping_outlined,
                        color: AppColors.primary,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            record?.shippingSpeed ?? 'Standard Courier Delivery',
                            style: AppTypography.sans(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            tracking.isEmpty
                                ? 'Tracking number not available yet'
                                : 'Tracking Number: $tracking',
                            style: AppTypography.sans(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (tracking.isNotEmpty) IconButton(
                      icon: const Icon(
                        Icons.copy_outlined,
                        size: 16,
                        color: AppColors.textMuted,
                      ),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: tracking));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Tracking number $tracking copied'),
                            duration: const Duration(seconds: 1),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              Text(
                'Items Ordered',
                style: AppTypography.serif(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Column(
                  children: lineItems.map((line) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8.0),
                      child: Row(
                        children: [
                          CrochetImage(
                            imagePath: line.imagePath,
                            width: 52,
                            height: 52,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  line.title,
                                  style: AppTypography.serif(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                Text(
                                  'By ${line.maker} • ${line.selectedColor}',
                                  style: AppTypography.sans(
                                    fontSize: 11,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Qty: ${line.quantity}',
                                  style: AppTypography.sans(
                                    fontSize: 11,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            _formatRs(line.lineTotal),
                            style: AppTypography.sans(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 20),

              // Maker Info Section
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: const BoxDecoration(
                        color: AppColors.blush,
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          makerName.isNotEmpty ? makerName[0].toUpperCase() : 'S',
                          style: AppTypography.serif(
                            fontSize: 18,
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
                            'Crafted by $makerName',
                            style: AppTypography.sans(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            'Verified Loop & Lace Artisan',
                            style: AppTypography.sans(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (widget.onChatWithMaker != null)
                      OutlinedButton.icon(
                        onPressed: widget.onChatWithMaker,
                        icon: const Icon(Icons.storefront_outlined, size: 14),
                        label: const Text('View Shop'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          minimumSize: Size.zero,
                          side: const BorderSide(color: AppColors.primary),
                          foregroundColor: AppColors.primary,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Shipping & Payment Summary
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Delivery Address',
                      style: AppTypography.sans(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      addressText,
                      style: AppTypography.sans(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        height: 1.4,
                      ),
                    ),
                    if (record?.makerNote.isNotEmpty == true) ...[
                      const SizedBox(height: 10),
                      Text(
                        'Note: ${record!.makerNote}',
                        style: AppTypography.sans(
                          fontSize: 12,
                          color: AppColors.primary,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12.0),
                      child: Divider(height: 1, color: AppColors.borderLight),
                    ),
                    _buildInvoiceRow('Payment method', paymentMethod),
                    const SizedBox(height: 6),
                    _buildInvoiceRow('Subtotal', _formatRs(subtotal)),
                    const SizedBox(height: 6),
                    _buildInvoiceRow('Courier fee', _formatRs(deliveryFee)),
                    if ((record?.discount ?? 0) > 0) ...[
                      const SizedBox(height: 6),
                      _buildInvoiceRow(
                        'Promo Discount',
                        '-${_formatRs(record!.discount)}',
                      ),
                    ],
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8.0),
                      child: Divider(height: 1, color: AppColors.borderLight),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Total',
                          style: AppTypography.sans(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          _formatRs(total),
                          style: AppTypography.sans(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              Row(
                children: [
                  if (widget.allowCustomerCancel &&
                      currentStatus == OrderStatus.pending &&
                      record != null)
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _viewModel.isUpdating ? null : _cancelOrder,
                        icon: const Icon(
                          Icons.cancel_outlined,
                          size: 16,
                          color: Color(0xFFD32F2F),
                        ),
                        label: const Text(
                          'Cancel Order',
                          style: TextStyle(color: Color(0xFFD32F2F)),
                        ),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          side: const BorderSide(color: Color(0xFFEF9A9A)),
                        ),
                      ),
                    )
                  else
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Clipboard.setData(
                            ClipboardData(
                              text:
                                  'Order $orderNumber • $makerName • Total ${_formatRs(total)}',
                            ),
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Order summary copied to clipboard.'),
                              backgroundColor: AppColors.sage,
                            ),
                          );
                        },
                        icon: const Icon(Icons.copy_outlined, size: 16),
                        label: const Text('Copy Summary'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          side: const BorderSide(color: AppColors.border),
                        ),
                      ),
                    ),
                  if (currentStatus == OrderStatus.delivered &&
                      widget.onRateOrder != null) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: widget.onRateOrder,
                        icon: const Icon(Icons.star_outline, size: 16),
                        label: const Text('Rate Order'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 20),
            ],
          ),
        );
          },
        ),
      ),
    );
  }

  Widget _buildTrackingTimeline(OrderStatus status, DateTime? createdAt) {
    if (status == OrderStatus.cancelled) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFFFEBEE),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          'This order was cancelled.',
          textAlign: TextAlign.center,
          style: AppTypography.sans(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: const Color(0xFFC62828),
          ),
        ),
      );
    }

    int currentStep = 1;
    if (status == OrderStatus.making) currentStep = 2;
    if (status == OrderStatus.shipped) currentStep = 3;
    if (status == OrderStatus.delivered) currentStep = 4;

    final steps = [
      {'title': 'Ordered', 'desc': formatMarketplaceDate(createdAt)},
      {'title': 'Making', 'desc': 'By Maker'},
      {'title': 'Shipped', 'desc': 'Courier'},
      {'title': 'Delivered', 'desc': 'Doorstep'},
    ];

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: List.generate(steps.length, (index) {
        final isReached = index + 1 <= currentStep;
        return Column(
          children: [
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: isReached ? AppColors.primary : AppColors.surfaceWarm,
                shape: BoxShape.circle,
                border: Border.all(
                  color: isReached ? AppColors.primary : AppColors.border,
                  width: 1.5,
                ),
              ),
              child: Center(
                child: isReached
                    ? const Icon(Icons.check, size: 14, color: Colors.white)
                    : Text(
                        '${index + 1}',
                        style: AppTypography.sans(
                          fontSize: 11,
                          color: AppColors.textMuted,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              steps[index]['title']!,
              style: AppTypography.sans(
                fontSize: 11,
                fontWeight: isReached ? FontWeight.bold : FontWeight.w500,
                color: isReached ? AppColors.textPrimary : AppColors.textMuted,
              ),
            ),
            Text(
              steps[index]['desc']!,
              style: AppTypography.sans(
                fontSize: 9,
                color: AppColors.textMuted,
              ),
            ),
          ],
        );
      }),
    );
  }

  Widget _buildInvoiceRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: AppTypography.sans(
            fontSize: 12,
            color: AppColors.textSecondary,
          ),
        ),
        Text(
          value,
          style: AppTypography.sans(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }

  String _statusLabel(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return 'Pending';
      case OrderStatus.making:
        return 'Making';
      case OrderStatus.shipped:
        return 'Shipped';
      case OrderStatus.delivered:
        return 'Delivered';
      case OrderStatus.cancelled:
        return 'Cancelled';
    }
  }

  Color _getStatusBg(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return AppColors.statusPending;
      case OrderStatus.making:
        return AppColors.statusMaking;
      case OrderStatus.shipped:
        return AppColors.statusShipped;
      case OrderStatus.delivered:
        return AppColors.statusActive;
      case OrderStatus.cancelled:
        return const Color(0xFFFFEBEE);
    }
  }

  Color _getStatusTextColor(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return AppColors.statusPendingText;
      case OrderStatus.making:
        return AppColors.statusMakingText;
      case OrderStatus.shipped:
        return AppColors.statusShippedText;
      case OrderStatus.delivered:
        return AppColors.statusActiveText;
      case OrderStatus.cancelled:
        return const Color(0xFFC62828);
    }
  }
}
