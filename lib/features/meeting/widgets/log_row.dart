import 'package:avcall/core/constants/call_event_labels.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_theme.dart';
import '../models/call_log_entry.dart';

/// A single row in the [GlassEventLog] panel.
///
/// Renders a timestamp, a coloured event-type label, and an optional detail.
class LogRow extends StatelessWidget {
  final CallLogEntry entry;

  const LogRow({super.key, required this.entry});

  Color _color(LogSeverity s) {
    switch (s) {
      case LogSeverity.error:
        return HipsterColors.error;
      case LogSeverity.warn:
        return HipsterColors.warning;
      case LogSeverity.info:
        return HipsterColors.teal;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _fmt(entry.time),
            style: GoogleFonts.sourceCodePro(
              fontSize: 9,
              color: Colors.white38,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: RichText(
              text: TextSpan(
                children: [
                  TextSpan(
                    text: CallEventLabels.of(entry.type),
                    style: GoogleFonts.sourceCodePro(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: _color(entry.severity),
                    ),
                  ),
                  if (entry.detail != null)
                    TextSpan(
                      text: '  ${entry.detail}',
                      style: GoogleFonts.sourceCodePro(
                        fontSize: 10,
                        color: Colors.white54,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _fmt(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:'
      '${t.minute.toString().padLeft(2, '0')}:'
      '${t.second.toString().padLeft(2, '0')}';
}
