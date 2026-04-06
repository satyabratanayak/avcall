import 'package:avcall/core/constants/app_values.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import 'chime_video_view.dart';
import 'speaker_waveform.dart';
import 'video_area.dart';

/// Draggable Picture-in-Picture tile that shows the local participant's
/// camera feed (or their role avatar when the camera is off).
///
/// The parent [_CallViewState] handles the drag/snap logic and positions this
/// widget inside an [AnimatedPositioned]. The widget itself is intentionally
/// stateless — all state lives in the parent.
class LocalPip extends StatelessWidget {
  final int? localTileId;
  final bool cameraOn;
  final String localRole;
  final bool isLocalSpeaking;

  const LocalPip({
    super.key,
    required this.localTileId,
    required this.cameraOn,
    required this.localRole,
    required this.isLocalSpeaking,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        // Subtle teal outline + glow so the tile edge is always visible
        // against the dark background without being distracting.
        border: Border.all(
          color: HipsterColors.teal.withValues(alpha: 0.35),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: HipsterColors.teal.withValues(alpha: 0.18),
            blurRadius: 10,
            spreadRadius: 1,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: SizedBox(
          width: AppValues.pipWidth,
          height: AppValues.pipHeight,
          child: Stack(
            fit: StackFit.expand,
            children: [
              localTileId != null && cameraOn
                  ? ChimeVideoView(tileId: localTileId!)
                  : RoleAvatar(role: localRole, large: false),
              // Local speaking waveform — bottom of PiP tile
              if (isLocalSpeaking)
                Positioned(
                  bottom: 5,
                  left: 0,
                  right: 0,
                  child: Center(child: SpeakerWaveform(large: false)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
