import 'package:flutter/material.dart';

import '../../services/auth_service.dart';
import '../../services/engagement_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/local_image_gallery.dart';
import '../../viewmodels/customer_account_viewmodels.dart';
import '../../widgets/crochet_image.dart';
import '../../widgets/single_image_picker_sheet.dart';

class CustomOrderScreen extends StatefulWidget {
  final String? uid;
  final String? customerName;
  final String? targetVendorId;
  final String? targetMakerName;
  final VoidCallback onBack;
  final VoidCallback onRequestSent;
  final EngagementService? engagementService;

  const CustomOrderScreen({
    super.key,
    this.uid,
    this.customerName,
    this.targetVendorId,
    this.targetMakerName,
    required this.onBack,
    required this.onRequestSent,
    this.engagementService,
  });

  @override
  State<CustomOrderScreen> createState() => _CustomOrderScreenState();
}

class _CustomOrderScreenState extends State<CustomOrderScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _descController = TextEditingController();
  final TextEditingController _budgetController =
      TextEditingController(text: 'Rs 3,000');
  final TextEditingController _dateController = TextEditingController();
  late final CustomOrderViewModel _viewModel;

  final List<Color> _swatchColors = [
    const Color(0xFFD4798D), // Blush Pink
    const Color(0xFF6B8F77), // Sage Green
    const Color(0xFFF3E9D2), // Cream
    const Color(0xFFDCA852), // Mustard
  ];

  EngagementService get _service =>
      widget.engagementService ?? EngagementService.instance;
  String get _resolvedUid => widget.uid?.trim().isNotEmpty == true
      ? widget.uid!.trim()
      : (AuthService.instance.currentUser?.uid ?? '');

  @override
  void initState() {
    super.initState();
    _viewModel = CustomOrderViewModel(
      uid: _resolvedUid,
      customerName: widget.customerName ??
          AuthService.displayNameOrEmail(AuthService.instance.currentUser),
      targetVendorId: widget.targetVendorId ?? '',
      targetMakerName: widget.targetMakerName ?? 'Any Available Maker',
      engagementService: _service,
    );
    final targetDate = DateTime.now().add(const Duration(days: 14));
    _dateController.text =
        '${targetDate.day}/${targetDate.month}/${targetDate.year}';
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _budgetController.dispose();
    _dateController.dispose();
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _pickDeadline() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now.add(const Duration(days: 14)),
      firstDate: now.add(const Duration(days: 1)),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (picked != null && mounted) {
      _dateController.text = '${picked.day}/${picked.month}/${picked.year}';
    }
  }

  Future<void> _pickReferencePhoto() async {
    final selected = await showSingleImagePicker(
      context,
      title: 'Add a reference photo',
      galleryOptions: [
        ...LocalImageGallery.productImages,
        ...LocalImageGallery.patternImages,
      ],
    );

    if (selected != null && mounted) {
      _viewModel.setReferenceImagePath(selected);
    }
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final err = await _viewModel.submitRequest(
      title: _titleController.text.trim(),
      description: _descController.text.trim(),
      estimatedBudget: _budgetController.text.trim(),
      requestedDeadline: _dateController.text.trim(),
    );
    if (!mounted) return;
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(err),
          backgroundColor: const Color(0xFFD32F2F),
        ),
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Custom order request sent to makers!'),
        backgroundColor: AppColors.primary,
      ),
    );
    widget.onRequestSent();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _viewModel,
          builder: (context, _) {
            final isSubmitting = _viewModel.isSubmitting;
            return SingleChildScrollView(
              padding:
                  const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header
                    Row(
                      children: [
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          icon: const Icon(Icons.arrow_back_ios_new, size: 18),
                          onPressed: isSubmitting ? null : widget.onBack,
                        ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Custom order',
                            style: AppTypography.serif(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            widget.targetMakerName != null
                                ? 'Direct request to ${widget.targetMakerName}'
                                : 'Tell us your custom colors & size, and our makers will craft it.',
                            style: AppTypography.sans(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                Text(
                  'Title (Optional)',
                  style: AppTypography.sans(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _titleController,
                  enabled: !isSubmitting,
                  decoration: InputDecoration(
                    hintText: 'e.g. Cream Bunny with Pink Scarf',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                Text(
                  'What should we make?',
                  style: AppTypography.sans(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _descController,
                  enabled: !isSubmitting,
                  maxLines: 3,
                  validator: (val) => (val == null || val.trim().length < 8)
                      ? 'Please describe your custom piece (min 8 chars)'
                      : null,
                  decoration: InputDecoration(
                    hintText: 'Describe your custom crochet piece...',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
                const SizedBox(height: 18),

                Text(
                  'Category',
                  style: AppTypography.sans(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _viewModel.categories.map((cat) {
                      final isSelected = _viewModel.selectedCategory == cat;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8.0),
                        child: ChoiceChip(
                          label: Text(cat),
                          selected: isSelected,
                          onSelected: isSubmitting
                              ? null
                              : (selected) {
                                  if (selected) {
                                    _viewModel.selectCategory(cat);
                                  }
                                },
                          labelStyle: AppTypography.sans(
                            fontSize: 12,
                            fontWeight:
                                isSelected ? FontWeight.w600 : FontWeight.w500,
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
                const SizedBox(height: 18),

                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Colour',
                            style: AppTypography.sans(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: List.generate(_swatchColors.length, (index) {
                              final isSelected = _viewModel.selectedColorIndex == index;
                              return GestureDetector(
                                onTap: isSubmitting
                                    ? null
                                    : () => _viewModel.selectColor(index),
                                child: Container(
                                  margin: const EdgeInsets.only(right: 8),
                                  padding: const EdgeInsets.all(2),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: isSelected
                                          ? AppColors.primary
                                          : Colors.transparent,
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Container(
                                    width: 22,
                                    height: 22,
                                    decoration: BoxDecoration(
                                      color: _swatchColors[index],
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Size',
                            style: AppTypography.sans(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: CustomOrderViewModel.sizes.map((sz) {
                              final isSelected = _viewModel.selectedSize == sz;
                              return GestureDetector(
                                onTap: isSubmitting
                                    ? null
                                    : () => _viewModel.selectSize(sz),
                                child: Container(
                                  margin: const EdgeInsets.only(right: 8),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? AppColors.primary
                                        : AppColors.surface,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: isSelected
                                          ? AppColors.primary
                                          : AppColors.border,
                                    ),
                                  ),
                                  child: Text(
                                    sz,
                                    style: AppTypography.sans(
                                      fontSize: 12,
                                      fontWeight: isSelected
                                          ? FontWeight.bold
                                          : FontWeight.w500,
                                      color: isSelected
                                          ? Colors.white
                                          : AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Budget',
                            style: AppTypography.sans(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _budgetController,
                            enabled: !isSubmitting,
                            validator: (val) =>
                                (val == null || val.trim().isEmpty)
                                    ? 'Enter budget'
                                    : null,
                            decoration: const InputDecoration(
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Needed by',
                            style: AppTypography.sans(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _dateController,
                            readOnly: true,
                            onTap: isSubmitting ? null : _pickDeadline,
                            decoration: const InputDecoration(
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 12,
                              ),
                              suffixIcon: Icon(
                                Icons.calendar_today_outlined,
                                size: 16,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                GestureDetector(
                  onTap: isSubmitting ? null : _pickReferencePhoto,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      vertical: 14,
                      horizontal: 16,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: _viewModel.referenceImagePath != null
                        ? Row(
                            children: [
                              CrochetImage(
                                imagePath: _viewModel.referenceImagePath!,
                                width: 44,
                                height: 44,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'Reference photo added (tap to change)',
                                  style: AppTypography.sans(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.close, size: 16),
                                onPressed: () =>
                                    _viewModel.setReferenceImagePath(null),
                              ),
                            ],
                          )
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.collections_outlined,
                                size: 20,
                                color: AppColors.textSecondary,
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  'Upload or choose a reference photo (optional)',
                                  style: AppTypography.sans(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
                const SizedBox(height: 24),

                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: isSubmitting ? null : _submit,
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
                        : const Text('Send request'),
                  ),
                ),
                const SizedBox(height: 16),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
