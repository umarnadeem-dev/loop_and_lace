import 'package:flutter/material.dart';

import '../../models/catalog_models.dart';
import '../../services/auth_service.dart';
import '../../services/catalog_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/local_image_gallery.dart';
import '../../widgets/crochet_image.dart';

class NewListingScreen extends StatefulWidget {
  final VoidCallback onBack;
  final VoidCallback onPublish;
  final String? vendorId;
  final String? studioName;
  final CatalogListing? existingListing;
  final CatalogService? catalogService;

  const NewListingScreen({
    super.key,
    required this.onBack,
    required this.onPublish,
    this.vendorId,
    this.studioName,
    this.existingListing,
    this.catalogService,
  });

  @override
  State<NewListingScreen> createState() => _NewListingScreenState();
}

class _EditableStepControllers {
  final TextEditingController instruction;
  final TextEditingController tip;

  _EditableStepControllers({String instruction = '', String tip = ''})
      : instruction = TextEditingController(text: instruction),
        tip = TextEditingController(text: tip);

  void dispose() {
    instruction.dispose();
    tip.dispose();
  }
}

class _NewListingScreenState extends State<NewListingScreen> {
  final _formKey = GlobalKey<FormState>();
  late String _listingType; // 'Product' or 'Pattern'
  late final TextEditingController _titleController;
  late final TextEditingController _priceController;
  late final TextEditingController _timeController;
  late final TextEditingController _hookController;
  late final TextEditingController _yarnController;
  late final TextEditingController _instructionsController;

  late String _selectedCategory;
  late String _selectedDifficulty;
  final List<String> _difficulties = ['Beginner', 'Intermediate', 'Advanced'];

  final List<String> _selectedImagePaths = [];
  final List<_EditableStepControllers> _stepControllers = [];

  late Stream<List<CategoryItem>> _categoriesStream;
  bool _isSubmitting = false;
  bool _isLoadingSteps = false;
  String? _errorMessage;

  bool get _isEditing => widget.existingListing != null;

  CatalogService get _catalogService =>
      widget.catalogService ?? CatalogService.instance;

  String get _resolvedVendorId => widget.vendorId?.trim().isNotEmpty == true
      ? widget.vendorId!.trim()
      : (AuthService.instance.currentUser?.uid ?? '');

  String get _resolvedStudioName => widget.studioName?.trim().isNotEmpty == true
      ? widget.studioName!.trim()
      : 'Loop & Lace Studio';

  @override
  void initState() {
    super.initState();
    final existing = widget.existingListing;
    _listingType = (existing?.isPattern ?? false) ? 'Pattern' : 'Product';
    _titleController = TextEditingController(text: existing?.title ?? '');
    _priceController = TextEditingController(
      text: existing != null ? existing.price.toString() : '',
    );
    _timeController = TextEditingController(
      text: existing?.makingTime ?? '3 days',
    );
    _hookController = TextEditingController(
      text: existing?.hookSize ?? '3.5 mm',
    );
    _yarnController = TextEditingController(
      text: existing?.yarnType ?? 'Cotton DK',
    );
    _instructionsController = TextEditingController(
      text: existing?.instructions ?? '',
    );
    _selectedCategory = existing?.category ?? 'Amigurumi';
    _selectedDifficulty = existing?.difficulty ?? 'Beginner';

    if (existing != null) {
      if (existing.imageUrls.isNotEmpty) {
        _selectedImagePaths.addAll(
          existing.imageUrls.where(LocalImageGallery.isValidLocalAssetPath),
        );
      } else if (LocalImageGallery.isValidLocalAssetPath(existing.imagePath)) {
        _selectedImagePaths.add(existing.imagePath);
      }
      _loadExistingSteps(existing.id);
    }

    _categoriesStream = _catalogService.watchCategories();
  }

