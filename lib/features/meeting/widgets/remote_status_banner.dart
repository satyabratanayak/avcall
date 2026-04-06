import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_theme.dart';
import '../bloc/call_state.dart';

/// Returns the appropriate top banner widget for [status], or `null` if no
/// banner should be shown (status is [RemoteParticipantStatus.none] or
/// [RemoteParticipantStatus.joined]).
///
/// Callers can simply check for null and fall through to the next priority
/// in the banner zone without any switch overhead.
Widget? remoteStatusBanner(RemoteParticipantStatus status, String role) {
  switch (status) {
    case RemoteParticipantStatus.left:
      return RemoteStatusBanner(
        icon:    Icons.person_off_rounded,
        message: '$role left the call',
        color:   HipsterColors.error,
      );
    case RemoteParticipantStatus.reconnecting:
      return RemoteStatusBanner(
        icon:    Icons.wifi_off_rounded,
        message: '$role is reconnecting…',
        color:   HipsterColors.stateReconnecting,
      );
    case RemoteParticipantStatus.none:
    case RemoteParticipantStatus.joined:
      return null;
  }
}

/// Full-width top strip for remote-participant states (left / reconnecting).
///
/// Mirrors [LocalStatusBanner] styling for visual consistency — same pill
/// height, same font, same alpha treatment on the background colour.
class RemoteStatusBanner extends StatelessWidget {
  final IconData icon;
  final String   message;
  final Color    color;

  const RemoteStatusBanner({
    super.key,
    required this.icon,
    required this.message,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color:   color.withValues(alpha: 0.82),
      padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 16),
      child: Row(
        children: [
          Icon(icon, color: Colors.white, size: 15),
          const SizedBox(width: 8),
          Text(
            message,
            style: GoogleFonts.poppins(
              fontSize:   12,
              fontWeight: FontWeight.w600,
              color:      Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}
