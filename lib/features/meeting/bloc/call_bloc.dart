import 'dart:async';
import 'dart:developer' as dev;

import 'package:avcall/core/constants/app_values.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/meeting_models.dart';
import '../services/chime_service.dart';
import 'call_event.dart';
import 'call_state.dart'; // also re-exports call_log_entry.dart & call_status.dart

part 'handlers/chime_event_handler.dart';
// Part files — each handler group lives in its own file while sharing the
// full CallBloc class scope (private fields, helpers, etc.) via Dart `part`.
part 'handlers/join_handler.dart';
part 'handlers/leave_handler.dart';
part 'handlers/media_handler.dart';

// ─── Internal events (not part of the public CallEvent API) ──────────────────

class _ChimeEventReceived extends CallEvent {
  final ChimeEvent chimeEvent;
  const _ChimeEventReceived(this.chimeEvent);
}

class _AutoRetryJoin extends CallEvent {
  const _AutoRetryJoin();
}

// ─── CallBloc ─────────────────────────────────────────────────────────────────

/// Orchestrates the full lifecycle of a 1:1 Chime audio/video call.
///
/// Responsibilities:
///  - Checks microphone permission before joining.
///  - Owns the [ChimeService] instance and its subscription lifecycle.
///  - Maps raw [ChimeEvent]s from the SDK into [CallState] transitions.
///  - Implements bounded exponential-backoff reconnect (max 3 attempts).
///  - Exposes mute / speaker / camera controls as atomic events.
///
/// Handler logic is split across four `part` files under `handlers/` to keep
/// this file focused on wiring and shared utilities:
///   • join_handler.dart    — join, retry, auto-reconnect
///   • leave_handler.dart   — graceful leave
///   • media_handler.dart   — mute, speaker, camera controls
///   • chime_event_handler.dart — SDK event dispatch & all handle* methods
class CallBloc extends Bloc<CallEvent, CallState> {
  final ChimeService _chimeService;

  StreamSubscription<ChimeEvent>? _eventSub;
  MeetingInfo? _lastMeeting;
  AttendeeInfo? _lastAttendee;
  String? _lastRole;
  int _reconnectAttempts = 0;
  bool _isAutoReconnecting = false;

  static const int _maxReconnectAttempts = AppValues.maxReconnectAttempts;

  CallBloc({required ChimeService chimeService})
    : _chimeService = chimeService,
      super(const CallState()) {
    on<CallJoinRequested>(_onJoinRequested);
    on<CallRetryRequested>(_onRetryRequested);
    on<CallLeaveRequested>(_onLeaveRequested);
    on<CallToggleMuteRequested>(_onToggleMute);
    on<CallToggleSpeakerRequested>(_onToggleSpeaker);
    on<CallStartVideoRequested>(_onStartVideo);
    on<CallStopVideoRequested>(_onStopVideo);
    on<CallSwitchCameraRequested>(_onSwitchCamera);
    on<_ChimeEventReceived>(_onChimeEvent);
    on<_AutoRetryJoin>(_onAutoRetryJoin);
  }

  @override
  Future<void> close() async {
    await _eventSub?.cancel();
    _chimeService.dispose();
    return super.close();
  }

  // ─── Shared helpers (used across all handler files) ───────────────────────

  /// Prepends a new [CallLogEntry] to [current], capping at [AppValues.maxLogEntries].
  List<CallLogEntry> _appendLog(
    List<CallLogEntry> current,
    String type, {
    String? detail,
    LogSeverity severity = LogSeverity.info,
  }) {
    final entry = CallLogEntry(
      type: type,
      detail: detail,
      time: DateTime.now(),
      severity: severity,
    );
    final updated = [entry, ...current];
    return updated.length > AppValues.maxLogEntries
        ? updated.sublist(0, AppValues.maxLogEntries)
        : updated;
  }

  /// Derives [LogSeverity] from the Chime SDK event type string.
  LogSeverity _severityFor(String type) {
    if (type == 'error' ||
        type == 'onAudioSessionCancelledReconnect' ||
        type.contains('Error') ||
        type.contains('error') ||
        type.contains('denied') ||
        type.contains('Fail')) {
      return LogSeverity.error;
    }
    if (type == 'onAudioSessionDropped' ||
        type == 'onConnectionBecamePoor' ||
        type.contains('Warn') ||
        type.contains('warn') ||
        type.contains('Dropped')) {
      return LogSeverity.warn;
    }
    return LogSeverity.info;
  }

  /// Returns a user-readable error message from a raw exception string.
  String _friendlyError(String raw) {
    if (raw.contains('timeout') || raw.contains('Timeout')) {
      return 'Connection timed out. Check your internet and try again.';
    }
    if (raw.contains('permission') || raw.contains('Permission')) {
      return 'A required permission was denied. Please check app settings.';
    }
    if (raw.contains('network') || raw.contains('Network')) {
      return 'Network error. Please check your connection and try again.';
    }
    if (raw.contains('unauthori') ||
        raw.contains('401') ||
        raw.contains('403')) {
      return 'Session expired. Please go back and rejoin.';
    }
    return 'Something went wrong. Please tap Retry or go back and rejoin.';
  }

  /// Maps Chime SDK SignalStrength string to a user-readable quality label.
  String _mapSignalQuality(String raw) {
    switch (raw.toLowerCase()) {
      case 'high':
        return 'Good';
      case 'low':
        return 'Low';
      default:
        return '—';
    }
  }

  /// Maps Chime SDK VolumeLevel string to a user-readable label.
  String _mapVolumeLevel(String raw) {
    switch (raw.toLowerCase()) {
      case 'highest':
        return 'High';
      case 'high':
        return 'High';
      case 'medium':
        return 'Medium';
      case 'low':
        return 'Low';
      case 'notspeaking':
        return 'Silent';
      case 'muted':
        return 'Muted';
      default:
        return '—';
    }
  }
}
