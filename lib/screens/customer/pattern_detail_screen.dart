import 'package:flutter/material.dart';

import '../../models/app_models.dart';
import '../../services/auth_service.dart';
import '../../services/cart_wishlist_service.dart';
import '../../services/catalog_service.dart';
import '../../services/engagement_service.dart';
import '../../theme/app_theme.dart';
import '../../viewmodels/customer_catalog_viewmodels.dart';
import '../../widgets/crochet_image.dart';

class PatternDetailScreen extends StatefulWidget {
  final String? uid;
  final ProductItem? product;
  final int initialStep;
  final VoidCallback onBack;
  final VoidCallback? onAddToCart;
  final Function(String makerName)? onMakerTap;
  final CatalogService? catalogService;
  final CartWishlistService? cartWishlistService;
  final EngagementService? engagementService;

  const PatternDetailScreen({
    super.key,
    this.uid,
    this.product,
    this.initialStep = 1,
    required this.onBack,
    this.onAddToCart,
    this.onMakerTap,
    this.catalogService,
    this.cartWishlistService,
    this.engagementService,
  });

  @override
  State<PatternDetailScreen> createState() => _PatternDetailScreenState();
}

class _PatternDetailScreenState extends State<PatternDetailScreen> {
  late final PatternDetailViewModel _viewModel;
  int _selectedImage = 0;

  final List<Color> _swatchColors = [
    const Color(0xFFD4798D), // Blush Pink
    const Color(0xFF6B8F77), // Sage Green
    const Color(0xFFF3E9D2), // Cream
    const Color(0xFFDCA852), // Mustard
  ];

  String get _resolvedUid => widget.uid?.trim().isNotEmpty == true
      ? widget.uid!.trim()
      : (AuthService.instance.currentUser?.uid ?? '');

  ProductItem get _resolvedProduct =>
      widget.product ??
      ProductItem(
        id: 'prod_1',
        title: 'Crochet Creation',
        maker: 'Loop & Lace Studio',
        price: 0,
        rating: 5.0,
        reviewsCount: 0,
        imagePath: 'assets/images/products/berry_bunny.jpg',
        category: 'Amigurumi',
      );

  @override
  void initState() {
    super.initState();
    _viewModel = PatternDetailViewModel(
      uid: _resolvedUid,
      product: _resolvedProduct,
      initialStep: widget.initialStep,
      catalogService: widget.catalogService,
      cartWishlistService: widget.cartWishlistService,
      engagementService: widget.engagementService,
    );
  }

