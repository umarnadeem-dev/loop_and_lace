import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Displays inline error or success feedback on authentication screens.
class AuthMessageBanner extends StatelessWidget {
  final String message;
  final bool isSuccess;

  const AuthMessageBanner({
    super.key,
    required this.message,
    this.isSuccess = false,
  });

  @override
  Widget build(BuildContext context) {
    final backgroundColor =
        isSuccess ? AppColors.sageLight : AppColors.statusPending;
    final borderColor =
        isSuccess ? AppColors.sage.withValues(alpha: 0.4) : AppColors.statusPendingText.withValues(alpha: 0.35);
    final textColor =
        isSuccess ? AppColors.sageDark : AppColors.statusPendingText;
    final icon = isSuccess ? Icons.check_circle_outline : Icons.error_outline;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: textColor),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: AppTypography.sans(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: textColor,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
