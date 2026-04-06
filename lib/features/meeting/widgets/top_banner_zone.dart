import 'package:avcall/core/constants/app_values.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../core/theme/app_theme.dart';
import '../bloc/call_bloc.dart';
import '../bloc/call_event.dart';
import '../bloc/call_state.dart';
import 'local_status_banner.dart';
import 'remote_status_banner.dart';

/// Renders at most ONE banner at the very top of the call screen.
///
/// Priority (highest first):
/// 1. Transient toast (ephemeral, managed by [_CallViewState] widget-state)
/// 2. Reconnecting — spinner + attempt counter
/// 3. Failed — error message + Retry button
/// 4. Camera permission denied — persistent, user-dismissable via ✕ or Settings
/// 5. Remote participant left / reconnecting
///
/// Using a single [Positioned] for all banners guarantees they never stack —
/// exactly one strip is visible at any point in time, or nothing.
///
/// [context.watch] is used to rebuild this widget on every [CallBloc] emission
/// without requiring a separate [BlocBuilder] wrapper.
class TopBannerZone extends StatelessWidget {
  final String? toastMsg;
  final Color toastColor;
  final String? cameraWarning;
  final VoidCallback? onDismissCameraWarning;
  final String remoteRole;

  const TopBannerZone({
    super.key,
    required this.toastMsg,
    required this.toastColor,
    this.cameraWarning,
    this.onDismissCameraWarning,
    required this.remoteRole,
  });

  @override
  Widget build(BuildContext context) {
    // ── Priority 1: transient toast ─────────────────────────────────────────
    if (toastMsg != null) {
      return LocalStatusBanner(
        icon: Icons.info_outline_rounded,
        message: toastMsg!,
        color: toastColor,
      );
    }

    // ── Priority 2 & 3: Bloc-driven session banners ──────────────────────────
    // context.watch rebuilds this widget on every Bloc emission, which is fine
    // because it is a small, cheap widget with no children of its own.
    final s = context.watch<CallBloc>().state;

    if (s.status == CallStatus.reconnecting) {
      return LocalStatusBanner(
        icon: Icons.wifi_off_rounded,
        message: s.reconnectCount > 0
            ? 'Reconnecting… (attempt ${s.reconnectCount}/${AppValues.maxReconnectAttempts})'
            : 'Reconnecting…',
        color: HipsterColors.stateReconnecting,
        showSpinner: true,
      );
    }

    if (s.status == CallStatus.failed && s.errorMessage != null) {
      return LocalStatusBanner(
        icon: Icons.error_outline_rounded,
        message: s.errorMessage!,
        color: HipsterColors.error,
        onRetry: () => context.read<CallBloc>().add(const CallRetryRequested()),
      );
    }

    // ── Priority 4: persistent camera-permission warning ─────────────────────
    // Shown after session-level banners so critical call state is never hidden.
    // Stays until the user taps ✕ or successfully starts the camera.
    if (cameraWarning != null) {
      return LocalStatusBanner(
        icon: Icons.videocam_off_rounded,
        message: cameraWarning!,
        color: HipsterColors.stateReconnecting,
        onRetry: () => openAppSettings(),
        retryLabel: 'Settings',
        onDismiss: onDismissCameraWarning,
      );
    }

    // ── Priority 5: remote participant status ────────────────────────────────
    final remoteBanner = remoteStatusBanner(s.remoteStatus, remoteRole);
    if (remoteBanner != null) return remoteBanner;

    return const SizedBox.shrink();
  }
}