  Future<void> _loadExistingSteps(String productId) async {
    setState(() => _isLoadingSteps = true);
    try {
      final steps = await _catalogService.getPatternSteps(productId);
      if (!mounted) return;
      setState(() {
        for (final c in _stepControllers) {
          c.dispose();
        }
        _stepControllers.clear();
        for (final step in steps) {
          _stepControllers.add(
            _EditableStepControllers(
              instruction: step.instruction,
              tip: step.craftingTip,
            ),
          );
        }
        _isLoadingSteps = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _isLoadingSteps = false);
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _priceController.dispose();
    _timeController.dispose();
    _hookController.dispose();
    _yarnController.dispose();
    _instructionsController.dispose();
    for (final c in _stepControllers) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _openLocalGallerySheet() async {
    if (_isSubmitting) return;
    setState(() => _errorMessage = null);

    final initialGroup =
        _listingType == 'Pattern' ? 'Patterns' : 'Products';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        String selectedGroup = initialGroup;
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            final options = selectedGroup == 'All'
                ? LocalImageGallery.allOptions
                : LocalImageGallery.allOptions
                    .where((o) => o.group == selectedGroup)
                    .toList();

            return SafeArea(
              child: SizedBox(
                height: MediaQuery.of(sheetContext).size.height * 0.72,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Select Local Image',
                            style: AppTypography.serif(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(sheetContext),
                            child: Text(
                              'Done',
                              style: AppTypography.sans(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: LocalImageGallery.groups.map((group) {
                            final isSel = selectedGroup == group;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(group),
                                selected: isSel,
                                onSelected: (val) {
                                  if (val) {
                                    setSheetState(() => selectedGroup = group);
                                  }
                                },
                                backgroundColor: AppColors.surfaceWarm,
                                selectedColor: AppColors.primary,
                                showCheckmark: false,
                                labelStyle: AppTypography.sans(
                                  fontSize: 12,
                                  fontWeight: isSel
                                      ? FontWeight.bold
                                      : FontWeight.w500,
                                  color: isSel
                                      ? Colors.white
                                      : AppColors.textPrimary,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: GridView.builder(
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            crossAxisSpacing: 10,
                            mainAxisSpacing: 10,
                            childAspectRatio: 0.95,
                          ),
                          itemCount: options.length,
                          itemBuilder: (context, index) {
                            final option = options[index];
                            final isChosen =
                                _selectedImagePaths.contains(option.assetPath);
                            return GestureDetector(
                              onTap: () {
                                setState(() {
                                  if (isChosen) {
                                    _selectedImagePaths
                                        .remove(option.assetPath);
                                  } else {
                                    _selectedImagePaths.add(option.assetPath);
                                  }
                                });
                                setSheetState(() {});
                              },
                              child: Container(
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceWarm,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: isChosen
                                        ? AppColors.primary
                                        : AppColors.borderLight,
                                    width: isChosen ? 2 : 1,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Expanded(
                                      child: Stack(
                                        fit: StackFit.expand,
                                        children: [
                                          CrochetImage(
                                            imagePath: option.assetPath,
                                            borderRadius:
                                                const BorderRadius.vertical(
                                              top: Radius.circular(12),
                                            ),
                                          ),
                                          if (isChosen)
                                            Positioned(
                                              top: 6,
                                              right: 6,
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.all(3),
                                                decoration: const BoxDecoration(
                                                  color: AppColors.primary,
                                                  shape: BoxShape.circle,
                                                ),
                                                child: const Icon(
                                                  Icons.check,
                                                  size: 12,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 5,
                                      ),
                                      child: Text(
                                        option.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        textAlign: TextAlign.center,
                                        style: AppTypography.sans(
                                          fontSize: 10,
                                          fontWeight: isChosen
                                              ? FontWeight.bold
                                              : FontWeight.w500,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _addStepField() {
    setState(() {
      _stepControllers.add(_EditableStepControllers());
    });
  }

  void _removeStepField(int index) {
    setState(() {
      final removed = _stepControllers.removeAt(index);
      removed.dispose();
    });
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _errorMessage = null);

    if (!(_formKey.currentState?.validate() ?? false)) return;

    if (_selectedImagePaths.isEmpty) {
      setState(() {
        _errorMessage =
            'Please select at least one image from the local gallery.';
      });
      return;
    }

    final parsedPrice = int.tryParse(
      _priceController.text.replaceAll(RegExp(r'[^0-9]'), ''),
    );
    if (parsedPrice == null || parsedPrice < 0) {
      setState(() {
        _errorMessage = 'Please enter a valid price in PKR.';
      });
      return;
    }

    final steps = <PatternStepModel>[];
    for (var i = 0; i < _stepControllers.length; i++) {
      final inst = _stepControllers[i].instruction.text.trim();
      final tip = _stepControllers[i].tip.text.trim();
      if (inst.isNotEmpty) {
        steps.add(
          PatternStepModel(
            stepNumber: steps.length + 1,
            instruction: inst,
            craftingTip: tip,
          ),
        );
      }
    }

    final isPattern = _listingType == 'Pattern';
    final listingPayload = CatalogListing(
      id: widget.existingListing?.id ?? '',
      vendorId: _resolvedVendorId,
      maker: widget.existingListing?.maker ?? _resolvedStudioName,
      title: _titleController.text.trim(),
      price: parsedPrice,
      rating: widget.existingListing?.rating ?? 5.0,
      reviewsCount: widget.existingListing?.reviewsCount ?? 0,
      imagePath: _selectedImagePaths.first,
      imageUrls: List<String>.from(_selectedImagePaths),
      category: _selectedCategory,
      hookSize: _hookController.text.trim().isNotEmpty
          ? _hookController.text.trim()
          : '3.5 mm',
      yarnType: _yarnController.text.trim().isNotEmpty
          ? _yarnController.text.trim()
          : 'Cotton DK',
      difficulty: _selectedDifficulty,
      makingTime: _timeController.text.trim().isNotEmpty
          ? _timeController.text.trim()
          : (isPattern ? 'Instant PDF + Guide' : '3 days'),
      instructions: _instructionsController.text.trim(),
      isPattern: isPattern,
      isActive: true,
      isFavorite: widget.existingListing?.isFavorite ?? false,
    );

    setState(() => _isSubmitting = true);

    try {
      if (_isEditing) {
        await _catalogService.updateListing(
          vendorId: _resolvedVendorId,
          existingListing: widget.existingListing!,
          updatedListing: listingPayload,
          steps: steps,
        );
      } else {
        await _catalogService.createListing(
          vendorId: _resolvedVendorId,
          maker: _resolvedStudioName,
          listing: listingPayload,
          steps: steps,
        );
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isEditing
                ? 'Listing updated successfully!'
                : 'Listing published successfully!',
          ),
          backgroundColor: AppColors.primary,
        ),
      );
      widget.onPublish();
    } on CatalogException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorMessage = 'Unable to save listing right now. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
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
                      onPressed: _isSubmitting ? null : widget.onBack,
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _resolvedStudioName,
                          style: AppTypography.sans(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        Text(
                          _isEditing ? 'Edit listing' : 'New listing',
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
                const SizedBox(height: 18),

                // Product / Pattern Switch
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceWarm,
                    borderRadius: BorderRadius.circular(25),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Row(
                    children: ['Product', 'Pattern'].map((type) {
                      final isSel = _listingType == type;
                      return Expanded(
                        child: GestureDetector(
                          onTap: _isSubmitting
                              ? null
                              : () => setState(() => _listingType = type),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color:
                                  isSel ? AppColors.surface : Colors.transparent,
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: isSel
                                  ? [
                                      BoxShadow(
                                        color:
                                            Colors.black.withValues(alpha: 0.05),
                                        blurRadius: 4,
                                      ),
                                    ]
                                  : null,
                            ),
                            child: Text(
                              type,
                              textAlign: TextAlign.center,
                              style: AppTypography.sans(
                                fontSize: 13,
                                fontWeight:
                                    isSel ? FontWeight.bold : FontWeight.w500,
                                color: isSel
                                    ? AppColors.primary
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 20),

                // Local Gallery Photos Section
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Photos (Local Gallery)',
                      style: AppTypography.sans(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      '${_selectedImagePaths.length} selected',
                      style: AppTypography.sans(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: _isSubmitting ? null : _openLocalGallerySheet,
                        child: Container(
                          width: 74,
                          height: 74,
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.collections_outlined,
                                size: 22,
                                color: AppColors.primary,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Gallery',
                                style: AppTypography.sans(
                                  fontSize: 11,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      ..._selectedImagePaths.asMap().entries.map((entry) {
                        return Padding(
                          padding: const EdgeInsets.only(left: 10),
                          child: Stack(
                            children: [
                              CrochetImage(
                                imagePath: entry.value,
                                width: 74,
                                height: 74,
                              ),
                              if (entry.key == 0)
                                Positioned(
                                  bottom: 4,
                                  left: 4,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.65),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      'Cover',
                                      style: AppTypography.sans(
                                        fontSize: 9,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              Positioned(
                                top: 2,
                                right: 2,
                                child: GestureDetector(
                                  onTap: _isSubmitting
                                      ? null
                                      : () => setState(
                                            () => _selectedImagePaths
                                                .removeAt(entry.key),
                                          ),
                                  child: Container(
                                    padding: const EdgeInsets.all(2),
                                    decoration: const BoxDecoration(
                                      color: Colors.black54,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.close,
                                      size: 12,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Title Field
                Text(
                  'Title',
                  style: AppTypography.sans(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _titleController,
                  enabled: !_isSubmitting,
                  validator: (val) => (val == null || val.trim().length < 2)
                      ? 'Please enter a listing title'
                      : null,
                  decoration: const InputDecoration(
                    hintText: 'e.g. Granny Square Bag',
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                ),
                const SizedBox(height: 18),

                // Category (dynamic from Firestore `categories`)
                Text(
                  'Category',
                  style: AppTypography.sans(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                StreamBuilder<List<CategoryItem>>(
                  stream: _categoriesStream,
                  builder: (context, catSnap) {
                    final dynamicNames = (catSnap.data ?? const <CategoryItem>[])
                        .map((c) => c.name)
                        .where((name) => name.isNotEmpty)
                        .toList();
                    final categories = dynamicNames.isNotEmpty
                        ? dynamicNames
                        : const ['Amigurumi', 'Wearables', 'Blankets', 'Bags'];
                    if (!categories.contains(_selectedCategory)) {
                      _selectedCategory = categories.first;
                    }
                    return SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: categories.map((cat) {
                          final isSelected = _selectedCategory == cat;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8.0),
                            child: ChoiceChip(
                              label: Text(cat),
                              selected: isSelected,
                              onSelected: _isSubmitting
                                  ? null
                                  : (selected) {
                                      if (selected) {
                                        setState(() => _selectedCategory = cat);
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
                    );
                  },
                ),
                const SizedBox(height: 18),

                // Price & Making Time
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Price (PKR)',
                            style: AppTypography.sans(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _priceController,
                            enabled: !_isSubmitting,
                            keyboardType: TextInputType.number,
                            validator: (val) {
                              final digits = (val ?? '')
                                  .replaceAll(RegExp(r'[^0-9]'), '');
                              if (digits.isEmpty) {
                                return 'Enter price';
                              }
                              return null;
                            },
                            decoration: const InputDecoration(
                              hintText: 'e.g. 3200',
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 14,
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
                            'Making time',
                            style: AppTypography.sans(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _timeController,
                            enabled: !_isSubmitting,
                            decoration: const InputDecoration(
                              hintText: 'e.g. 3 days',
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // Hook & Yarn Specs
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Hook size',
                            style: AppTypography.sans(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _hookController,
                            enabled: !_isSubmitting,
                            decoration: const InputDecoration(
                              hintText: 'e.g. 3.5 mm',
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 14,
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
                            'Yarn type',
                            style: AppTypography.sans(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _yarnController,
                            enabled: !_isSubmitting,
                            decoration: const InputDecoration(
                              hintText: 'e.g. Cotton DK',
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // Difficulty
                Text(
                  'Difficulty',
                  style: AppTypography.sans(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: _difficulties.map((diff) {
                    final isSelected = _selectedDifficulty == diff;
                    return ChoiceChip(
                      label: Text(diff),
                      selected: isSelected,
                      onSelected: _isSubmitting
                          ? null
                          : (selected) {
                              if (selected) {
                                setState(() => _selectedDifficulty = diff);
                              }
                            },
                      labelStyle: AppTypography.sans(
                        fontSize: 12,
                        fontWeight:
                            isSelected ? FontWeight.w600 : FontWeight.w500,
                        color: isSelected ? Colors.white : AppColors.textPrimary,
                      ),
                      backgroundColor: AppColors.surface,
                      selectedColor: AppColors.primary,
                      showCheckmark: false,
                    );
                  }).toList(),
                ),
                const SizedBox(height: 18),

                // Pattern Instructions Overview & Individual Steps
                Text(
                  'Pattern Instructions Overview',
                  style: AppTypography.sans(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _instructionsController,
                  enabled: !_isSubmitting,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    hintText: 'Optional crochet notes, gauge, or care tips',
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Pattern Steps (${_stepControllers.length})',
                      style: AppTypography.sans(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _isSubmitting ? null : _addStepField,
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('Add Step'),
                    ),
                  ],
                ),
                if (_isLoadingSteps)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Center(
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.primary,
                      ),
                    ),
                  )
                else
                  ..._stepControllers.asMap().entries.map((entry) {
                    final idx = entry.key;
                    final ctrls = entry.value;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Step ${idx + 1}',
                                style: AppTypography.sans(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.primary,
                                ),
                              ),
                              IconButton(
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                icon: const Icon(
                                  Icons.delete_outline,
                                  size: 16,
                                  color: Color(0xFFD32F2F),
                                ),
                                onPressed: _isSubmitting
                                    ? null
                                    : () => _removeStepField(idx),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: ctrls.instruction,
                            enabled: !_isSubmitting,
                            decoration: const InputDecoration(
                              hintText: 'e.g. Rnd 1: Magic ring, 6 sc. (6)',
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: ctrls.tip,
                            enabled: !_isSubmitting,
                            decoration: const InputDecoration(
                              hintText: 'Optional crafting tip',
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),

                if (_errorMessage != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFEBEE),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFEF9A9A)),
                    ),
                    child: Text(
                      _errorMessage!,
                      style: AppTypography.sans(
                        fontSize: 12,
                        color: const Color(0xFFC62828),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 20),

                // Publish / Update Button
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _isSubmitting ? null : _submit,
                    child: _isSubmitting
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                Colors.white,
                              ),
                            ),
                          )
                        : Text(
                            _isEditing ? 'Update listing' : 'Publish listing',
                          ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
