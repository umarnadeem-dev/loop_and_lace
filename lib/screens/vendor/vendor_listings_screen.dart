import 'package:flutter/material.dart';

import '../../models/catalog_models.dart';
import '../../services/auth_service.dart';
import '../../services/catalog_service.dart';
import '../../theme/app_theme.dart';
import '../../viewmodels/vendor_viewmodels.dart';
import '../../widgets/crochet_image.dart';
import 'new_listing_screen.dart';

class VendorListingsScreen extends StatefulWidget {
  final VoidCallback onBack;
  final VoidCallback onNewListingTap;
  final String? vendorId;
  final String? studioName;
  final CatalogService? catalogService;

  const VendorListingsScreen({
    super.key,
    required this.onBack,
    required this.onNewListingTap,
    this.vendorId,
    this.studioName,
    this.catalogService,
  });

  @override
  State<VendorListingsScreen> createState() => _VendorListingsScreenState();
}

class _VendorListingsScreenState extends State<VendorListingsScreen> {
  late final VendorListingsViewModel _viewModel;

  String get _resolvedVendorId => widget.vendorId?.trim().isNotEmpty == true
      ? widget.vendorId!.trim()
      : (AuthService.instance.currentUser?.uid ?? '');

  String get _resolvedStudioName => widget.studioName?.trim().isNotEmpty == true
      ? widget.studioName!.trim()
      : 'My Studio';

  @override
  void initState() {
    super.initState();
    _viewModel = VendorListingsViewModel(
      vendorId: _resolvedVendorId,
      catalogService: widget.catalogService,
    );
  }

