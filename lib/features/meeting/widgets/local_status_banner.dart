import 'package:avcall/core/constants/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Full-width top strip for local session states (reconnecting / failed /
/// camera-permission denied).
///
/// Optionally shows:
/// - A [CircularProgressIndicator] instead of the icon when [showSpinner] is true
///   (used for the "Reconnecting…" state).
/// - A [retryLabel] action button (e.g. "Retry" or "Settings") when [onRetry]
///   is provided.
/// - A dismiss (✕) button when [onDismiss] is provided (used for the camera
///   permission warning so the user can clear it without leaving the call).
class LocalStatusBanner extends StatelessWidget {
  final IconData icon;
  final String message;
  final Color color;
  final bool showSpinner;
  final VoidCallback? onRetry;
  final String retryLabel;
  final VoidCallback? onDismiss;

  const LocalStatusBanner({
    super.key,
    required this.icon,
    required this.message,
    required this.color,
    this.showSpinner = false,
    this.onRetry,
    this.retryLabel = AppStrings.btnRetry,
    this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: color.withValues(alpha: 0.82),
      padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 16),
      child: Row(
        children: [
          if (showSpinner) ...[
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            ),
          ] else ...[
            Icon(icon, color: Colors.white, size: 15),
          ],
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
          if (onRetry != null) ...[
            const SizedBox(width: 8),
            GestureDetector(
              onTap: onRetry,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  retryLabel,
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
          if (onDismiss != null) ...[
            const SizedBox(width: 4),
            GestureDetector(
              onTap: onDismiss,
              child: const Padding(
                padding: EdgeInsets.all(4),
                child: Icon(
                  Icons.close_rounded,
                  size: 14,
                  color: Colors.white70,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
