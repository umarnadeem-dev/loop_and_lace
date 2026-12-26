import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/app_models.dart';
import '../../models/catalog_models.dart';
import '../../models/marketplace_models.dart';
import '../../models/user_profile.dart';
import '../../services/catalog_service.dart';
import '../../services/engagement_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/crochet_image.dart';

class VendorProfileViewScreen extends StatefulWidget {
  final String vendorName;
  final VoidCallback onBack;
  final Function(ProductItem) onProductTap;
  final VoidCallback onRequestCustomTap;
  final CatalogService? catalogService;
  final EngagementService? engagementService;

  const VendorProfileViewScreen({
    super.key,
    required this.vendorName,
    required this.onBack,
    required this.onProductTap,
    required this.onRequestCustomTap,
    this.catalogService,
    this.engagementService,
  });

  @override
  State<VendorProfileViewScreen> createState() =>
      _VendorProfileViewScreenState();
}

class _VendorProfileViewScreenState extends State<VendorProfileViewScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late Stream<List<VendorApplication>> _vendorsStream;
  late Stream<List<CatalogListing>> _listingsStream;
  late Stream<List<ProductReview>> _reviewsStream;

  CatalogService get _catalogService =>
      widget.catalogService ?? CatalogService.instance;
  EngagementService get _engagementService =>
      widget.engagementService ?? EngagementService.instance;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _vendorsStream = _engagementService.watchActiveVendors();
    _listingsStream = _catalogService.watchListings();
    _reviewsStream =
        _engagementService.watchReviews(makerName: widget.vendorName);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: StreamBuilder<List<VendorApplication>>(
          stream: _vendorsStream,
          builder: (context, vendorSnap) {
            final activeVendors = vendorSnap.data ?? const [];
            final matchedVendor = activeVendors.where((v) {
              final target = widget.vendorName.trim().toLowerCase();
              return v.studioName.trim().toLowerCase() == target;
            }).firstOrNull;

            final studioName =
                matchedVendor?.studioName.isNotEmpty == true
                    ? matchedVendor!.studioName
                    : widget.vendorName;
            final location = matchedVendor?.location.isNotEmpty == true
                ? matchedVendor!.location
                : 'Lahore, Pakistan';
            final bio = matchedVendor?.bio.isNotEmpty == true
                ? matchedVendor!.bio
                : 'Passionate Pakistani crochet maker crafting heirloom pieces.';
            final avatarLetter = studioName.isNotEmpty
                ? studioName[0].toUpperCase()
                : 'S';

            return StreamBuilder<List<ProductReview>>(
              stream: _reviewsStream,
              builder: (context, reviewSnap) {
                final reviews = reviewSnap.data ?? const <ProductReview>[];
                final avgRating = reviews.isNotEmpty
                    ? (reviews.fold<double>(0, (s, r) => s + r.rating) /
                        reviews.length)
                    : 4.9;

                return StreamBuilder<List<CatalogListing>>(
                  stream: _listingsStream,
                  builder: (context, catalogSnap) {
                    final allListings = catalogSnap.data ?? const [];
                    final makerItems = allListings
                        .where(
                          (item) =>
                              item.maker.trim().toLowerCase() ==
                                  studioName.trim().toLowerCase() ||
                              item.maker
                                  .toLowerCase()
                                  .contains(studioName.toLowerCase()),
                        )
                        .toList();

                    final displayProducts = makerItems
                        .where((i) => !i.isPattern)
                        .map((i) => i.toProductItem())
                        .toList();
                    final displayPatterns = makerItems
                        .where((i) => i.isPattern)
                        .map((i) => i.toProductItem())
                        .toList();

                    return NestedScrollView(
                      headerSliverBuilder: (context, innerBoxIsScrolled) {
                        return [
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 12,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      IconButton(
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(),
                                        icon: const Icon(
                                          Icons.arrow_back_ios_new,
                                          size: 18,
                                        ),
                                        onPressed: widget.onBack,
                                      ),
                                      IconButton(
                                        icon: const Icon(
                                          Icons.share_outlined,
                                          size: 20,
                                        ),
                                        onPressed: () {
                                          final link =
                                              'loopandlace.pk/makers/${studioName.toLowerCase().replaceAll(' ', '')}';
                                          Clipboard.setData(
                                            ClipboardData(text: link),
                                          );
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                'Shop link copied: $link',
                                              ),
                                              backgroundColor: AppColors.sage,
                                            ),
                                          );
                                        },
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      Container(
                                        width: 72,
                                        height: 72,
                                        decoration: BoxDecoration(
                                          color: AppColors.blush,
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: AppColors.primaryLight,
                                            width: 2,
                                          ),
                                        ),
                                        child: Center(
                                          child: Text(
                                            avatarLetter,
                                            style: AppTypography.serif(
                                              fontSize: 32,
                                              fontWeight: FontWeight.bold,
                                              color: AppColors.primary,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 16),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Flexible(
                                                  child: Text(
                                                    studioName,
                                                    style: AppTypography.serif(
                                                      fontSize: 20,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color:
                                                          AppColors.textPrimary,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 4),
                                                const Icon(
                                                  Icons.verified,
                                                  size: 16,
                                                  color: AppColors.primary,
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              location,
                                              style: AppTypography.sans(
                                                fontSize: 12,
                                                color: AppColors.textSecondary,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Row(
                                              children: [
                                                const Icon(
                                                  Icons.star,
                                                  size: 14,
                                                  color: Color(0xFFE6A122),
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  '${avgRating.toStringAsFixed(1)} (${reviews.length} reviews) • ${makerItems.length} listings',
                                                  style: AppTypography.sans(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w600,
                                                    color:
                                                        AppColors.textPrimary,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 16),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: AppColors.surface,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: AppColors.borderLight,
                                      ),
                                    ),
                                    child: Text(
                                      bio,
                                      style: AppTypography.sans(
                                        fontSize: 12,
                                        color: AppColors.textSecondary,
                                        height: 1.4,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  SizedBox(
                                    width: double.infinity,
                                    height: 46,
                                    child: ElevatedButton.icon(
                                      onPressed: widget.onRequestCustomTap,
                                      icon: const Icon(
                                        Icons.auto_awesome,
                                        size: 16,
                                      ),
                                      label: Text(
                                        'Request Custom Order from $studioName',
                                      ),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppColors.primary,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(14),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  TabBar(
                                    controller: _tabController,
                                    labelColor: AppColors.primary,
                                    unselectedLabelColor:
                                        AppColors.textSecondary,
                                    indicatorColor: AppColors.primary,
                                    indicatorWeight: 2.5,
                                    labelStyle: AppTypography.sans(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    unselectedLabelStyle:
                                        AppTypography.sans(fontSize: 13),
                                    tabs: const [
                                      Tab(text: 'Creations'),
                                      Tab(text: 'Patterns'),
                                      Tab(text: 'Reviews'),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ];
                      },
                      body: TabBarView(
                        controller: _tabController,
                        children: [
                          _buildProductGrid(
                            displayProducts,
                            emptyMessage: 'No handmade items listed yet.',
                          ),
                          _buildProductGrid(
                            displayPatterns,
                            emptyMessage: 'No crochet patterns listed yet.',
                          ),
                          _buildReviewsList(reviews),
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

  Widget _buildProductGrid(
    List<ProductItem> items, {
    required String emptyMessage,
  }) {
    if (items.isEmpty) {
      return Center(
        child: Text(
          emptyMessage,
          style: AppTypography.sans(
            fontSize: 13,
            color: AppColors.textSecondary,
          ),
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 14,
        mainAxisSpacing: 14,
        childAspectRatio: 0.74,
      ),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final p = items[index];
        return GestureDetector(
          onTap: () => widget.onProductTap(p),
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: CrochetImage(
                    imagePath: p.imagePath,
                    fit: BoxFit.cover,
                    width: double.infinity,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(16),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.serif(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            p.price == 0 ? 'Free' : 'Rs ${p.price}',
                            style: AppTypography.sans(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary,
                            ),
                          ),
                          Row(
                            children: [
                              const Icon(
                                Icons.star,
                                size: 12,
                                color: Color(0xFFE6A122),
                              ),
                              const SizedBox(width: 2),
                              Text(
                                '${p.rating}',
                                style: AppTypography.sans(
                                  fontSize: 11,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildReviewsList(List<ProductReview> reviews) {
    if (reviews.isEmpty) {
      return Center(
        child: Text(
          'No reviews yet for this studio.',
          style: AppTypography.sans(
            fontSize: 13,
            color: AppColors.textSecondary,
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      itemCount: reviews.length,
      itemBuilder: (context, index) {
        final rev = reviews[index];
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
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
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    rev.userName,
                    style: AppTypography.sans(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Row(
                    children: List.generate(
                      rev.rating.round().clamp(1, 5),
                      (i) => const Icon(
                        Icons.star,
                        size: 14,
                        color: Color(0xFFE6A122),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                'Purchased ${rev.productTitle.isNotEmpty ? rev.productTitle : "Handmade Item"} • ${rev.dateText}',
                style: AppTypography.sans(
                  fontSize: 10,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                rev.comment,
                style: AppTypography.sans(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                  height: 1.3,
                ),
              ),
              if (rev.tags.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  children: rev.tags.map((tag) {
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceWarm,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        tag,
                        style: AppTypography.sans(
                          fontSize: 10,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
