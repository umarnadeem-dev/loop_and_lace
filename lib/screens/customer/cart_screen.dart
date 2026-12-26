import 'package:flutter/material.dart';

import '../../models/app_models.dart';
import '../../models/marketplace_models.dart';
import '../../services/auth_service.dart';
import '../../services/cart_wishlist_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/crochet_image.dart';

class CartScreen extends StatefulWidget {
  final String? uid;
  final VoidCallback onPlaceOrder;
  final Function(List<CartItem>)? onProceedToCheckout;
  final void Function(List<CartItem> items, String paymentMethod)?
      onProceedToCheckoutWithMethod;
  final VoidCallback onNotificationTap;
  final CartWishlistService? cartWishlistService;

  const CartScreen({
    super.key,
    this.uid,
    required this.onPlaceOrder,
    this.onProceedToCheckout,
    this.onProceedToCheckoutWithMethod,
    required this.onNotificationTap,
    this.cartWishlistService,
  });

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  String _selectedPaymentMethod = 'Cash on Delivery';
  final List<String> _paymentMethods = [
    'Cash on Delivery',
    'JazzCash / EasyPaisa',
    'Credit / Debit Card',
  ];
  final int _deliveryFee = 250;
  late Stream<List<CartEntry>> _cartStream;
  String? _busyCartId;

  CartWishlistService get _service =>
      widget.cartWishlistService ?? CartWishlistService.instance;

  String get _resolvedUid => widget.uid?.trim().isNotEmpty == true
      ? widget.uid!.trim()
      : (AuthService.instance.currentUser?.uid ?? '');

  @override
  void initState() {
    super.initState();
    _cartStream = _service.watchCart(_resolvedUid);
  }

  @override
  void didUpdateWidget(covariant CartScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uid != widget.uid ||
        oldWidget.cartWishlistService != widget.cartWishlistService) {
      _cartStream = _service.watchCart(_resolvedUid);
    }
  }

  Future<void> _changeQuantity(CartEntry entry, int newQty) async {
    setState(() => _busyCartId = entry.id);
    try {
      await _service.updateCartQuantity(
        uid: _resolvedUid,
        cartItemId: entry.id,
        quantity: newQty,
      );
    } on CartWishlistException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: const Color(0xFFD32F2F),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _busyCartId = null);
      }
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
        child: StreamBuilder<List<CartEntry>>(
          stream: _cartStream,
          builder: (context, snapshot) {
            final entries = snapshot.data ?? const <CartEntry>[];
            final subtotal = entries.fold<int>(0, (s, e) => s + e.totalPrice);
            final delivery = entries.isEmpty ? 0 : _deliveryFee;
            final total = subtotal + delivery;
            final totalItems = entries.fold<int>(0, (s, e) => s + e.quantity);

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
                            const SizedBox(width: 12),
                          ],
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '$totalItems ${totalItems == 1 ? 'item' : 'items'}',
                                style: AppTypography.sans(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'My Cart',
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
                  const SizedBox(height: 20),

                  if (snapshot.connectionState == ConnectionState.waiting &&
                      !snapshot.hasData)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 60),
                      child: Center(
                        child: CircularProgressIndicator(
                          color: AppColors.primary,
                        ),
                      ),
                    )
                  else if (snapshot.hasError)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 48),
                      child: Center(
                        child: Text(
                          'Unable to load your shopping cart right now.',
                          style: AppTypography.sans(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    )
                  else if (entries.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 56),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.shopping_bag_outlined,
                            size: 48,
                            color: AppColors.textMuted,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Your cart is empty',
                            style: AppTypography.serif(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Browse handmade pieces or crochet patterns and tap Add to Cart.',
                            textAlign: TextAlign.center,
                            style: AppTypography.sans(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    )
                  else ...[
                    ...entries.map(_buildCartItemCard),
                    const SizedBox(height: 16),

                    // Bill Breakdown
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Subtotal',
                                style: AppTypography.sans(
                                  fontSize: 13,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              Text(
                                _formatRs(subtotal),
                                style: AppTypography.sans(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Delivery',
                                style: AppTypography.sans(
                                  fontSize: 13,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              Text(
                                _formatRs(delivery),
                                style: AppTypography.sans(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 10.0),
                            child: Divider(
                              height: 1,
                              color: AppColors.borderLight,
                            ),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Total',
                                style: AppTypography.sans(
                                  fontSize: 15,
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
                    const SizedBox(height: 20),

                    // Payment Methods
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: _paymentMethods.map((method) {
                          final isSelected = _selectedPaymentMethod == method;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8.0),
                            child: ChoiceChip(
                              label: Text(method),
                              selected: isSelected,
                              onSelected: (selected) {
                                if (selected) {
                                  setState(() {
                                    _selectedPaymentMethod = method;
                                  });
                                }
                              },
                              labelStyle: AppTypography.sans(
                                fontSize: 12,
                                fontWeight: isSelected
                                    ? FontWeight.w600
                                    : FontWeight.w500,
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
                    ),
                    const SizedBox(height: 24),
                  ],

                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: entries.isEmpty
                          ? null
                          : () {
                              final cartItems =
                                  entries.map((e) => e.toCartItem()).toList();
                              if (widget.onProceedToCheckoutWithMethod != null) {
                                widget.onProceedToCheckoutWithMethod!(
                                  cartItems,
                                  _selectedPaymentMethod,
                                );
                              } else if (widget.onProceedToCheckout != null) {
                                widget.onProceedToCheckout!(cartItems);
                              } else {
                                widget.onPlaceOrder();
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: Text(
                        entries.isEmpty
                            ? 'Cart is empty'
                            : 'Proceed to Checkout • ${_formatRs(total)}',
                        style: AppTypography.sans(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildCartItemCard(CartEntry entry) {
    final isBusy = _busyCartId == entry.id;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Row(
        children: [
          CrochetImage(
            imagePath: entry.imagePath,
            width: 65,
            height: 65,
            borderRadius: BorderRadius.circular(12),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.title,
                  style: AppTypography.serif(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  '${entry.maker} • ${entry.selectedColor}',
                  style: AppTypography.sans(
                    fontSize: 11,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  entry.price == 0 ? 'Free' : _formatRs(entry.price),
                  style: AppTypography.sans(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
          Row(
            children: [
              GestureDetector(
                onTap: isBusy
                    ? null
                    : () => _changeQuantity(entry, entry.quantity - 1),
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceWarm,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Center(
                    child: Icon(
                      entry.quantity > 1 ? Icons.remove : Icons.delete_outline,
                      size: 14,
                      color: entry.quantity > 1
                          ? AppColors.textPrimary
                          : Colors.red,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(
                  '${entry.quantity}',
                  style: AppTypography.sans(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              GestureDetector(
                onTap: isBusy
                    ? null
                    : () => _changeQuantity(entry, entry.quantity + 1),
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: const BoxDecoration(
                    color: AppColors.primary,
                    shape: BoxShape.circle,
                  ),
                  child: const Center(
                    child: Icon(Icons.add, size: 14, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
