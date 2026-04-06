import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

// ─── Call status ──────────────────────────────────────────────────────────────

enum CallStatus { idle, joining, connected, reconnecting, disconnected, failed }

extension CallStatusX on CallStatus {
  Color get color {
    switch (this) {
      case CallStatus.idle:
        return HipsterColors.stateIdle;
      case CallStatus.joining:
        return HipsterColors.stateJoining;
      case CallStatus.connected:
        return HipsterColors.stateConnected;
      case CallStatus.reconnecting:
        return HipsterColors.stateReconnecting;
      case CallStatus.disconnected:
        return HipsterColors.stateDisconnected;
      case CallStatus.failed:
        return HipsterColors.stateFailed;
    }
  }

  String get label {
    switch (this) {
      case CallStatus.idle:
        return 'Idle';
      case CallStatus.joining:
        return 'Joining';
      case CallStatus.connected:
        return 'Connected';
      case CallStatus.reconnecting:
        return 'Reconnecting';
      case CallStatus.disconnected:
        return 'Disconnected';
      case CallStatus.failed:
        return 'Failed';
    }
  }

  bool get canInteract => this == CallStatus.connected;
}

// ─── Remote participant status ────────────────────────────────────────────────

enum RemoteParticipantStatus {
  none, // No info yet
  joined, // Active in the call
  reconnecting, // Connection dropped, trying to recover
  left, // Deliberately left the call
}