  @override
  void didUpdateWidget(covariant PatternDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _viewModel.updateScope(
      uid: _resolvedUid,
      product: _resolvedProduct,
    );
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _handleAddToCart() async {
    final error = await _viewModel.addToCart();
    if (!mounted) return;
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error),
          backgroundColor: const Color(0xFFD32F2F),
        ),
      );
      return;
    }
    widget.onAddToCart?.call();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _viewModel,
          builder: (context, _) {
            final product = _viewModel.product;
            final images = _viewModel.images;
            final imageIndex = _selectedImage.clamp(0, images.length - 1);
            final isFav = _viewModel.isFavorite;
            final steps = _viewModel.steps;
            final reviews = _viewModel.reviews;
            return SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Image with back button overlay
                  Stack(
                    children: [
                      Container(
                        width: double.infinity,
                        height: 250,
                        margin: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.08),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: CrochetImage(
                          imagePath: images[imageIndex],
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),
                      Positioned(
                        top: 20,
                        left: 28,
                        child: GestureDetector(
                          onTap: widget.onBack,
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.9),
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.1),
                                  blurRadius: 4,
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.arrow_back_ios_new,
                              size: 16,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 20,
                        right: 28,
                        child: GestureDetector(
                          onTap: () async {
                            try {
                              final added = await _viewModel.toggleFavorite();
                              if (added == null || !context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    added
                                        ? '${product.title} saved to wishlist'
                                        : '${product.title} removed from wishlist',
                                  ),
                                  duration: const Duration(seconds: 1),
                                  backgroundColor: AppColors.primary,
                                ),
                              );
                            } catch (_) {}
                          },
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.9),
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.1),
                                  blurRadius: 4,
                                ),
                              ],
                            ),
                            child: Icon(
                              isFav ? Icons.favorite : Icons.favorite_border,
                              size: 18,
                              color: isFav
                                  ? AppColors.primary
                                  : AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
              if (images.length > 1)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                  child: Wrap(
                    spacing: 8,
                    children: [
                      for (var i = 0; i < images.length; i++)
                        GestureDetector(
                          onTap: () => setState(() => _selectedImage = i),
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                width: 2,
                                color: i == imageIndex
                                    ? AppColors.primary
                                    : Colors.transparent,
                              ),
                            ),
                            child: CrochetImage(
                              imagePath: images[i],
                              width: 52,
                              height: 52,
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 12),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title and Price
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              product.title,
                              style: AppTypography.serif(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                GestureDetector(
                                  onTap: widget.onMakerTap != null
                                      ? () => widget.onMakerTap!(product.maker)
                                      : null,
                                  child: Text(
                                    'by ${product.maker} ',
                                    style: AppTypography.sans(
                                      fontSize: 12,
                                      color: widget.onMakerTap != null ? AppColors.primary : AppColors.textSecondary,
                                      fontWeight: widget.onMakerTap != null ? FontWeight.bold : FontWeight.normal,
                                    ),
                                  ),
                                ),
                                const Icon(Icons.star, size: 12, color: Color(0xFFECA332)),
                                Text(
                                  ' ${product.ratingText} (${product.reviewsCount})',
                                  style: AppTypography.sans(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        )),
                        const SizedBox(width: 12),
                        Text(
                          product.price == 0 ? 'Free' : 'Rs ${product.price.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]},')}',
                          style: AppTypography.serif(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Specs chips: Hook, Yarn, Level
                    Row(
                      children: [
                        _buildSpecChip('Hook', product.hookSize),
                        const SizedBox(width: 8),
                        _buildSpecChip('Yarn', product.yarnType),
                        const SizedBox(width: 8),
                        _buildSpecChip('Level', product.difficulty),
                      ],
                    ),
                    const SizedBox(height: 16),

                    if (_viewModel.description.isNotEmpty) ...[
                      Text(
                        'About this ${product.isPattern ? 'pattern' : 'piece'}',
                        style: AppTypography.serif(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _viewModel.description,
                        style: AppTypography.sans(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (!product.isPattern &&
                        _viewModel.makingTime.isNotEmpty) ...[
                      Text(
                        'Making time: ${_viewModel.makingTime}',
                        style: AppTypography.sans(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // Custom color swatches
                    Text(
                      'Custom color',
                      style: AppTypography.sans(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: List.generate(_swatchColors.length, (index) {
                        final isSelected =
                            _viewModel.selectedColorIndex == index;
                        return GestureDetector(
                          onTap: () => _viewModel.selectColor(index),
                          child: Container(
                            margin: const EdgeInsets.only(right: 12),
                            padding: const EdgeInsets.all(2.5),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: isSelected ? AppColors.primary : Colors.transparent,
                                width: 2,
                              ),
                            ),
                            child: Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: _swatchColors[index],
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.black.withValues(alpha: 0.1),
                                  width: 0.5,
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 20),

                    // Pattern tracker (dynamic from Firestore `products/{id}/steps`)
                    if (steps.isEmpty && !product.isPattern)
                      const SizedBox.shrink()
                    else if (steps.isEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.borderLight),
                        ),
                        child: Text(
                          'No step-by-step pattern instructions have been added for this listing yet.',
                          style: AppTypography.sans(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      )
                    else
                      Builder(
                        builder: (context) {
                          final totalSteps = steps.length;
                          final clampedStep =
                              _viewModel.currentStep.clamp(1, totalSteps);
                          final stepData = steps[clampedStep - 1];
                          final progressFraction = clampedStep / totalSteps;
                          final progressPercent =
                              (progressFraction * 100).round();

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Pattern step $clampedStep/$totalSteps',
                                    style: AppTypography.sans(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                  Text(
                                    '$progressPercent%',
                                    style: AppTypography.sans(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: progressFraction,
                                  backgroundColor: AppColors.borderLight,
                                  valueColor:
                                      const AlwaysStoppedAnimation<Color>(
                                    AppColors.primary,
                                  ),
                                  minHeight: 6,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: AppColors.surface,
                                  borderRadius: BorderRadius.circular(16),
                                  border:
                                      Border.all(color: AppColors.borderLight),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      stepData.instruction,
                                      style: AppTypography.sans(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    if (stepData.craftingTip.isNotEmpty) ...[
                                      const SizedBox(height: 6),
                                      Text(
                                        stepData.craftingTip,
                                        style: AppTypography.sans(
                                          fontSize: 12,
                                          color: AppColors.textSecondary,
                                          fontStyle: FontStyle.italic,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                              Row(
                                children: [
                                  Expanded(
                                    child: SizedBox(
                                      height: 44,
                                      child: OutlinedButton(
                                        onPressed: clampedStep > 1
                                            ? () => _viewModel.updateStep(
                                                  clampedStep - 1,
                                                  totalSteps,
                                                )
                                            : null,
                                        style: OutlinedButton.styleFrom(
                                          padding: EdgeInsets.zero,
                                        ),
                                        child: const Text('Back'),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: SizedBox(
                                      height: 44,
                                      child: ElevatedButton(
                                        onPressed: clampedStep < totalSteps
                                            ? () => _viewModel.updateStep(
                                                  clampedStep + 1,
                                                  totalSteps,
                                                )
                                            : null,
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppColors.sage,
                                          padding: EdgeInsets.zero,
                                        ),
                                        child: Text(
                                          clampedStep == totalSteps
                                              ? 'Completed!'
                                              : 'Next step',
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          );
                        },
                      ),
                    if (widget.onAddToCart != null) ...[
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton.icon(
                          onPressed: _viewModel.isAddingToCart
                              ? null
                              : _handleAddToCart,
                          icon: _viewModel.isAddingToCart
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(
                                  Icons.shopping_bag_outlined,
                                  size: 18,
                                ),
                          label: Text(
                            'Add to Cart • ${product.price == 0 ? 'Free' : 'Rs ${product.price.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]},')}'}',
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    if (reviews.isNotEmpty)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Customer Reviews (${reviews.length})',
                            style: AppTypography.serif(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ...reviews.take(3).map(
                                (rev) => Container(
                                  width: double.infinity,
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: AppColors.surface,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: AppColors.borderLight,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            rev.userName,
                                            style: AppTypography.sans(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                          Text(
                                            '${rev.rating.toStringAsFixed(1)} ★',
                                            style: AppTypography.sans(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              color: const Color(0xFFE6A122),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        rev.comment,
                                        style: AppTypography.sans(
                                          fontSize: 12,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                        ],
                      ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ],
          ),
        );
          },
        ),
      ),
    );
  }

  Widget _buildSpecChip(String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
        decoration: BoxDecoration(
          color: AppColors.surfaceWarm,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.borderLight),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: AppTypography.sans(
                fontSize: 10,
                color: AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.sans(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
