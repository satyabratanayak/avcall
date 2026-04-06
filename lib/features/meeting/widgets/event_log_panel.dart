import 'dart:ui';

import 'package:avcall/core/constants/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_theme.dart';
import '../bloc/call_state.dart';
import 'log_row.dart';

/// Sticky glassmorphic event-log bar pinned at the very bottom of the video
/// Stack. Tap the handle to expand/collapse with [AnimatedSize] — the video
/// area never resizes. Bottom safe area (home indicator) is handled internally.
class GlassEventLog extends StatefulWidget {
  final List<CallLogEntry> entries;
  const GlassEventLog({super.key, required this.entries});

  @override
  State<GlassEventLog> createState() => _GlassEventLogState();
}

class _GlassEventLogState extends State<GlassEventLog> {
  bool _expanded = false;

  static const double _barH = 52; // taller handle for easy tapping
  static const double _contentH = 200;

  @override
  Widget build(BuildContext context) {
    final bottomPad = MediaQuery.of(context).padding.bottom;

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.62),
            border: Border(
              top: BorderSide(
                color: Colors.white.withValues(alpha: 0.10),
                width: 0.5,
              ),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // ── Handle bar (always visible) ───────────────────────────────
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _expanded = !_expanded),
                child: SizedBox(
                  height: _barH,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.receipt_long_rounded,
                          size: 15,
                          color: HipsterColors.teal,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          AppStrings.eventLogTitle,
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.white70,
                          ),
                        ),
                        const Spacer(),
                        if (widget.entries.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: HipsterColors.teal.withValues(alpha: 0.22),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${widget.entries.length}',
                              style: GoogleFonts.poppins(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: HipsterColors.teal,
                              ),
                            ),
                          ),
                        const SizedBox(width: 8),
                        AnimatedRotation(
                          turns: _expanded ? 0.5 : 0,
                          duration: const Duration(milliseconds: 280),
                          child: const Icon(
                            Icons.keyboard_arrow_up_rounded,
                            size: 18,
                            color: Colors.white54,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // ── Content — animates height, never causes layout overflow ────
              ClipRect(
                child: AnimatedSize(
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeInOut,
                  child: _expanded
                      ? SizedBox(
                          height: _contentH,
                          child: widget.entries.isEmpty
                              ? Center(
                                  child: Text(
                                    AppStrings.noEventsYet,
                                    style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      color: Colors.white38,
                                    ),
                                  ),
                                )
                              : ListView.builder(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    4,
                                    16,
                                    8,
                                  ),
                                  itemCount: widget.entries.length,
                                  itemBuilder: (_, i) {
                                    // entries[0] is the newest (prepended in bloc)
                                    return LogRow(entry: widget.entries[i]);
                                  },
                                ),
                        )
                      : const SizedBox.shrink(),
                ),
              ),

              // ── Home-indicator / bottom safe-area spacer ──────────────────
              SizedBox(height: bottomPad),
            ],
          ),
        ),
      ),
    );
  }
}
