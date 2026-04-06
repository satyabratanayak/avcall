import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// A single label/value row used inside [DiagnosticsSheet].
///
/// [mono] switches the value text to a monospace font (useful for IDs and
/// meeting codes).
class DiagnosticsRow extends StatelessWidget {
  final String label;
  final String value;
  final bool mono;

  const DiagnosticsRow(this.label, this.value, {super.key, this.mono = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: GoogleFonts.poppins(fontSize: 11, color: Colors.white38),
            ),
          ),
          Expanded(
            child: Text(
              value,
              overflow: TextOverflow.ellipsis,
              style: mono
                  ? GoogleFonts.sourceCodePro(
                      fontSize: 10,
                      color: Colors.white70,
                    )
                  : GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
