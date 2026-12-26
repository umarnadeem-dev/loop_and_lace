import 'package:flutter/material.dart';

import '../../models/marketplace_models.dart';
import '../../theme/app_theme.dart';

class OrderConfirmationScreen extends StatelessWidget {
  final VoidCallback onTrackOrder;
  final VoidCallback onContinueShopping;
  final OrderRecord? order;

  const OrderConfirmationScreen({
    super.key,
    required this.onTrackOrder,
    required this.onContinueShopping,
    this.order,
  });

  String _formatRs(int amount) {
    return 'Rs ${amount.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},')}';
  }

  @override
  Widget build(BuildContext context) {
    final customerFirst = (order?.customerName.trim().isNotEmpty ?? false)
        ? order!.customerName.trim().split(RegExp(r'\s+')).first
        : 'Crafter';
    final orderNum = order?.orderNumber ?? '#LNL-NEW';
    final itemCount = order?.totalItemCount ?? 1;
    final payment = order?.paymentMethod ?? 'Cash on Delivery';
    final delivery = order?.shippingSpeed.contains('Express') == true
        ? '1-2 business days'
        : '3-5 business days';
    final totalText = _formatRs(order?.totalAmount ?? 0);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spacer(),
              Container(
                width: 72,
                height: 72,
                decoration: const BoxDecoration(
                  color: AppColors.sage,
                  shape: BoxShape.circle,
                ),
                child: const Center(
                  child: Icon(
                    Icons.check,
                    color: Colors.white,
                    size: 38,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Order placed!',
                style: AppTypography.serif(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: Text(
                  'Thank you, $customerFirst. Your order $orderNum is confirmed and sent to the makers.',
                  textAlign: TextAlign.center,
                  style: AppTypography.sans(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
                ),
              ),
              const SizedBox(height: 28),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.borderLight),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    _buildSummaryRow('Items', '$itemCount'),
                    const SizedBox(height: 12),
                    _buildSummaryRow('Payment', payment),
                    const SizedBox(height: 12),
                    _buildSummaryRow('Delivery', delivery),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12.0),
                      child: Divider(height: 1, color: AppColors.borderLight),
                    ),
                    _buildSummaryRow('Total', totalText, isBold: true),
                  ],
                ),
              ),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: onTrackOrder,
                  child: const Text('Track order'),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: OutlinedButton(
                  onPressed: onContinueShopping,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: AppColors.surface,
                    side: BorderSide.none,
                  ),
                  child: Text(
                    'Continue shopping',
                    style: AppTypography.sans(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value, {bool isBold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: AppTypography.sans(
            fontSize: 13,
            color: isBold ? AppColors.textPrimary : AppColors.textSecondary,
            fontWeight: isBold ? FontWeight.bold : FontWeight.w500,
          ),
        ),
        Text(
          value,
          style: AppTypography.sans(
            fontSize: isBold ? 15 : 13,
            fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
            color: isBold ? AppColors.primary : AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}
