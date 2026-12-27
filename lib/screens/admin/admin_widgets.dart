import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

const Color adminDanger = Color(0xFFD32F2F);

/// Shows [error], or [success] when the action went through.
void showAdminResult(BuildContext context, String? error, String success) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(error ?? success),
      backgroundColor: error == null ? AppColors.sage : adminDanger,
    ),
  );
}

Future<bool> confirmAdminAction(
  BuildContext context, {
  required String title,
  required String message,
  String action = 'Delete',
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(action, style: const TextStyle(color: adminDanger)),
        ),
      ],
    ),
  );
  return confirmed == true;
}

/// Form dialog with one text field per entry of [fields] (label to value).
/// Returns the edited values in order, or null when cancelled.
Future<List<String>?> showAdminTextDialog(
  BuildContext context, {
  required String title,
  required Map<String, String> fields,
  String action = 'Save',
  Set<String> multiline = const {},
}) {
  return showDialog<List<String>>(
    context: context,
    builder: (_) => _AdminTextDialog(
      title: title,
      fields: fields,
      action: action,
      multiline: multiline,
    ),
  );
}

class _AdminTextDialog extends StatefulWidget {
  final String title;
  final Map<String, String> fields;
  final String action;
  final Set<String> multiline;

  const _AdminTextDialog({
    required this.title,
    required this.fields,
    required this.action,
    required this.multiline,
  });

  @override
  State<_AdminTextDialog> createState() => _AdminTextDialogState();
}

class _AdminTextDialogState extends State<_AdminTextDialog> {
  late final Map<String, TextEditingController> _controllers = {
    for (final e in widget.fields.entries)
      e.key: TextEditingController(text: e.value),
  };

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(
        widget.title,
        style: AppTypography.serif(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: AppColors.textPrimary,
        ),
      ),
      content: SizedBox(
        width: 380,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final e in _controllers.entries)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: TextField(
                    controller: e.value,
                    maxLines: widget.multiline.contains(e.key) ? 4 : 1,
                    decoration: InputDecoration(labelText: e.key),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(context, [
            for (final c in _controllers.values) c.text.trim(),
          ]),
          child: Text(widget.action),
        ),
      ],
    );
  }
}

class AdminSearchField extends StatelessWidget {
  final String hint;
  final ValueChanged<String> onChanged;

  const AdminSearchField({
    super.key,
    required this.hint,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      onChanged: onChanged,
      decoration: InputDecoration(
        isDense: true,
        hintText: hint,
        prefixIcon: const Icon(Icons.search, size: 18),
        filled: true,
        fillColor: AppColors.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.borderLight),
        ),
      ),
    );
  }
}

class AdminFilterChips extends StatelessWidget {
  final List<String> filters;
  final String selected;
  final ValueChanged<String> onSelected;

  const AdminFilterChips({
    super.key,
    required this.filters,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final filter in filters)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(filter),
                selected: filter == selected,
                onSelected: (_) => onSelected(filter),
                selectedColor: AppColors.primary,
                backgroundColor: AppColors.surface,
                showCheckmark: false,
                labelStyle: AppTypography.sans(
                  fontSize: 12,
                  color: filter == selected
                      ? Colors.white
                      : AppColors.textPrimary,
                  fontWeight: filter == selected
                      ? FontWeight.bold
                      : FontWeight.w500,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Spinner, message, or list, depending on what has loaded.
class AdminListBody extends StatelessWidget {
  final bool isLoading;
  final bool hasError;
  final int itemCount;
  final String emptyText;
  final IndexedWidgetBuilder itemBuilder;

  const AdminListBody({
    super.key,
    required this.isLoading,
    required this.hasError,
    required this.itemCount,
    required this.emptyText,
    required this.itemBuilder,
  });

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }
    if (hasError || itemCount == 0) {
      return Center(
        child: Text(
          hasError
              ? 'Unable to load this list. Please check your connection and admin access.'
              : emptyText,
          textAlign: TextAlign.center,
          style: AppTypography.sans(
            fontSize: 13,
            color: AppColors.textSecondary,
          ),
        ),
      );
    }
    return ListView.separated(
      itemCount: itemCount,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: itemBuilder,
    );
  }
}

PreferredSizeWidget adminAppBar(BuildContext context, String title) {
  return AppBar(
    backgroundColor: AppColors.background,
    elevation: 0,
    leading: IconButton(
      icon: const Icon(
        Icons.arrow_back_ios_new,
        size: 18,
        color: AppColors.textPrimary,
      ),
      onPressed: () => Navigator.pop(context),
    ),
    title: Text(
      title,
      style: AppTypography.serif(
        fontSize: 20,
        fontWeight: FontWeight.bold,
        color: AppColors.textPrimary,
      ),
    ),
  );
}
