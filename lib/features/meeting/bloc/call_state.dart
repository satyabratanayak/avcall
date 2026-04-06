import 'package:flutter/foundation.dart';

import '../models/call_log_entry.dart';
import '../models/call_status.dart';

// Re-export extracted files so all existing imports of call_state.dart
// continue to resolve every type without any changes across the codebase.
export '../models/call_log_entry.dart';
export '../models/call_status.dart';

// ─── Call state ───────────────────────────────────────────────────────────────

class CallState {
  final CallStatus status;
  final bool muted;
  final bool speakerOn;
  final String? errorMessage;
  final List<CallLogEntry> log;
  final int reconnectCount;

  /// Tile ID of the remote participant's video stream, or null if not active.
  final int? remoteTileId;

  /// Tile ID of the local camera preview stream, or null if not active.
  final int? localTileId;

  /// Whether the local camera is currently sending video.
  final bool cameraOn;

  /// Whether the front camera is currently active (default true).
  final bool isFrontCamera;

  /// Presence/connection state of the remote participant.
  final RemoteParticipantStatus remoteStatus;

  /// True when the remote participant is the current active speaker.
  final bool isRemoteSpeaking;

  /// True when the local user is the current active speaker.
  final bool isLocalSpeaking;

  /// Attendee ID of the remote participant (set when they join).
  final String? remoteAttendeeId;

  /// True when the remote participant has muted their microphone.
  final bool isRemoteMuted;

  /// Network signal quality of the remote participant ("Good", "Low", "—").
  final String networkQuality;

  /// Volume level of the remote participant ("Silent", "Low", "Medium", "High", "—").
  final String remoteVolumeLevel;

  /// Non-null when camera permission was denied — shown as a one-time toast.
  final String? cameraWarning;

  const CallState({
    this.status = CallStatus.idle,
    this.muted = false,
    this.speakerOn = false,
    this.errorMessage,
    this.log = const [],
    this.reconnectCount = 0,
    this.remoteTileId,
    this.localTileId,
    this.cameraOn = false,
    this.isFrontCamera = true,
    this.remoteStatus = RemoteParticipantStatus.none,
    this.isRemoteSpeaking = false,
    this.isLocalSpeaking = false,
    this.remoteAttendeeId,
    this.isRemoteMuted = false,
    this.networkQuality = '—',
    this.remoteVolumeLevel = '—',
    this.cameraWarning,
  });

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! CallState) return false;
    return other.status == status &&
        other.muted == muted &&
        other.speakerOn == speakerOn &&
        other.errorMessage == errorMessage &&
        listEquals(other.log, log) &&
        other.reconnectCount == reconnectCount &&
        other.remoteTileId == remoteTileId &&
        other.localTileId == localTileId &&
        other.cameraOn == cameraOn &&
        other.isFrontCamera == isFrontCamera &&
        other.remoteStatus == remoteStatus &&
        other.isRemoteSpeaking == isRemoteSpeaking &&
        other.isLocalSpeaking == isLocalSpeaking &&
        other.remoteAttendeeId == remoteAttendeeId &&
        other.isRemoteMuted == isRemoteMuted &&
        other.networkQuality == networkQuality &&
        other.remoteVolumeLevel == remoteVolumeLevel &&
        other.cameraWarning == cameraWarning;
  }

  @override
  int get hashCode => Object.hash(
    status,
    muted,
    speakerOn,
    errorMessage,
    Object.hashAll(log),
    reconnectCount,
    remoteTileId,
    localTileId,
    cameraOn,
    isFrontCamera,
    remoteStatus,
    isRemoteSpeaking,
    isLocalSpeaking,
    remoteAttendeeId,
    isRemoteMuted,
    networkQuality,
    remoteVolumeLevel,
    cameraWarning,
  );

  CallState copyWith({
    CallStatus? status,
    bool? muted,
    bool? speakerOn,
    String? errorMessage,
    bool clearError = false,
    List<CallLogEntry>? log,
    int? reconnectCount,
    int? remoteTileId,
    bool clearRemoteTile = false,
    int? localTileId,
    bool clearLocalTile = false,
    bool? cameraOn,
    bool? isFrontCamera,
    RemoteParticipantStatus? remoteStatus,
    bool? isRemoteSpeaking,
    bool? isLocalSpeaking,
    String? remoteAttendeeId,
    bool clearRemoteAttendeeId = false,
    bool? isRemoteMuted,
    String? networkQuality,
    String? remoteVolumeLevel,
    String? cameraWarning,
    bool clearCameraWarning = false,
  }) {
    return CallState(
      status: status ?? this.status,
      muted: muted ?? this.muted,
      speakerOn: speakerOn ?? this.speakerOn,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      log: log ?? this.log,
      reconnectCount: reconnectCount ?? this.reconnectCount,
      remoteTileId: clearRemoteTile
          ? null
          : (remoteTileId ?? this.remoteTileId),
      localTileId: clearLocalTile ? null : (localTileId ?? this.localTileId),
      cameraOn: cameraOn ?? this.cameraOn,
      isFrontCamera: isFrontCamera ?? this.isFrontCamera,
      remoteStatus: remoteStatus ?? this.remoteStatus,
      isRemoteSpeaking: isRemoteSpeaking ?? this.isRemoteSpeaking,
      isLocalSpeaking: isLocalSpeaking ?? this.isLocalSpeaking,
      remoteAttendeeId: clearRemoteAttendeeId
          ? null
          : (remoteAttendeeId ?? this.remoteAttendeeId),
      isRemoteMuted: isRemoteMuted ?? this.isRemoteMuted,
      networkQuality: networkQuality ?? this.networkQuality,
      remoteVolumeLevel: remoteVolumeLevel ?? this.remoteVolumeLevel,
      cameraWarning: clearCameraWarning
          ? null
          : (cameraWarning ?? this.cameraWarning),
    );
  }
}
