import 'package:flutter/material.dart';

import '../../models/user_profile.dart';
import '../../services/admin_service.dart';
import '../../theme/app_theme.dart';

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
  String _selectedFilter = 'All';
  final List<String> _filters = ['All', 'Active', 'Pending', 'Suspended'];
  final TextEditingController _searchController = TextEditingController();
  late Stream<List<VendorApplication>> _vendorsStream;
  bool _isUpdating = false;

  AdminService get _service => widget.adminService ?? AdminService.instance;

  @override
  void initState() {
    super.initState();
    _vendorsStream = _service.watchVendors();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _approve(VendorApplication vendor) async {
    setState(() => _isUpdating = true);
    try {
      await _service.approveVendor(vendor);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${vendor.studioName} approved as Active vendor!'),
          backgroundColor: AppColors.sage,
        ),
      );
    } on AdminException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: const Color(0xFFD32F2F),
        ),
      );
    } finally {
      if (mounted) setState(() => _isUpdating = false);
    }
  }

  Future<void> _suspend(VendorApplication vendor) async {
    setState(() => _isUpdating = true);
    try {
      await _service.suspendOrRejectVendor(vendor);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${vendor.studioName} set to Suspended.'),
          backgroundColor: AppColors.primary,
        ),
      );
    } on AdminException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: const Color(0xFFD32F2F),
        ),
      );
    } finally {
      if (mounted) setState(() => _isUpdating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchController.text.trim().toLowerCase();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
          child: StreamBuilder<List<VendorApplication>>(
            stream: _vendorsStream,
            builder: (context, snapshot) {
              final allVendors = snapshot.data ?? const <VendorApplication>[];
              final activeCount = allVendors.where((v) => v.isActive).length;
              final pendingCount = allVendors.where((v) => v.isPending).length;

              final filtered = allVendors.where((v) {
                final matchesFilter = _selectedFilter == 'All' ||
                    v.status.toLowerCase() == _selectedFilter.toLowerCase();
                final matchesSearch = query.isEmpty ||
                    v.studioName.toLowerCase().contains(query) ||
                    v.location.toLowerCase().contains(query);
                return matchesFilter && matchesSearch;
              }).toList();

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
                    onChanged: (_) => setState(() {}),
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
                      children: _filters.map((filter) {
                        final isSelected = _selectedFilter == filter;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8.0),
                          child: ChoiceChip(
                            label: Text(filter),
                            selected: isSelected,
                            onSelected: (selected) {
                              if (selected) {
                                setState(() {
                                  _selectedFilter = filter;
                                });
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
                  ),
                  const SizedBox(height: 12),

                  if (_isUpdating) ...[
                    const LinearProgressIndicator(
                      color: AppColors.primary,
                      backgroundColor: AppColors.blush,
                    ),
                    const SizedBox(height: 10),
                  ],

                  Expanded(
                    child: Builder(
                      builder: (context) {
                        if (snapshot.connectionState ==
                                ConnectionState.waiting &&
                            !snapshot.hasData) {
                          return const Center(
                            child: CircularProgressIndicator(
                              color: AppColors.primary,
                            ),
                          );
                        }
                        if (snapshot.hasError) {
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
    final letter = vendor.studioName.isNotEmpty
        ? vendor.studioName[0].toUpperCase()
        : 'S';
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.blush,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: Text(
                letter,
                style: AppTypography.sans(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
              ),
            ),
          ),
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
                  onPressed: _isUpdating ? null : () => _suspend(vendor),
                ),
              ],
            )
          else if (vendor.isPending)
            Row(
              children: [
                GestureDetector(
                  onTap: _isUpdating ? null : () => _suspend(vendor),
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
                  onTap: _isUpdating ? null : () => _approve(vendor),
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
                  onPressed: _isUpdating ? null : () => _approve(vendor),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
