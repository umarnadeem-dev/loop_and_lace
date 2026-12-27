import 'package:flutter/material.dart';

import '../../models/user_profile.dart';
import '../../services/user_profile_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/local_image_gallery.dart';
import '../../viewmodels/vendor_viewmodels.dart';
import '../../widgets/profile_avatar.dart';
import '../../widgets/single_image_picker_sheet.dart';

/// Lets a vendor edit the storefront customers see.
class StudioProfileScreen extends StatefulWidget {
  final VendorApplication studio;
  final UserProfileService? userProfileService;

  const StudioProfileScreen({
    super.key,
    required this.studio,
    this.userProfileService,
  });

  @override
  State<StudioProfileScreen> createState() => _StudioProfileScreenState();
}

class _StudioProfileScreenState extends State<StudioProfileScreen> {
  late final _nameController = TextEditingController(
    text: widget.studio.studioName,
  );
  late final _bioController = TextEditingController(text: widget.studio.bio);
  late final _locationController = TextEditingController(
    text: widget.studio.location,
  );
  late final _viewModel = StudioProfileViewModel(
    studio: widget.studio,
    userProfileService: widget.userProfileService,
  );

  @override
  void dispose() {
    _nameController.dispose();
    _bioController.dispose();
    _locationController.dispose();
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _changePhoto() async {
    final image = await showSingleImagePicker(
      context,
      title: 'Studio photo',
      galleryOptions: LocalImageGallery.vendorImages,
    );
    if (image != null && mounted) _viewModel.setImage(image);
  }

  Future<void> _save() async {
    final error = await _viewModel.save(
      studioName: _nameController.text,
      bio: _bioController.text,
      location: _locationController.text,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(error ?? 'Studio profile saved.'),
        backgroundColor: error == null
            ? AppColors.sage
            : const Color(0xFFD32F2F),
      ),
    );
    if (error == null) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.background,
          elevation: 0,
          title: Text(
            'Studio Profile',
            style: AppTypography.serif(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                GestureDetector(
                  onTap: _viewModel.isSaving ? null : _changePhoto,
                  child: ProfileAvatar(
                    name: _nameController.text,
                    imagePath: _viewModel.imagePath,
                    size: 86,
                  ),
                ),
                TextButton(
                  onPressed: _viewModel.isSaving ? null : _changePhoto,
                  child: const Text('Change photo'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _nameController,
                  decoration: const InputDecoration(labelText: 'Studio name'),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _locationController,
                  decoration: const InputDecoration(labelText: 'City'),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _bioController,
                  maxLines: 4,
                  decoration: const InputDecoration(labelText: 'About'),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _viewModel.isSaving ? null : _save,
                    child: Text(_viewModel.isSaving ? 'Saving...' : 'Save Studio'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
