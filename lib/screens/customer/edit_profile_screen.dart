import 'dart:async';

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../viewmodels/customer_account_viewmodels.dart';
import '../../widgets/profile_avatar.dart';
import '../../widgets/single_image_picker_sheet.dart';

class EditProfileScreen extends StatefulWidget {
  final String initialName;
  final String initialBio;
  final String initialCity;
  final String initialPhone;
  final String initialSkillLevel;
  final String initialFavoriteCategory;
  final String? initialPhotoUrl;
  final VoidCallback onBack;
  final FutureOr<void> Function(
    String name,
    String bio,
    String city,
    String phone,
    String skillLevel,
    String favoriteCategory,
    String? newPhotoUrl,
  ) onSave;

  const EditProfileScreen({
    super.key,
    this.initialName = '',
    this.initialBio = 'Crochet lover',
    this.initialCity = 'Lahore',
    this.initialPhone = '',
    this.initialSkillLevel = 'Beginner',
    this.initialFavoriteCategory = 'Amigurumi',
    this.initialPhotoUrl,
    required this.onBack,
    required this.onSave,
  });

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late TextEditingController _nameController;
  late TextEditingController _bioController;
  late TextEditingController _phoneController;
  late final EditProfileViewModel _viewModel;

  /// Photo chosen on this screen; null keeps the saved one.
  String? _newPhoto;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    _bioController = TextEditingController(text: widget.initialBio);
    _phoneController = TextEditingController(text: widget.initialPhone);
    _viewModel = EditProfileViewModel(
      initialCity: widget.initialCity,
      initialSkillLevel: widget.initialSkillLevel,
      initialFavoriteCategory: widget.initialFavoriteCategory,
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _bioController.dispose();
    _phoneController.dispose();
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _changePhoto() async {
    final photo = await showSingleImagePicker(
      context,
      title: 'Profile photo',
    );
    if (photo != null && mounted) setState(() => _newPhoto = photo);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 18, color: AppColors.textPrimary),
          onPressed: widget.onBack,
        ),
        title: Text(
          'Edit Profile',
          style: AppTypography.serif(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
        centerTitle: false,
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _viewModel,
          builder: (context, _) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
              // Avatar circle with camera edit badge
              Semantics(
                button: true,
                label: 'Change profile photo',
                child: GestureDetector(
                  onTap: _viewModel.isSaving ? null : _changePhoto,
                  child: Stack(
                    children: [
                      ProfileAvatar(
                        name: _nameController.text,
                        imagePath: _newPhoto ?? widget.initialPhotoUrl,
                        size: 86,
                      ),
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: const BoxDecoration(
                            color: AppColors.primary,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.camera_alt,
                            color: Colors.white,
                            size: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Inputs
              _buildFieldCard(
                label: 'Full Name',
                controller: _nameController,
                hint: 'Your name',
              ),
              const SizedBox(height: 14),

              _buildFieldCard(
                label: 'Bio / Craft Status',
                controller: _bioController,
                hint: 'e.g. Crochet lover • Lahore',
                maxLines: 2,
              ),
              const SizedBox(height: 14),

              _buildFieldCard(
                label: 'Phone Number',
                controller: _phoneController,
                hint: '+92 300 0000000',
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 14),

              // City Dropdown Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'City',
                      style: AppTypography.sans(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 4),
                    DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _viewModel.selectedCity,
                        isExpanded: true,
                        items: _viewModel.cities.map((c) {
                          return DropdownMenuItem(
                            value: c,
                            child: Text(c, style: AppTypography.sans(fontSize: 13, color: AppColors.textPrimary)),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) _viewModel.selectCity(val);
                        },
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Crochet Skill Level
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Your Crochet Skill Level',
                  style: AppTypography.serif(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                runSpacing: 8,
                children: EditProfileViewModel.skills.map((skill) {
                  final isSel = _viewModel.skillLevel == skill;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8.0),
                    child: ChoiceChip(
                      label: Text(skill),
                      selected: isSel,
                      onSelected: (val) {
                        if (val) _viewModel.selectSkill(skill);
                      },
                      backgroundColor: AppColors.surface,
                      selectedColor: AppColors.primary,
                      labelStyle: AppTypography.sans(
                        fontSize: 11,
                        fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                        color: isSel ? Colors.white : AppColors.textPrimary,
                      ),
                      showCheckmark: false,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),

              // Favorite Category
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Favorite Projects',
                  style: AppTypography.serif(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                runSpacing: 8,
                children: EditProfileViewModel.categories.map((cat) {
                  final isSel = _viewModel.favoriteCategory == cat;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8.0),
                    child: ChoiceChip(
                      label: Text(cat),
                      selected: isSel,
                      onSelected: (val) {
                        if (val) _viewModel.selectCategory(cat);
                      },
                      backgroundColor: AppColors.surface,
                      selectedColor: AppColors.sage,
                      labelStyle: AppTypography.sans(
                        fontSize: 11,
                        fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                        color: isSel ? Colors.white : AppColors.textPrimary,
                      ),
                      showCheckmark: false,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 28),

              // Save Button
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _viewModel.isSaving
                      ? null
                      : () async {
                          final trimmedName = _nameController.text.trim();
                          if (trimmedName.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Please enter your full name.'),
                                backgroundColor: Color(0xFFD32F2F),
                              ),
                            );
                            return;
                          }
                          final err = await _viewModel.saveProfile(() async {
                            await widget.onSave(
                              trimmedName,
                              _bioController.text.trim(),
                              _viewModel.selectedCity,
                              _phoneController.text.trim(),
                              _viewModel.skillLevel,
                              _viewModel.favoriteCategory,
                              _newPhoto,
                            );
                          });
                          if (!context.mounted) return;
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
                              content: Text('Profile updated successfully! ✿'),
                              backgroundColor: AppColors.primary,
                            ),
                          );
                          widget.onBack();
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: _viewModel.isSaving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            valueColor:
                                AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : Text(
                          'Save Changes',
                          style: AppTypography.sans(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildFieldCard({
    required String label,
    required TextEditingController controller,
    required String hint,
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppTypography.sans(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.textSecondary),
          ),
          TextField(
            controller: controller,
            maxLines: maxLines,
            keyboardType: keyboardType,
            style: AppTypography.sans(fontSize: 13, color: AppColors.textPrimary),
            decoration: InputDecoration(
              isDense: true,
              hintText: hint,
              hintStyle: AppTypography.sans(fontSize: 12, color: AppColors.textMuted),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(vertical: 6),
            ),
          ),
        ],
      ),
    );
  }
}

