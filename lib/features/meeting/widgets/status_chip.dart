import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../bloc/call_state.dart';

/// Compact pill shown in the AppBar to reflect the current [CallStatus].
///
/// Colour is driven by [CallStatus.color] so it always matches the semantic
/// state (green = connected, amber = reconnecting, red = failed, etc.).
class StatusChip extends StatelessWidget {
  final CallStatus status;

  const StatusChip({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color:        status.color.withValues(alpha: 0.2),
        border:       Border.all(color: status.color, width: 1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        status.label,
        style: GoogleFonts.poppins(
          fontSize:   10,
          fontWeight: FontWeight.w600,
          color:      status.color,
        ),
      ),
    );
  }
}
