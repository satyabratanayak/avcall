import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_theme.dart';
import '../models/call_record.dart';

/// Card displaying a single past call session in the agent history list.
///
/// Shows meeting ID, start time, duration, an optional "Expired" badge,
/// and Copy Link / Rejoin action buttons.
class RecentCallCard extends StatelessWidget {
  final CallRecord record;
  final VoidCallback onCopy;
  final VoidCallback onRejoin;

  const RecentCallCard({
    super.key,
    required this.record,
    required this.onCopy,
    required this.onRejoin,
  });

  /// Formats startTime as "Today · 14:32", "Yesterday · 09:15", or "Apr 5 · 14:32".
  String _formatDate(DateTime dt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(dt.year, dt.month, dt.day);
    final time =
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    if (day == today) return 'Today · $time';
    if (day == today.subtract(const Duration(days: 1))) {
      return 'Yesterday · $time';
    }
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[dt.month - 1]} ${dt.day} · $time';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: HipsterColors.bgCard,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Top row: meeting ID + date ────────────────────────────────────
          Row(
            children: [
              const Icon(
                Icons.meeting_room_rounded,
                size: 13,
                color: HipsterColors.teal,
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  record.shortMeetingId,
                  style: GoogleFonts.sourceCodePro(
                    fontSize: 11,
                    color: HipsterColors.textSecondary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                _formatDate(record.startTime),
                style: GoogleFonts.poppins(
                  fontSize: 10,
                  color: HipsterColors.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // ── Duration chip ─────────────────────────────────────────────────
          Row(
            children: [
              const Icon(
                Icons.timer_outlined,
                size: 12,
                color: HipsterColors.textMuted,
              ),
              const SizedBox(width: 4),
              Text(
                record.formattedDuration,
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: HipsterColors.textSecondary,
                ),
              ),
              const Spacer(),
              // ── Expired badge ─────────────────────────────────────────────
              if (record.isExpired)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: HipsterColors.textMuted.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.block_rounded,
                        size: 11,
                        color: HipsterColors.textMuted,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Expired',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: HipsterColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),

          const SizedBox(height: 12),

          // ── Action buttons ────────────────────────────────────────────────
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 36,
                  child: OutlinedButton.icon(
                    onPressed: record.isExpired ? null : onCopy,
                    icon: const Icon(Icons.copy_rounded, size: 14),
                    label: const Text('Copy Link'),
                    style: OutlinedButton.styleFrom(
                      padding: EdgeInsets.zero,
                      textStyle: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 36,
                  child: ElevatedButton.icon(
                    onPressed: record.isExpired ? null : onRejoin,
                    icon: const Icon(Icons.call_rounded, size: 14),
                    label: const Text('Rejoin'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: HipsterColors.deepTeal,
                      padding: EdgeInsets.zero,
                      textStyle: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
