import 'package:flutter/material.dart';

import '../services/user_profile_service.dart';
import '../theme/app_theme.dart';
import '../viewmodels/vendor_viewmodels.dart';

/// Modal bottom sheet allowing a Customer to submit a Vendor application
/// (stored at `vendors/{uid}` with `status: 'Pending'` for admin approval).
class VendorApplicationSheet extends StatefulWidget {
  final String uid;
  final String initialName;
  final String initialCity;
  final UserProfileService userProfileService;

  const VendorApplicationSheet({
    super.key,
    required this.uid,
    required this.initialName,
    required this.initialCity,
    required this.userProfileService,
  });

  @override
  State<VendorApplicationSheet> createState() => _VendorApplicationSheetState();
}

class _VendorApplicationSheetState extends State<VendorApplicationSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _studioController;
  late final TextEditingController _bioController;
  late final TextEditingController _locationController;
  late final VendorApplicationViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = VendorApplicationViewModel(
      uid: widget.uid,
      userProfileService: widget.userProfileService,
    );
    _studioController = TextEditingController(text: widget.initialName);
    _bioController = TextEditingController();
    _locationController = TextEditingController(text: widget.initialCity);
  }

  @override
  void dispose() {
    _studioController.dispose();
    _bioController.dispose();
    _locationController.dispose();
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final submitted = await _viewModel.submit(
      studioName: _studioController.text,
      bio: _bioController.text,
      location: _locationController.text,
    );
    if (submitted && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Apply to Become a Vendor',
                      style: AppTypography.serif(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 20),
                      onPressed:
                          _viewModel.isSubmitting ? null : () => Navigator.pop(context),
                    ),
                  ],
                ),
                Text(
                  'Submit your studio details. An administrator will review and approve your vendor access.',
                  style: AppTypography.sans(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 16),

                Text(
                  'Studio / Shop Name',
                  style: AppTypography.sans(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _studioController,
                  enabled: !_viewModel.isSubmitting,
                  validator: (val) => (val == null || val.trim().length < 2)
                      ? 'Enter a studio name (at least 2 characters)'
                      : null,
                  decoration: const InputDecoration(
                    hintText: 'e.g. Sage Studio',
                  ),
                ),
                const SizedBox(height: 14),

                Text(
                  'Craft Bio',
                  style: AppTypography.sans(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _bioController,
                  enabled: !_viewModel.isSubmitting,
                  maxLines: 2,
                  validator: (val) => (val == null || val.trim().length < 5)
                      ? 'Tell customers briefly what you craft'
                      : null,
                  decoration: const InputDecoration(
                    hintText: 'e.g. Handmade amigurumi & cozy cardigans',
                  ),
                ),
                const SizedBox(height: 14),

                Text(
                  'City / Location',
                  style: AppTypography.sans(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _locationController,
                  enabled: !_viewModel.isSubmitting,
                  validator: (val) => (val == null || val.trim().isEmpty)
                      ? 'Enter your city or studio location'
                      : null,
                  decoration: const InputDecoration(
                    hintText: 'e.g. Gulberg III, Lahore',
                  ),
                ),
                if (_viewModel.errorMessage != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _viewModel.errorMessage!,
                    style: AppTypography.sans(
                      fontSize: 12,
                      color: AppColors.statusPendingText,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
                const SizedBox(height: 20),

                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _viewModel.isSubmitting ? null : _submit,
                    child: _viewModel.isSubmitting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              valueColor:
                                  AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          )
                        : const Text('Submit Application'),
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
