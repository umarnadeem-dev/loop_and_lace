import 'package:flutter/material.dart';

import '../../models/marketplace_models.dart';
import '../../services/auth_service.dart';
import '../../services/engagement_service.dart';
import '../../theme/app_theme.dart';
import '../../viewmodels/customer_account_viewmodels.dart';

class NotificationsScreen extends StatefulWidget {
  final String? uid;
  final VoidCallback onBack;
  final EngagementService? engagementService;

  const NotificationsScreen({
    super.key,
    this.uid,
    required this.onBack,
    this.engagementService,
  });

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late final NotificationsViewModel _viewModel;

  String get _resolvedUid => widget.uid?.trim().isNotEmpty == true
      ? widget.uid!.trim()
      : (AuthService.instance.currentUser?.uid ?? '');

  @override
  void initState() {
    super.initState();
    _viewModel = NotificationsViewModel(
      uid: _resolvedUid,
      engagementService: widget.engagementService,
    );
  }

  @override
  void didUpdateWidget(covariant NotificationsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _viewModel.updateUid(_resolvedUid);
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
              final all = _viewModel.notifications;
              final now = DateTime.now();
              final todayList = all.where((n) {
                if (n.createdAt == null) return true;
                return now.difference(n.createdAt!).inHours < 24;
              }).toList();
              final earlierList = all.where((n) {
                if (n.createdAt == null) return false;
                return now.difference(n.createdAt!).inHours >= 24;
              }).toList();

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          IconButton(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            icon: const Icon(Icons.arrow_back_ios_new, size: 18),
                            onPressed: widget.onBack,
                          ),
                          const SizedBox(width: 12),
                          Text(
                            'Notifications',
                            style: AppTypography.serif(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                      TextButton(
                        onPressed: _viewModel.markAllRead,
                        child: Text(
                          'Mark all read',
                          style: AppTypography.sans(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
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
                                  'Unable to load notifications right now.',
                                  style: AppTypography.sans(
                                    fontSize: 13,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              )
                            : all.isEmpty
                                ? Center(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.notifications_none_outlined,
                                          size: 46,
                                          color: AppColors.textMuted,
                                        ),
                                        const SizedBox(height: 10),
                                        Text(
                                          'No notifications yet',
                                          style: AppTypography.serif(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Order updates, custom quotes, and vendor alerts will appear here.',
                                          textAlign: TextAlign.center,
                                          style: AppTypography.sans(
                                            fontSize: 12,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                : ListView(
                                    children: [
                                      if (todayList.isNotEmpty) ...[
                                        Text(
                                          'Today',
                                          style: AppTypography.sans(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.textMuted,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        ...todayList.map(_buildNotificationCard),
                                        const SizedBox(height: 20),
                                      ],
                                      if (earlierList.isNotEmpty) ...[
                                        Text(
                                          'Earlier',
                                          style: AppTypography.sans(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.textMuted,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        ...earlierList
                                            .map(_buildNotificationCard),
                                      ],
                                    ],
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

  Widget _buildNotificationCard(AppNotificationRecord item) {
    IconData iconData = Icons.card_giftcard;
    Color iconColor = AppColors.primary;
    if (item.type == 'promo') {
      iconData = Icons.local_offer_outlined;
      iconColor = AppColors.sage;
    } else if (item.type == 'custom') {
      iconData = Icons.auto_awesome;
      iconColor = const Color(0xFFD47A22);
    } else if (item.type == 'vendor') {
      iconData = Icons.storefront_outlined;
      iconColor = AppColors.sage;
    }

    return GestureDetector(
      onTap: () {
        if (!item.isRead) {
          _viewModel.markRead(item.id);
        }
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.borderLight),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(iconData, size: 18, color: iconColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          item.title,
                          style: AppTypography.sans(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      if (!item.isRead)
                        Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                            color: AppColors.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.subtitle,
                    style: AppTypography.sans(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.timeAgo,
                    style: AppTypography.sans(
                      fontSize: 11,
                      color: AppColors.textMuted,
                    ),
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
