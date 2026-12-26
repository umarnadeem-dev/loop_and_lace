import 'package:flutter/material.dart';

import '../../models/app_models.dart';
import '../../models/catalog_models.dart';
import '../../models/marketplace_models.dart';
import '../../services/auth_service.dart';
import '../../services/cart_wishlist_service.dart';
import '../../services/catalog_service.dart';
import '../../services/engagement_service.dart';
import '../../theme/app_theme.dart';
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
  late int _currentStep;
  int _selectedColorIndex = 0;
  bool _isAddingToCart = false;
  late Stream<List<PatternStepModel>> _stepsStream;
  late Stream<Set<String>> _favoriteIdsStream;
  late Stream<List<ProductReview>> _reviewsStream;

  final List<Color> _swatchColors = [
    const Color(0xFFD4798D), // Blush Pink
    const Color(0xFF6B8F77), // Sage Green
    const Color(0xFFF3E9D2), // Cream
    const Color(0xFFDCA852), // Mustard
  ];

  static const List<String> _swatchNames = [
    'Blush Pink',
    'Sage Green',
    'Cream',
    'Mustard',
  ];

  CatalogService get _catalogService =>
      widget.catalogService ?? CatalogService.instance;
  CartWishlistService get _cartWishlistService =>
      widget.cartWishlistService ?? CartWishlistService.instance;
  EngagementService get _engagementService =>
      widget.engagementService ?? EngagementService.instance;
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
    _currentStep = widget.initialStep < 1 ? 1 : widget.initialStep;
    _stepsStream = _catalogService.watchPatternSteps(_resolvedProduct.id);
    _favoriteIdsStream = _cartWishlistService.watchFavoriteIds(_resolvedUid);
    _reviewsStream =
        _engagementService.watchReviews(productId: _resolvedProduct.id);
    _loadSavedProgress();
  }

  Future<void> _loadSavedProgress() async {
    if (_resolvedUid.isEmpty || !_cartWishlistService.isAvailable) return;
    final saved = await _cartWishlistService.getPatternProgress(
      uid: _resolvedUid,
      productId: _resolvedProduct.id,
    );
    if (saved != null && saved > 0 && mounted && widget.initialStep == 1) {
      setState(() => _currentStep = saved);
    }
  }

  Future<void> _updateStep(int nextStep, int totalSteps) async {
    setState(() => _currentStep = nextStep);
    await _cartWishlistService.savePatternProgress(
      uid: _resolvedUid,
      productId: _resolvedProduct.id,
      currentStep: nextStep,
      totalSteps: totalSteps,
    );
  }

  Future<void> _handleAddToCart(ProductItem product) async {
    if (_resolvedUid.isNotEmpty && _cartWishlistService.isAvailable) {
      setState(() => _isAddingToCart = true);
      try {
        await _cartWishlistService.addToCart(
          uid: _resolvedUid,
          product: product,
          selectedColor: _swatchNames[_selectedColorIndex],
        );
      } on CartWishlistException catch (e) {
        if (!mounted) return;
        setState(() => _isAddingToCart = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.message),
            backgroundColor: const Color(0xFFD32F2F),
          ),
        );
        return;
      }
      if (!mounted) return;
      setState(() => _isAddingToCart = false);
    }
    widget.onAddToCart?.call();
  }

  @override
  void didUpdateWidget(covariant PatternDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.product?.id != widget.product?.id ||
        oldWidget.catalogService != widget.catalogService) {
      _stepsStream = _catalogService.watchPatternSteps(_resolvedProduct.id);
      _reviewsStream =
          _engagementService.watchReviews(productId: _resolvedProduct.id);
    }
    if (oldWidget.uid != widget.uid ||
        oldWidget.cartWishlistService != widget.cartWishlistService) {
      _favoriteIdsStream = _cartWishlistService.watchFavoriteIds(_resolvedUid);
    }
  }

  @override
  Widget build(BuildContext context) {
    final product = _resolvedProduct;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Image with back button overlay
              Stack(
                children: [
                  Container(
                    width: double.infinity,
                    height: 250,
                    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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
                      imagePath: product.imagePath,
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
                    child: StreamBuilder<Set<String>>(
                      stream: _favoriteIdsStream,
                      builder: (context, favSnap) {
                        final isFav =
                            favSnap.data?.contains(product.id) ?? product.isFavorite;
                        return GestureDetector(
                          onTap: () async {
                            if (_resolvedUid.isEmpty ||
                                !_cartWishlistService.isAvailable) {
                              return;
                            }
                            try {
                              final added =
                                  await _cartWishlistService.toggleFavorite(
                                uid: _resolvedUid,
                                product: product,
                              );
                              if (!context.mounted) return;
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
                        );
                      },
                    ),
                  ),
                ],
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
                        Column(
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
                            Row(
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
                                  ' ${product.rating} (${product.reviewsCount})',
                                  style: AppTypography.sans(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        Text(
                          'Rs ${product.price.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]},')}',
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
                        final isSelected = _selectedColorIndex == index;
                        return GestureDetector(
                          onTap: () {
                            setState(() {
                              _selectedColorIndex = index;
                            });
                          },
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
                    StreamBuilder<List<PatternStepModel>>(
                      stream: _stepsStream,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                                ConnectionState.waiting &&
                            !snapshot.hasData) {
                          return const Padding(
                            padding: EdgeInsets.symmetric(vertical: 24),
                            child: Center(
                              child: CircularProgressIndicator(
                                color: AppColors.primary,
                              ),
                            ),
                          );
                        }

                        if (snapshot.hasError) {
                          return Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppColors.borderLight),
                            ),
                            child: Text(
                              'Unable to load pattern steps right now.',
                              style: AppTypography.sans(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          );
                        }

                        final steps = snapshot.data ?? const [];
                        if (steps.isEmpty) {
                          return Container(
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
                          );
                        }

                        final totalSteps = steps.length;
                        final clampedStep = _currentStep.clamp(1, totalSteps);
                        final stepData = steps[clampedStep - 1];
                        final progressFraction = clampedStep / totalSteps;
                        final progressPercent =
                            (progressFraction * 100).round();

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                                valueColor: const AlwaysStoppedAnimation<Color>(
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
                                          ? () => _updateStep(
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
                                          ? () => _updateStep(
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
                          onPressed: _isAddingToCart
                              ? null
                              : () => _handleAddToCart(product),
                          icon: _isAddingToCart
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
                    StreamBuilder<List<ProductReview>>(
                      stream: _reviewsStream,
                      builder: (context, revSnap) {
                        final reviews = revSnap.data ?? const <ProductReview>[];
                        if (reviews.isEmpty) return const SizedBox.shrink();
                        return Column(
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
                        );
                      },
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ],
          ),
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
