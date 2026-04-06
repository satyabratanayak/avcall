import 'package:avcall/core/constants/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_theme.dart';
import '../bloc/call_state.dart';

/// Single-row control bar: mic · speaker · camera · flip · end call.
/// All five buttons are the same size and evenly spaced.
class CallControls extends StatelessWidget {
  final CallStatus status;
  final bool muted;
  final bool speakerOn;
  final bool cameraOn;
  final VoidCallback onToggleMute;
  final VoidCallback onToggleSpeaker;
  final VoidCallback onToggleCamera;
  final VoidCallback onSwitchCamera;
  final VoidCallback onLeave;

  const CallControls({
    super.key,
    required this.status,
    required this.muted,
    required this.speakerOn,
    required this.cameraOn,
    required this.onToggleMute,
    required this.onToggleSpeaker,
    required this.onToggleCamera,
    required this.onSwitchCamera,
    required this.onLeave,
  });

  @override
  Widget build(BuildContext context) {
    final can = status.canInteract;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _Btn(
            icon: muted ? Icons.mic_off_rounded : Icons.mic_rounded,
            label: muted ? AppStrings.btnUnmute : AppStrings.btnMute,
            color: muted ? HipsterColors.warning : HipsterColors.teal,
            enabled: can,
            onTap: onToggleMute,
          ),
          _Btn(
            icon: speakerOn
                ? Icons.volume_up_rounded
                : Icons.volume_down_rounded,
            label: speakerOn ? AppStrings.btnSpeaker : AppStrings.btnEarpiece,
            color: speakerOn ? HipsterColors.teal : HipsterColors.textSecondary,
            enabled: can,
            onTap: onToggleSpeaker,
          ),
          _Btn(
            icon: cameraOn
                ? Icons.videocam_rounded
                : Icons.videocam_off_rounded,
            label: cameraOn ? AppStrings.btnCamOn : AppStrings.btnCamOff,
            color: cameraOn ? HipsterColors.teal : HipsterColors.textSecondary,
            enabled: can,
            onTap: onToggleCamera,
          ),
          _Btn(
            icon: Icons.flip_camera_android_rounded,
            label: AppStrings.btnFlip,
            color: can && cameraOn
                ? HipsterColors.teal
                : HipsterColors.textMuted,
            enabled: can && cameraOn,
            onTap: onSwitchCamera,
          ),
          _Btn(
            icon: Icons.call_end_rounded,
            label: AppStrings.btnLeave,
            color: HipsterColors.error,
            enabled: true,
            onTap: onLeave,
          ),
        ],
      ),
    );
  }
}

// ─── Button ───────────────────────────────────────────────────────────────────

class _Btn extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final bool enabled;
  final VoidCallback onTap;

  const _Btn({
    required this.icon,
    required this.label,
    required this.color,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1.0 : 0.35,
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: color.withValues(alpha: 0.28),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Icon(icon, color: HipsterColors.textOnDark, size: 22),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 10,
                fontWeight: FontWeight.w500,
                color: Colors.white70,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
