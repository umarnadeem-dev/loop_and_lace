import 'package:flutter/material.dart';

import '../../models/app_models.dart';
import '../../services/catalog_service.dart';
import '../../theme/app_theme.dart';
import '../../viewmodels/customer_catalog_viewmodels.dart';
import '../../widgets/crochet_image.dart';

class PatternLibraryScreen extends StatefulWidget {
  final Function(ProductItem) onPatternSelect;
  final VoidCallback onNotificationTap;
  final CatalogService? catalogService;

  const PatternLibraryScreen({
    super.key,
    required this.onPatternSelect,
    required this.onNotificationTap,
    this.catalogService,
  });

  @override
  State<PatternLibraryScreen> createState() => _PatternLibraryScreenState();
}

class _PatternLibraryScreenState extends State<PatternLibraryScreen> {
  late final PatternLibraryViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = PatternLibraryViewModel(catalogService: widget.catalogService);
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
          child: ListenableBuilder(
            listenable: _viewModel,
            builder: (context, _) {
              final filtered = _viewModel.filteredPatterns;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      if (Navigator.canPop(context)) ...[
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          icon: const Icon(Icons.arrow_back_ios_new, size: 18),
                          onPressed: () => Navigator.pop(context),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Step-by-step guides',
                            style: AppTypography.sans(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Pattern Library',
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
              const SizedBox(height: 16),

              TextField(
                onChanged: _viewModel.setSearchQuery,
                decoration: InputDecoration(
                  isDense: true,
                  hintText: 'Search patterns or makers...',
                  prefixIcon: const Icon(Icons.search, size: 18),
                  filled: true,
                  fillColor: AppColors.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: AppColors.borderLight),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Filter Chips
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: PatternLibraryViewModel.difficulties.map((diff) {
                    final isSelected = _viewModel.selectedDifficulty == diff;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8.0),
                      child: FilterChip(
                        label: Text(diff),
                        selected: isSelected,
                        onSelected: (_) => _viewModel.selectDifficulty(diff),
                        labelStyle: AppTypography.sans(
                          fontSize: 12,
                          fontWeight:
                              isSelected ? FontWeight.w600 : FontWeight.w500,
                          color: isSelected
                              ? AppColors.primary
                              : AppColors.textSecondary,
                        ),
                        backgroundColor: AppColors.surface,
                        selectedColor: AppColors.blush.withValues(alpha: 0.6),
                        checkmarkColor: AppColors.primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                          side: BorderSide(
                            color: isSelected
                                ? AppColors.primary
                                : AppColors.border,
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 18),

              // Patterns List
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
                              'Unable to load patterns right now. Please try again.',
                              textAlign: TextAlign.center,
                              style: AppTypography.sans(
                                fontSize: 13,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          )
                        : filtered.isEmpty
                            ? Center(
                                child: Text(
                                  'No patterns match "${_viewModel.selectedDifficulty}".',
                                  textAlign: TextAlign.center,
                                  style: AppTypography.sans(
                                    fontSize: 13,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              )
                            : ListView.separated(
                                itemCount: filtered.length,
                                separatorBuilder: (context, index) =>
                                    const SizedBox(height: 14),
                                itemBuilder: (context, index) =>
                                    _buildPatternCard(filtered[index]),
                              ),
              ),
            ],
          );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildPatternCard(ProductItem item) {
    String hoursText = '4 hrs';
    if (item.difficulty == 'Intermediate') hoursText = '12 hrs';
    if (item.difficulty == 'Advanced') hoursText = '20 hrs';

    Color tagBg = AppColors.blush;
    Color tagText = AppColors.primary;
    if (item.difficulty == 'Intermediate') {
      tagBg = const Color(0xFFFFF0E0);
      tagText = const Color(0xFFD47A22);
    } else if (item.difficulty == 'Advanced') {
      tagBg = const Color(0xFFE5EFF9);
      tagText = const Color(0xFF2C6496);
    }

    return GestureDetector(
      onTap: () => widget.onPatternSelect(item),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.borderLight),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            // Thumbnail
            CrochetImage(
              imagePath: item.imagePath,
              width: 75,
              height: 75,
              borderRadius: BorderRadius.circular(14),
            ),
            const SizedBox(width: 14),

            // Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: tagBg,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      item.difficulty.toUpperCase(),
                      style: AppTypography.sans(
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        color: tagText,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.title,
                    style: AppTypography.serif(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.access_time, size: 13, color: AppColors.textMuted),
                          const SizedBox(width: 4),
                          Text(
                            hoursText,
                            style: AppTypography.sans(
                              fontSize: 12,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        item.price == 0 ? 'Free' : 'Rs ${item.price.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]},')}',
                        style: AppTypography.sans(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                        ),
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
  }
}
