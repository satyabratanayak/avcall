import 'package:avcall/core/constants/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_theme.dart';

/// Red banner used to surface errors in agent, client, and call screens.
///
/// When [canRetry] is true an inline "Retry" button is shown alongside the
/// message. Use [EdgeInsets.zero] for [margin] on screens that already
/// provide their own padding.
class ErrorBanner extends StatelessWidget {
  final String message;
  final bool canRetry;
  final VoidCallback? onRetry;
  final EdgeInsetsGeometry margin;

  const ErrorBanner({
    super.key,
    required this.message,
    this.canRetry = false,
    this.onRetry,
    this.margin = const EdgeInsets.fromLTRB(16, 12, 16, 0),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: HipsterColors.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: HipsterColors.error.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 16,
            color: HipsterColors.error,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: HipsterColors.error,
              ),
            ),
          ),
          if (canRetry && onRetry != null) ...[
            const SizedBox(width: 8),
            GestureDetector(
              onTap: onRetry,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: HipsterColors.error,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  AppStrings.btnRetry,
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: HipsterColors.textOnDark,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
