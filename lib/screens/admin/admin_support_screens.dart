import 'package:flutter/material.dart';

import '../../models/app_models.dart';
import '../../models/marketplace_models.dart';
import '../../models/user_profile.dart';
import '../../services/admin_service.dart';
import '../../theme/app_theme.dart';
import '../../viewmodels/admin_support_viewmodels.dart';
import '../../widgets/crochet_image.dart';
import 'admin_widgets.dart';

/// Search, filters, and list shared by the screens in this file.
class _AdminListScaffold<T> extends StatelessWidget {
  final String title;
  final String searchHint;
  final String emptyText;
  final AdminListViewModel<T> viewModel;
  final Widget Function(T item) buildCard;

  const _AdminListScaffold({
    required this.title,
    required this.searchHint,
    required this.emptyText,
    required this.viewModel,
    required this.buildCard,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: adminAppBar(context, title),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: ListenableBuilder(
            listenable: viewModel,
            builder: (context, _) {
              final items = viewModel.visibleItems;
              return Column(
                children: [
                  AdminSearchField(
                    hint: searchHint,
                    onChanged: viewModel.setQuery,
                  ),
                  const SizedBox(height: 10),
                  AdminFilterChips(
                    filters: viewModel.filters,
                    selected: viewModel.filter,
                    onSelected: viewModel.setFilter,
                  ),
                  const SizedBox(height: 12),
                  if (viewModel.isUpdating) ...[
                    const LinearProgressIndicator(
                      color: AppColors.primary,
                      backgroundColor: AppColors.blush,
                    ),
                    const SizedBox(height: 8),
                  ],
                  Expanded(
                    child: AdminListBody(
                      isLoading: viewModel.isLoading,
                      hasError: viewModel.hasError,
                      itemCount: items.length,
                      emptyText: emptyText,
                      itemBuilder: (_, index) => Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.borderLight),
                        ),
                        child: buildCard(items[index]),
                      ),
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
}

Widget _title(String text) => Text(
  text,
  style: AppTypography.sans(
    fontSize: 14,
    fontWeight: FontWeight.bold,
    color: AppColors.textPrimary,
  ),
);

Widget _body(String text, {Color color = AppColors.textSecondary}) =>
    Text(text, style: AppTypography.sans(fontSize: 12, color: color));

Widget _deleteButton(VoidCallback? onPressed) => IconButton(
  tooltip: 'Delete',
  icon: const Icon(Icons.delete_outline, size: 18, color: adminDanger),
  onPressed: onPressed,
);

/// 5. Review Moderation Screen (Admin)
class AdminReviewsScreen extends StatefulWidget {
  final AdminService? adminService;

  const AdminReviewsScreen({super.key, this.adminService});

  @override
  State<AdminReviewsScreen> createState() => _AdminReviewsScreenState();
}

class _AdminReviewsScreenState extends State<AdminReviewsScreen> {
  late final _viewModel = AdminReviewsViewModel(
    adminService: widget.adminService,
  );

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _delete(ProductReview review) async {
    final confirmed = await confirmAdminAction(
      context,
      title: 'Delete Review',
      message:
          'Permanently delete the review of "${review.productTitle}" by ${review.userName}?',
    );
    if (!confirmed) return;
    final error = await _viewModel.delete(review);
    if (mounted) showAdminResult(context, error, 'Review deleted.');
  }

  @override
  Widget build(BuildContext context) {
    return _AdminListScaffold<ProductReview>(
      title: 'Reviews',
      searchHint: 'Search by product, studio, or customer...',
      emptyText: 'No matching reviews.',
      viewModel: _viewModel,
      buildCard: (review) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _title(review.productTitle),
                _body(
                  '${review.rating.toStringAsFixed(1)} ★ • ${review.userName} • ${review.makerName} • ${review.dateText}',
                ),
                const SizedBox(height: 6),
                _body(review.comment, color: AppColors.textPrimary),
              ],
            ),
          ),
          _deleteButton(_viewModel.isUpdating ? null : () => _delete(review)),
        ],
      ),
    );
  }
}

/// 6. Custom Request Management Screen (Admin)
class AdminRequestsScreen extends StatefulWidget {
  final AdminService? adminService;

