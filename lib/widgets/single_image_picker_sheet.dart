import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/local_image_gallery.dart';
import '../viewmodels/photo_picker_viewmodel.dart';
import 'crochet_image.dart';

/// Lets the user upload one photo from their device or choose a bundled one.
/// Returns the image string to store, or null when the sheet is closed.
Future<String?> showSingleImagePicker(
  BuildContext context, {
  required String title,
  List<LocalAssetOption>? galleryOptions,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _SingleImagePickerSheet(
      title: title,
      options: galleryOptions ?? LocalImageGallery.allOptions,
    ),
  );
}

class _SingleImagePickerSheet extends StatefulWidget {
  final String title;
  final List<LocalAssetOption> options;

  const _SingleImagePickerSheet({required this.title, required this.options});

  @override
  State<_SingleImagePickerSheet> createState() =>
      _SingleImagePickerSheetState();
}

class _SingleImagePickerSheetState extends State<_SingleImagePickerSheet> {
  final _viewModel = PhotoPickerViewModel();

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _upload() async {
    final image = await _viewModel.upload();
    if (image != null && mounted) Navigator.pop(context, image);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.title,
                style: AppTypography.serif(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton.icon(
                  onPressed: _viewModel.isUploading ? null : _upload,
                  icon: _viewModel.isUploading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.upload_file_outlined, size: 18),
                  label: const Text('Upload from this device'),
                ),
              ),
              if (_viewModel.errorMessage != null) ...[
                const SizedBox(height: 8),
                Text(
                  _viewModel.errorMessage!,
                  style: AppTypography.sans(
                    fontSize: 12,
                    color: const Color(0xFFD32F2F),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Text(
                'Or choose from the gallery',
                style: AppTypography.sans(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 240,
                child: GridView.builder(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 130,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: 0.9,
                  ),
                  itemCount: widget.options.length,
                  itemBuilder: (context, index) {
                    final option = widget.options[index];
                    return GestureDetector(
                      onTap: () => Navigator.pop(context, option.assetPath),
                      child: Column(
                        children: [
                          Expanded(
                            child: CrochetImage(
                              imagePath: option.assetPath,
                              width: double.infinity,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            option.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.sans(
                              fontSize: 10,
                              color: AppColors.textPrimary,
                            ),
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
      ),
    );
  }
}
