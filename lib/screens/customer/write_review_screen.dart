import 'package:flutter/material.dart';

import '../../models/app_models.dart';
import '../../services/auth_service.dart';
import '../../services/engagement_service.dart';
import '../../theme/app_theme.dart';
import '../../viewmodels/customer_account_viewmodels.dart';
import '../../widgets/crochet_image.dart';

class WriteReviewScreen extends StatefulWidget {
  final String? uid;
  final String? customerName;
  final String productId;
  final String vendorId;
  final String productTitle;
  final String makerName;
  final String imagePath;
  final VoidCallback onBack;
  final Function(ReviewItem)? onReviewSubmitted;
  final EngagementService? engagementService;

  const WriteReviewScreen({
    super.key,
    this.uid,
    this.customerName,
    this.productId = '',
    this.vendorId = '',
    required this.productTitle,
    required this.makerName,
    required this.imagePath,
    required this.onBack,
    this.onReviewSubmitted,
    this.engagementService,
  });

  @override
  State<WriteReviewScreen> createState() => _WriteReviewScreenState();
}

class _WriteReviewScreenState extends State<WriteReviewScreen> {
  final TextEditingController _commentController = TextEditingController();
  late final WriteReviewViewModel _viewModel;

  EngagementService get _service =>
      widget.engagementService ?? EngagementService.instance;
  String get _resolvedUid => widget.uid?.trim().isNotEmpty == true
      ? widget.uid!.trim()
      : (AuthService.instance.currentUser?.uid ?? '');
  String get _resolvedName => widget.customerName?.trim().isNotEmpty == true
      ? widget.customerName!.trim()
      : AuthService.displayNameOrEmail(AuthService.instance.currentUser);

  @override
  void initState() {
    super.initState();
    _viewModel = WriteReviewViewModel(
      uid: _resolvedUid,
      customerName: _resolvedName,
      productId: widget.productId,
      vendorId: widget.vendorId,
      productTitle: widget.productTitle,
      makerName: widget.makerName,
      engagementService: _service,
    );
  }

  @override
  void dispose() {
    _commentController.dispose();
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _submitReview() async {
    final result = await _viewModel.submitReview(_commentController.text);
    if (!mounted) return;
    if (result.error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.error!),
          backgroundColor: result.error!.contains('comment')
              ? AppColors.primary
              : const Color(0xFFD32F2F),
        ),
      );
      return;
    }
    if (result.review != null) {
      widget.onReviewSubmitted?.call(result.review!);
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Thank you! Your handmade review has been published. ✿'),
        backgroundColor: AppColors.sage,
      ),
    );
    widget.onBack();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final isSubmitting = _viewModel.isSubmitting;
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
              onPressed: isSubmitting ? null : widget.onBack,
            ),
        title: Text(
          'Rate & Review',
          style: AppTypography.serif(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
        centerTitle: false,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Row(
                  children: [
                    CrochetImage(
                      imagePath: widget.imagePath,
                      width: 54,
                      height: 54,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.productTitle,
                            style: AppTypography.serif(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            'Crafted by ${widget.makerName}',
                            style: AppTypography.sans(
                              fontSize: 12,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'How was your piece?',
                style: AppTypography.serif(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (index) {
                  final starIndex = index + 1;
                  final isFilled = starIndex <= _viewModel.rating;
                  return IconButton(
                    iconSize: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    icon: Icon(
                      isFilled ? Icons.star_rounded : Icons.star_outline_rounded,
                      color:
                          isFilled ? const Color(0xFFE6A122) : AppColors.border,
                    ),
                    onPressed: isSubmitting
                        ? null
                        : () => _viewModel.setRating(starIndex),
                  );
                }),
              ),
              const SizedBox(height: 6),
              Text(
                WriteReviewViewModel.ratingLabels[_viewModel.rating - 1],
                style: AppTypography.sans(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 24),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'What did you like most?',
                  style: AppTypography.sans(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: WriteReviewViewModel.availableTags.map((tag) {
                  final isSelected = _viewModel.selectedTags.contains(tag);
                  return FilterChip(
                    label: Text(tag),
                    selected: isSelected,
                    onSelected: isSubmitting
                        ? null
                        : (_) => _viewModel.toggleTag(tag),
                    labelStyle: AppTypography.sans(
                      fontSize: 12,
                      fontWeight:
                          isSelected ? FontWeight.bold : FontWeight.normal,
                      color: isSelected
                          ? AppColors.primaryDark
                          : AppColors.textSecondary,
                    ),
                    backgroundColor: AppColors.surface,
                    selectedColor: AppColors.blush,
                    checkmarkColor: AppColors.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: isSelected
                            ? AppColors.primary
                            : AppColors.borderLight,
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 24),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Your detailed review',
                  style: AppTypography.sans(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _commentController,
                enabled: !isSubmitting,
                maxLines: 4,
                decoration: InputDecoration(
                  hintText:
                      'Share your thoughts on the softness, stitches, colors, or message to the artisan...',
                  hintStyle: AppTypography.sans(
                    fontSize: 12,
                    color: AppColors.textMuted,
                  ),
                  filled: true,
                  fillColor: AppColors.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: AppColors.borderLight),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: AppColors.borderLight),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Post publicly',
                        style: AppTypography.sans(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        'Display name as "$_resolvedName"',
                        style: AppTypography.sans(
                          fontSize: 11,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                  Switch(
                    value: _viewModel.isPublic,
                    activeThumbColor: AppColors.primary,
                    onChanged: isSubmitting ? null : _viewModel.setPublic,
                  ),
                ],
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: isSubmitting ? null : _submitReview,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: isSubmitting
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            valueColor:
                                AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : Text(
                          'Submit Review',
                          style: AppTypography.sans(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
        );
      },
    );
  }
}