  const AdminRequestsScreen({super.key, this.adminService});

  @override
  State<AdminRequestsScreen> createState() => _AdminRequestsScreenState();
}

class _AdminRequestsScreenState extends State<AdminRequestsScreen> {
  late final _viewModel = AdminRequestsViewModel(
    adminService: widget.adminService,
  );

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _assign(CustomOrderRecord request) async {
    final vendor = await showDialog<VendorApplication>(
      context: context,
      builder: (ctx) => SimpleDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Assign to studio'),
        children: [
          if (_viewModel.activeVendors.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 24),
              child: Text('There are no active studios yet.'),
            ),
          for (final v in _viewModel.activeVendors)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, v),
              child: Text('${v.studioName} • ${v.location}'),
            ),
        ],
      ),
    );
    if (vendor == null) return;
    final error = await _viewModel.assign(request, vendor);
    if (mounted) {
      showAdminResult(context, error, 'Assigned to ${vendor.studioName}.');
    }
  }

  Future<void> _setStatus(
    CustomOrderRecord request,
    CustomRequestStatus status,
  ) async {
    final error = await _viewModel.setStatus(request, status);
    if (mounted) showAdminResult(context, error, 'Request updated.');
  }

  Future<void> _delete(CustomOrderRecord request) async {
    final confirmed = await confirmAdminAction(
      context,
      title: 'Delete Request',
      message:
          'Permanently delete "${request.title}" from ${request.customerName}?',
    );
    if (!confirmed) return;
    final error = await _viewModel.delete(request);
    if (mounted) showAdminResult(context, error, 'Request deleted.');
  }

  static String _statusName(CustomRequestStatus status) => switch (status) {
    CustomRequestStatus.reviewing => 'Reviewing',
    CustomRequestStatus.quoteSent => 'Quote Ready',
    CustomRequestStatus.inProgress => 'In Making',
    CustomRequestStatus.completed => 'Completed',
    CustomRequestStatus.declined => 'Declined',
  };

  @override
  Widget build(BuildContext context) {
    return _AdminListScaffold<CustomOrderRecord>(
      title: 'Custom Requests',
      searchHint: 'Search by title, customer, or studio...',
      emptyText: 'No matching custom requests.',
      viewModel: _viewModel,
      buildCard: (request) {
        final busy = _viewModel.isUpdating;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (request.referenceImagePath.isNotEmpty) ...[
                  CrochetImage(
                    imagePath: request.referenceImagePath,
                    width: 50,
                    height: 50,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _title(request.title),
                      _body('${request.customerName} → ${request.makerName}'),
                      _body(
                        request.quotedPrice != null
                            ? 'Quote: Rs ${request.quotedPrice}'
                            : 'Budget: ${request.estimatedBudget}',
                      ),
                    ],
                  ),
                ),
                _deleteButton(busy ? null : () => _delete(request)),
              ],
            ),
            const SizedBox(height: 6),
            _body(request.description, color: AppColors.textPrimary),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton(
                  onPressed: busy ? null : () => _assign(request),
                  child: const Text('Assign studio'),
                ),
                DropdownButton<CustomRequestStatus>(
                  value: request.status,
                  underline: const SizedBox.shrink(),
                  items: [
                    for (final status in CustomRequestStatus.values)
                      DropdownMenuItem(
                        value: status,
                        child: _body(_statusName(status)),
                      ),
                  ],
                  onChanged: busy
                      ? null
                      : (status) {
                          if (status != null && status != request.status) {
                            _setStatus(request, status);
                          }
                        },
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// 7. Support Inbox (Admin)
class AdminTicketsScreen extends StatefulWidget {
  final AdminService? adminService;

  const AdminTicketsScreen({super.key, this.adminService});

  @override
  State<AdminTicketsScreen> createState() => _AdminTicketsScreenState();
}

class _AdminTicketsScreenState extends State<AdminTicketsScreen> {
  late final _viewModel = AdminTicketsViewModel(
    adminService: widget.adminService,
  );

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _reply(SupportTicket ticket) async {
    final values = await showAdminTextDialog(
      context,
      title: 'Reply to ${ticket.email}',
      fields: {'Reply': ticket.adminReply},
      multiline: const {'Reply'},
      action: 'Send Reply',
    );
    if (values == null) return;
    final error = await _viewModel.reply(ticket, values.first);
    if (mounted) showAdminResult(context, error, 'Reply sent.');
  }

  Future<void> _setOpen(SupportTicket ticket, bool open) async {
    final error = await _viewModel.setOpen(ticket, open);
    if (mounted) {
      showAdminResult(
        context,
        error,
        open ? 'Ticket reopened.' : 'Ticket marked as resolved.',
      );
    }
  }

  Future<void> _delete(SupportTicket ticket) async {
    final confirmed = await confirmAdminAction(
      context,
      title: 'Delete Ticket',
      message: 'Permanently delete this message from ${ticket.email}?',
    );
    if (!confirmed) return;
    final error = await _viewModel.delete(ticket);
    if (mounted) showAdminResult(context, error, 'Ticket deleted.');
  }

  @override
  Widget build(BuildContext context) {
    return _AdminListScaffold<SupportTicket>(
      title: 'Support Inbox',
      searchHint: 'Search by email or message...',
      emptyText: 'No matching support messages.',
      viewModel: _viewModel,
      buildCard: (ticket) {
        final busy = _viewModel.isUpdating;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _title(ticket.email),
                      _body(
                        '${ticket.isOpen ? 'Open' : 'Resolved'} • ${ticket.timeAgo}',
                      ),
                    ],
                  ),
                ),
                _deleteButton(busy ? null : () => _delete(ticket)),
              ],
            ),
            const SizedBox(height: 6),
            _body(ticket.message, color: AppColors.textPrimary),
            if (ticket.adminReply.isNotEmpty) ...[
              const SizedBox(height: 6),
              _body('Reply: ${ticket.adminReply}', color: AppColors.sageDark),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              children: [
                ElevatedButton(
                  onPressed: busy ? null : () => _reply(ticket),
                  child: Text(
                    ticket.adminReply.isEmpty ? 'Reply' : 'Edit reply',
                  ),
                ),
                OutlinedButton(
                  onPressed: busy
                      ? null
                      : () => _setOpen(ticket, !ticket.isOpen),
                  child: Text(ticket.isOpen ? 'Mark resolved' : 'Reopen'),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// 8. Announcement Screen (Admin)
class AdminAnnouncementScreen extends StatefulWidget {
  final AdminService? adminService;

  const AdminAnnouncementScreen({super.key, this.adminService});

  @override
  State<AdminAnnouncementScreen> createState() =>
      _AdminAnnouncementScreenState();
}

class _AdminAnnouncementScreenState extends State<AdminAnnouncementScreen> {
  final _titleController = TextEditingController();
  final _messageController = TextEditingController();
  late final _viewModel = AdminAnnouncementViewModel(
    adminService: widget.adminService,
  );

  @override
  void dispose() {
    _titleController.dispose();
    _messageController.dispose();
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final result = await _viewModel.send(
      _titleController.text,
      _messageController.text,
    );
    if (!mounted) return;
    if (result.error == null) {
      _titleController.clear();
      _messageController.clear();
    }
    showAdminResult(
      context,
      result.error,
      'Announcement sent to ${result.sent} ${result.sent == 1 ? 'person' : 'people'}.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: adminAppBar(context, 'Announcement'),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _viewModel,
          builder: (context, _) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _body('Appears in the notifications of everyone you choose.'),
                const SizedBox(height: 14),
                AdminFilterChips(
                  filters: AdminAnnouncementViewModel.audiences.keys.toList(),
                  selected: _viewModel.audience,
                  onSelected: _viewModel.setAudience,
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _titleController,
                  decoration: const InputDecoration(labelText: 'Title'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _messageController,
                  maxLines: 5,
                  decoration: const InputDecoration(labelText: 'Message'),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: _viewModel.isSending ? null : _send,
                    icon: const Icon(Icons.campaign_outlined, size: 18),
                    label: Text(
                      _viewModel.isSending ? 'Sending...' : 'Send Announcement',
                    ),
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
