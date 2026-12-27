import 'package:flutter/material.dart';

import '../../models/user_profile.dart';
import '../../services/admin_service.dart';
import '../../theme/app_theme.dart';
import '../../viewmodels/admin_viewmodels.dart';
import '../../widgets/profile_avatar.dart';
import 'admin_widgets.dart';

class VendorManagementScreen extends StatefulWidget {
  final VoidCallback onNotificationTap;
  final AdminService? adminService;

  const VendorManagementScreen({
    super.key,
    required this.onNotificationTap,
    this.adminService,
  });

  @override
  State<VendorManagementScreen> createState() => _VendorManagementScreenState();
}

class _VendorManagementScreenState extends State<VendorManagementScreen> {
  final TextEditingController _searchController = TextEditingController();
  late final VendorManagementViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = VendorManagementViewModel(adminService: widget.adminService);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _approve(VendorApplication vendor) async {
    final error = await _viewModel.approveVendor(vendor);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error ?? '${vendor.studioName} approved as Active vendor!',
        ),
        backgroundColor:
            error == null ? AppColors.sage : const Color(0xFFD32F2F),
      ),
    );
  }

  Future<void> _edit(VendorApplication vendor) async {
    final values = await showAdminTextDialog(
      context,
      title: 'Edit Studio',
      fields: {
        'Studio name': vendor.studioName,
        'City': vendor.location,
        'About': vendor.bio,
      },
      multiline: const {'About'},
    );
    if (values == null) return;
    final error = await _viewModel.updateVendor(
      vendor,
      studioName: values[0],
      location: values[1],
      bio: values[2],
    );
    if (mounted) showAdminResult(context, error, 'Studio updated.');
  }

  Future<void> _delete(VendorApplication vendor) async {
    final confirmed = await confirmAdminAction(
      context,
      title: 'Delete Studio',
      message:
          'Delete "${vendor.studioName}"? Its owner becomes a customer again and its listings are taken off sale.',
    );
    if (!confirmed) return;
    final error = await _viewModel.deleteVendor(vendor);
    if (mounted) showAdminResult(context, error, 'Studio deleted.');
  }

  Future<void> _suspend(VendorApplication vendor) async {
    final error = await _viewModel.suspendVendor(vendor);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error ?? '${vendor.studioName} set to Suspended.',
        ),
        backgroundColor:
            error == null ? AppColors.primary : const Color(0xFFD32F2F),
      ),
    );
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
              final activeCount = _viewModel.activeCount;
              final pendingCount = _viewModel.pendingCount;
              final filtered = _viewModel.filteredVendors;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          if (Navigator.canPop(context)) ...[
                            IconButton(
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              icon: const Icon(
                                Icons.arrow_back_ios_new,
                                size: 18,
                              ),
                              onPressed: () => Navigator.pop(context),
                            ),
                            const SizedBox(width: 10),
                          ],
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '$activeCount active • $pendingCount pending',
                                style: AppTypography.sans(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Vendors',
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
                    controller: _searchController,
                    onChanged: _viewModel.setSearchQuery,
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: 'Search vendors by studio or city...',
                      prefixIcon: const Icon(
                        Icons.search,
                        size: 20,
                        color: AppColors.textMuted,
                      ),
                      filled: true,
                      fillColor: AppColors.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: VendorManagementViewModel.filters.map((filter) {
                        final isSelected = _viewModel.selectedFilter == filter;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8.0),
                          child: ChoiceChip(
                            label: Text(filter),
                            selected: isSelected,
                            onSelected: (selected) {
                              if (selected) _viewModel.setFilter(filter);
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
                  ),
                  const SizedBox(height: 12),

                  if (_viewModel.isUpdating) ...[
                    const LinearProgressIndicator(
                      color: AppColors.primary,
                      backgroundColor: AppColors.blush,
                    ),
                    const SizedBox(height: 10),
                  ],

                  Expanded(
                    child: Builder(
                      builder: (context) {
                        if (_viewModel.isLoading) {
                          return const Center(
                            child: CircularProgressIndicator(
                              color: AppColors.primary,
                            ),
                          );
                        }
                        if (_viewModel.hasError) {
                          return Center(
                            child: Text(
                              'Unable to load vendor applications right now.',
                              style: AppTypography.sans(
                                fontSize: 13,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          );
                        }
                        if (filtered.isEmpty) {
                          return Center(
                            child: Text(
                              'No vendors match your filter.',
                              style: AppTypography.sans(
                                fontSize: 13,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          );
                        }

                        return ListView.separated(
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) =>
                              _buildVendorListItem(filtered[index]),
                        );
                      },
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

  Widget _buildVendorListItem(VendorApplication vendor) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Row(
        children: [
          ProfileAvatar(name: vendor.studioName, imagePath: vendor.imagePath),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  vendor.studioName,
                  style: AppTypography.sans(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  vendor.isPending
                      ? 'Pending request • ${vendor.location}'
                      : '${vendor.location} • ${vendor.bio}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.sans(
                    fontSize: 11,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (vendor.isActive)
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.statusActive,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'Active',
                    style: AppTypography.sans(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppColors.statusActiveText,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Suspend',
                  icon: const Icon(
                    Icons.block,
                    size: 16,
                    color: Color(0xFFD32F2F),
                  ),
                  onPressed:
                      _viewModel.isUpdating ? null : () => _suspend(vendor),
                ),
              ],
            )
          else if (vendor.isPending)
            Row(
              children: [
                GestureDetector(
                  onTap:
                      _viewModel.isUpdating ? null : () => _suspend(vendor),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceWarm,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.borderLight),
                    ),
                    child: const Icon(
                      Icons.close,
                      size: 14,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap:
                      _viewModel.isUpdating ? null : () => _approve(vendor),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: AppColors.sage,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.check,
                      size: 14,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            )
          else
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'Suspended',
                    style: AppTypography.sans(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey.shade700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Approve / Reactivate',
                  icon: const Icon(
                    Icons.check_circle_outline,
                    size: 18,
                    color: AppColors.sage,
                  ),
                  onPressed:
                      _viewModel.isUpdating ? null : () => _approve(vendor),
                ),
              ],
            ),
          PopupMenuButton<String>(
            tooltip: 'Manage studio',
            enabled: !_viewModel.isUpdating,
            icon: const Icon(Icons.more_vert, size: 18),
            onSelected: (action) =>
                action == 'edit' ? _edit(vendor) : _delete(vendor),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('Edit studio')),
              PopupMenuItem(value: 'delete', child: Text('Delete studio')),
            ],
          ),
        ],
      ),
    );
  }
}
