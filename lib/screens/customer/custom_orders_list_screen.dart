import 'package:flutter/material.dart';

import '../../models/app_models.dart';
import '../../models/marketplace_models.dart';
import '../../services/auth_service.dart';
import '../../services/engagement_service.dart';
import '../../theme/app_theme.dart';
import '../../viewmodels/customer_account_viewmodels.dart';
import '../../widgets/crochet_image.dart';

class CustomOrdersListScreen extends StatefulWidget {
  final String? uid;
  final bool isVendorView;
  final String? studioName;
  final VoidCallback onBack;
  final VoidCallback onNewCustomOrderTap;
  final EngagementService? engagementService;

  const CustomOrdersListScreen({
    super.key,
    this.uid,
    this.isVendorView = false,
    this.studioName,
    required this.onBack,
    required this.onNewCustomOrderTap,
    this.engagementService,
  });

  @override
  State<CustomOrdersListScreen> createState() => _CustomOrdersListScreenState();
}

class _CustomOrdersListScreenState extends State<CustomOrdersListScreen> {
  late final CustomOrdersListViewModel _viewModel;

  EngagementService get _service =>
      widget.engagementService ?? EngagementService.instance;
  String get _resolvedUid => widget.uid?.trim().isNotEmpty == true
      ? widget.uid!.trim()
      : (AuthService.instance.currentUser?.uid ?? '');

  @override
  void initState() {
    super.initState();
    _viewModel = CustomOrdersListViewModel(
      uid: _resolvedUid,
      isVendorView: widget.isVendorView,
      studioName: widget.studioName,
      engagementService: _service,
    );
  }