  @override
  void didUpdateWidget(covariant VendorListingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _viewModel.updateVendorId(_resolvedVendorId);
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  void _openEditListing(CatalogListing item) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (ctx) => NewListingScreen(
          vendorId: _resolvedVendorId,
          studioName: _resolvedStudioName,
          existingListing: item,
          catalogService: _viewModel.catalogService,
          onBack: () => Navigator.pop(ctx),
          onPublish: () => Navigator.pop(ctx),
        ),
      ),
    );
  }

  Future<void> _toggleVisibility(CatalogListing item) async {
    final error = await _viewModel.toggleVisibility(item);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error ??
              (item.isActive
                  ? '${item.title} is now hidden from customers.'
                  : '${item.title} is on sale again.'),
        ),
        backgroundColor:
            error == null ? AppColors.sage : const Color(0xFFD32F2F),
      ),
    );
  }

  Future<void> _confirmAndDelete(CatalogListing item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Text(
            'Delete Listing',
            style: AppTypography.serif(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          content: Text(
            'Are you sure you want to delete "${item.title}"? This will remove the listing and its pattern steps from the catalog.',
            style: AppTypography.sans(
              fontSize: 13,
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(
                'Cancel',
                style: AppTypography.sans(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(
                'Delete',
                style: AppTypography.sans(
                  color: const Color(0xFFD32F2F),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    final error = await _viewModel.deleteListing(item);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(error ?? 'Listing deleted successfully!'),
        backgroundColor:
            error == null ? AppColors.sage : const Color(0xFFD32F2F),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final isDeleting = _viewModel.isDeleting;
        final filteredItems = _viewModel.filteredListings;
        final selectedTab = _viewModel.selectedTab;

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
              'My Listings & Catalog',
              style: AppTypography.serif(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            centerTitle: false,
            actions: [
              IconButton(
                icon: const Icon(Icons.add, color: AppColors.primary),
                onPressed: isDeleting ? null : widget.onNewListingTap,
              ),
            ],
          ),
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Filter Chips
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: VendorListingsViewModel.tabs.map((tab) {
                        final isSel = selectedTab == tab;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8.0),
                          child: ChoiceChip(
                            label: Text(tab),
                            selected: isSel,
                            onSelected: (val) {
                              if (val) _viewModel.selectTab(tab);
                            },
                            backgroundColor: AppColors.surface,
                            selectedColor: AppColors.primary,
                            labelStyle: AppTypography.sans(
                              fontSize: 12,
                              fontWeight:
                                  isSel ? FontWeight.bold : FontWeight.w500,
                              color:
                                  isSel ? Colors.white : AppColors.textPrimary,
                            ),
                            showCheckmark: false,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide(
                                color: isSel
                                    ? AppColors.primary
                                    : AppColors.borderLight,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 12),

                  if (isDeleting) ...[
                    const LinearProgressIndicator(
                      color: AppColors.primary,
                      backgroundColor: AppColors.blush,
                    ),
                    const SizedBox(height: 10),
                  ],

                  Expanded(
                    child: _viewModel.isLoading
                        ? const Center(
                            child: CircularProgressIndicator(
                              color: AppColors.primary,
                            ),
                          )
                        : _viewModel.hasError
                            ? Center(
                                child: Text(
                                  'Unable to load your listings right now.',
                                  textAlign: TextAlign.center,
                                  style: AppTypography.sans(
                                    fontSize: 13,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${filteredItems.length} ${filteredItems.length == 1 ? 'item' : 'items'} in $_resolvedStudioName catalog',
                                    style: AppTypography.sans(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Expanded(
                                    child: filteredItems.isEmpty
                                        ? Center(
                                            child: Padding(
                                              padding: const EdgeInsets.all(24),
                                              child: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  const Icon(
                                                    Icons.inventory_2_outlined,
                                                    size: 42,
                                                    color: AppColors.textMuted,
                                                  ),
                                                  const SizedBox(height: 10),
                                                  Text(
                                                    !_viewModel.hasAnyListings
                                                        ? 'No listings published yet'
                                                        : 'No listings in "$selectedTab"',
                                                    style: AppTypography.serif(
                                                      fontSize: 16,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color:
                                                          AppColors.textPrimary,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 6),
                                                  Text(
                                                    'Tap "+ Create New Listing" below to publish your first product or crochet pattern.',
                                                    textAlign: TextAlign.center,
                                                    style: AppTypography.sans(
                                                      fontSize: 12,
                                                      color: AppColors
                                                          .textSecondary,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          )
                                        : ListView.builder(
                                  itemCount: filteredItems.length,
                                  itemBuilder: (context, index) {
                                    final item = filteredItems[index];
                                    return Container(
                                      margin: const EdgeInsets.only(bottom: 12),
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: AppColors.surface,
                                        borderRadius: BorderRadius.circular(18),
                                        border: Border.all(
                                          color: AppColors.borderLight,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black
                                                .withValues(alpha: 0.02),
                                            blurRadius: 4,
                                            offset: const Offset(0, 2),
                                          ),
                                        ],
                                      ),
                                      child: Row(
                                        children: [
                                          CrochetImage(
                                            imagePath: item.imagePath,
                                            width: 60,
                                            height: 60,
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          const SizedBox(width: 14),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    Expanded(
                                                      child: Text(
                                                        item.title,
                                                        style: AppTypography
                                                            .serif(
                                                          fontSize: 14,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          color: AppColors
                                                              .textPrimary,
                                                        ),
                                                      ),
                                                    ),
                                                    Container(
                                                      padding: const EdgeInsets
                                                          .symmetric(
                                                        horizontal: 6,
                                                        vertical: 2,
                                                      ),
                                                      decoration: BoxDecoration(
                                                        color: item.isPattern
                                                            ? AppColors.blush
                                                            : AppColors
                                                                .sageLight,
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(6),
                                                      ),
                                                      child: Text(
                                                        item.isPattern
                                                            ? 'Pattern'
                                                            : 'Physical',
                                                        style:
                                                            AppTypography.sans(
                                                          fontSize: 9,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          color: item.isPattern
                                                              ? AppColors
                                                                  .primary
                                                              : AppColors
                                                                  .sageDark,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  '${item.category} • Hook: ${item.hookSize}',
                                                  style: AppTypography.sans(
                                                    fontSize: 11,
                                                    color: AppColors.textMuted,
                                                  ),
                                                ),
                                                if (!item.isVisible)
                                                  Text(
                                                    item.hiddenByAdmin
                                                        ? 'Hidden by admin'
                                                        : item.vendorSuspended
                                                            ? 'Studio suspended'
                                                            : 'Hidden from customers',
                                                    style: AppTypography.sans(
                                                      fontSize: 10,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: const Color(
                                                        0xFFC62828,
                                                      ),
                                                    ),
                                                  ),
                                                const SizedBox(height: 4),
                                                Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment
                                                          .spaceBetween,
                                                  children: [
                                                    Text(
                                                      item.price == 0
                                                          ? 'Free'
                                                          : 'Rs ${item.price.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},')}',
                                                      style: AppTypography.sans(
                                                        fontSize: 13,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        color:
                                                            AppColors.primary,
                                                      ),
                                                    ),
                                                    Row(
                                                      children: [
                                                        const Icon(
                                                          Icons.star,
                                                          size: 12,
                                                          color: Color(
                                                            0xFFE6A122,
                                                          ),
                                                        ),
                                                        const SizedBox(width: 2),
                                                        Text(
                                                          item.reviewsCount > 0
                                                              ? '${item.rating} (${item.reviewsCount})'
                                                              : 'New',
                                                          style: AppTypography
                                                              .sans(
                                                            fontSize: 11,
                                                            color: AppColors
                                                                .textSecondary,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          IconButton(
                                            icon: Icon(
                                              item.isActive
                                                  ? Icons
                                                      .visibility_off_outlined
                                                  : Icons.visibility_outlined,
                                              size: 18,
                                              color: AppColors.textSecondary,
                                            ),
                                            tooltip: item.isActive
                                                ? 'Hide'
                                                : 'Show',
                                            onPressed: isDeleting ||
                                                    item.hiddenByAdmin
                                                ? null
                                                : () =>
                                                    _toggleVisibility(item),
                                          ),
                                          IconButton(
                                            icon: const Icon(
                                              Icons.edit_outlined,
                                              size: 18,
                                              color: AppColors.primary,
                                            ),
                                            tooltip: 'Edit',
                                            onPressed: isDeleting
                                                ? null
                                                : () => _openEditListing(item),
                                          ),
                                          IconButton(
                                            icon: const Icon(
                                              Icons.delete_outline,
                                              size: 18,
                                              color: Color(0xFFD32F2F),
                                            ),
                                            tooltip: 'Delete',
                                            onPressed: isDeleting
                                                ? null
                                                : () =>
                                                    _confirmAndDelete(item),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                        ),
                      ],
                    ),
              ),

              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: isDeleting ? null : widget.onNewListingTap,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('+ Create New Listing'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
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
      },
    );
  }
}
