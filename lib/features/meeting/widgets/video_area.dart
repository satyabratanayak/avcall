import 'package:avcall/core/constants/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_theme.dart';
import 'chime_video_view.dart';

/// Full-screen remote video panel.
/// All status banners and waveforms are handled by CallScreen's Stack.
class VideoArea extends StatelessWidget {
  final int? remoteTileId;
  final String remoteRole;

  /// True once the remote participant has joined (or was present) at least once.
  /// When false (nobody has connected yet) we show a plain black screen instead
  /// of the avatar, to avoid the false impression that someone is already there.
  final bool remoteHasJoined;

  const VideoArea({
    super.key,
    required this.remoteTileId,
    required this.remoteRole,
    required this.remoteHasJoined,
  });

  @override
  Widget build(BuildContext context) {
    if (remoteTileId != null) return ChimeVideoView(tileId: remoteTileId!);
    if (remoteHasJoined) return RoleAvatar(role: remoteRole, large: true);
    // Nobody has joined yet — show a subtle waiting hint, no avatar.
    return _WaitingScreen(remoteRole: remoteRole);
  }
}

// ─── Waiting screen (no remote participant yet) ───────────────────────────────

class _WaitingScreen extends StatelessWidget {
  final String remoteRole;
  const _WaitingScreen({required this.remoteRole});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black87,
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.person_off_outlined, size: 36, color: Colors.white12),
          const SizedBox(height: 12),
          Text(
            'No one here yet',
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: Colors.white24,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Waiting for $remoteRole to join…',
            style: GoogleFonts.poppins(fontSize: 11, color: Colors.white12),
          ),
        ],
      ),
    );
  }
}

// ─── Role-icon avatar ─────────────────────────────────────────────────────────

/// Role avatar used for both the remote full-screen tile and the local PiP.
/// Exported so [CallScreen] can use it for the draggable PiP.
class RoleAvatar extends StatelessWidget {
  final String role;
  final bool large;

  const RoleAvatar({super.key, required this.role, required this.large});

  // Both Agent and Client use the same brand teal background.
  Color get _bg => HipsterColors.teal;

  IconData get _icon => role == AppStrings.roleAgent
      ? Icons.support_agent_rounded
      : Icons.person_rounded;

  @override
  Widget build(BuildContext context) {
    final avatarR = large ? 44.0 : 20.0;
    final iconSize = large ? 36.0 : 20.0;

    return Container(
      color: Colors.black87,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircleAvatar(
            radius: avatarR,
            backgroundColor: _bg,
            child: Icon(_icon, size: iconSize, color: Colors.white),
          ),
          if (large) ...[
            const SizedBox(height: 10),
            Text(
              role,
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: Colors.white70,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              AppStrings.waitingForVideo,
              style: GoogleFonts.poppins(fontSize: 11, color: Colors.white38),
            ),
          ],
        ],
      ),
    );
  }
}