  @override
  void didUpdateWidget(covariant CustomOrdersListScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uid != widget.uid ||
        oldWidget.isVendorView != widget.isVendorView ||
        oldWidget.studioName != widget.studioName ||
        oldWidget.engagementService != widget.engagementService) {
      _viewModel.updateScope(
        uid: _resolvedUid,
        isVendorView: widget.isVendorView,
        studioName: widget.studioName,
      );
    }
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _sendQuoteDialog(CustomOrderRecord req) async {
    final quoted = await showDialog<int>(
      context: context,
      builder: (dialogCtx) => _QuotePriceDialog(
        estimatedBudget: req.estimatedBudget,
      ),
    );

    if (quoted == null || !mounted) return;
    final err = await _viewModel.sendQuote(req, quoted);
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
      SnackBar(
        content: Text('Quote of Rs $quoted sent to ${req.customerName}!'),
        backgroundColor: AppColors.sage,
      ),
    );
  }

  Future<void> _acceptQuote(CustomOrderRecord req) async {
    final err = await _viewModel.acceptQuote(req);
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
      SnackBar(
        content: Text(
          'Quote accepted! ${req.makerName} has commenced crafting your piece.',
        ),
        backgroundColor: AppColors.sage,
      ),
    );
  }

  Future<void> _cancelRequest(CustomOrderRecord req) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Cancel Request'),
        content: Text('Cancel your request for "${req.title}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep it'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cancel request'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await _updateStatus(req, CustomRequestStatus.declined);
    }
  }

  Future<void> _updateStatus(
    CustomOrderRecord req,
    CustomRequestStatus status,
  ) async {
    final err = await _viewModel.updateStatus(req, status);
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
        content: Text('Custom order status updated!'),
        backgroundColor: AppColors.sage,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new,
            size: 18,
            color: AppColors.textPrimary,
          ),
          onPressed: widget.onBack,
        ),
        title: Text(
          widget.isVendorView
              ? 'Custom Request Queue'
              : 'Custom Orders & Quotes',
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
            final requests = _viewModel.requests;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.blush.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: AppColors.primaryLight.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.auto_awesome,
                          color: AppColors.primary,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            widget.isVendorView
                                ? 'Review bespoke customer requests, send tailored PKR quotes, and update crafting progress.'
                                : 'Artisans will review your size & yarn requests and send a customized quote.',
                            style: AppTypography.sans(
                              fontSize: 12,
                              color: AppColors.primaryDark,
                              height: 1.3,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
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
                              'Unable to load custom order requests right now.',
                              style: AppTypography.sans(
                                fontSize: 13,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          );
                        }
                        if (requests.isEmpty) {
                          return Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.design_services_outlined,
                                  size: 48,
                                  color: AppColors.textMuted,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'No custom requests yet',
                                  style: AppTypography.serif(
                                    fontSize: 16,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  widget.isVendorView
                                      ? 'New customer custom requests will appear here.'
                                      : 'Describe your dream crochet piece to our makers!',
                                  style: AppTypography.sans(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }

                        return ListView.builder(
                          itemCount: requests.length,
                          itemBuilder: (context, index) =>
                              _buildCustomRequestCard(requests[index]),
                        );
                      },
                    ),
                  ),
                  if (!widget.isVendorView) ...[
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton.icon(
                        onPressed: widget.onNewCustomOrderTap,
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Start New Custom Order'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildCustomRequestCard(CustomOrderRecord req) {
    Color statusBg = AppColors.statusPending;
    Color statusTextColor = AppColors.statusPendingText;
    if (req.status == CustomRequestStatus.quoteSent) {
      statusBg = const Color(0xFFFFF4DE);
      statusTextColor = const Color(0xFFB5701B);
    } else if (req.status == CustomRequestStatus.inProgress) {
      statusBg = AppColors.statusMaking;
      statusTextColor = AppColors.statusMakingText;
    } else if (req.status == CustomRequestStatus.completed) {
      statusBg = AppColors.statusActive;
      statusTextColor = AppColors.statusActiveText;
    } else if (req.status == CustomRequestStatus.declined) {
      statusBg = const Color(0xFFFFEBEE);
      statusTextColor = const Color(0xFFC62828);
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.borderLight),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                widget.isVendorView
                    ? 'From ${req.customerName}'
                    : 'Request #${req.id.substring(0, req.id.length >= 6 ? 6 : req.id.length).toUpperCase()}',
                style: AppTypography.sans(
                  fontSize: 11,
                  color: AppColors.textMuted,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  req.statusLabel,
                  style: AppTypography.sans(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: statusTextColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (req.referenceImagePath.isNotEmpty) ...[
                CrochetImage(
                  imagePath: req.referenceImagePath,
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
                    Text(
                      req.title,
                      style: AppTypography.serif(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      req.description,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.sans(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _buildSpecTag('Category', req.category),
              _buildSpecTag('Color', req.colorName),
              _buildSpecTag('Size', req.size),
              _buildSpecTag('Maker', req.makerName),
              if (req.requestedDeadline.isNotEmpty)
                _buildSpecTag('Due', req.requestedDeadline),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: AppColors.borderLight),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    req.quotedPrice != null ? 'Maker Quote' : 'Budget Estimate',
                    style: AppTypography.sans(
                      fontSize: 10,
                      color: AppColors.textMuted,
                    ),
                  ),
                  Text(
                    req.quotedPrice != null
                        ? 'Rs ${req.quotedPrice}'
                        : req.estimatedBudget,
                    style: AppTypography.sans(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
              if (!widget.isVendorView &&
                  req.status == CustomRequestStatus.reviewing)
                OutlinedButton(
                  onPressed:
                      _viewModel.isUpdating ? null : () => _cancelRequest(req),
                  child: const Text('Cancel Request'),
                )
              else if (!widget.isVendorView &&
                  req.status == CustomRequestStatus.quoteSent)
                Row(children: [
                OutlinedButton(
                  onPressed: _viewModel.isUpdating
                      ? null
                      : () => _updateStatus(req, CustomRequestStatus.declined),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    minimumSize: Size.zero,
                  ),
                  child: const Text('Decline'),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed:
                      _viewModel.isUpdating ? null : () => _acceptQuote(req),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.sage,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    minimumSize: Size.zero,
                  ),
                  child: Text(
                    'Accept Quote',
                    style: AppTypography.sans(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                ])
              else if (widget.isVendorView &&
                  req.status == CustomRequestStatus.reviewing)
                Row(
                  children: [
                    // An open request belongs to every studio, so one studio
                    // must not decline it for the others.
                    if (req.vendorId.isNotEmpty) OutlinedButton(
                      onPressed: _viewModel.isUpdating
                          ? null
                          : () => _updateStatus(
                                req,
                                CustomRequestStatus.declined,
                              ),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        minimumSize: Size.zero,
                      ),
                      child: const Text('Decline'),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: _viewModel.isUpdating
                          ? null
                          : () => _sendQuoteDialog(req),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        minimumSize: Size.zero,
                      ),
                      child: const Text('Send Quote'),
                    ),
                  ],
                )
              else if (widget.isVendorView &&
                  req.status == CustomRequestStatus.inProgress)
                ElevatedButton(
                  onPressed: _viewModel.isUpdating
                      ? null
                      : () => _updateStatus(req, CustomRequestStatus.completed),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.sage,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    minimumSize: Size.zero,
                  ),
                  child: const Text('Mark Completed'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSpecTag(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.surfaceWarm,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '$label: $value',
        style: AppTypography.sans(fontSize: 10, color: AppColors.textSecondary),
      ),
    );
  }
}

class _QuotePriceDialog extends StatefulWidget {
  final String estimatedBudget;

  const _QuotePriceDialog({required this.estimatedBudget});

  @override
  State<_QuotePriceDialog> createState() => _QuotePriceDialogState();
}

class _QuotePriceDialogState extends State<_QuotePriceDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(
        'Send Custom Quote',
        style: AppTypography.serif(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: AppColors.textPrimary,
        ),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Customer Budget: ${widget.estimatedBudget}',
              style: AppTypography.sans(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _controller,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Quote Price (PKR)',
                hintText: 'e.g. 3200',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () {
            final amount = int.tryParse(
              _controller.text.replaceAll(RegExp(r'[^0-9]'), ''),
            );
            if (amount != null && amount > 0) {
              Navigator.pop(context, amount);
            }
          },
          child: const Text('Send Quote'),
        ),
      ],
    );
  }
}
