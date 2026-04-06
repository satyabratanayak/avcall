part of '../call_bloc.dart';

// ─── Chime SDK event handler ──────────────────────────────────────────────────

extension _ChimeEventHandler on CallBloc {
  void _onChimeEvent(_ChimeEventReceived event, Emitter<CallState> emit) {
    final e = event.chimeEvent;

    // Centralised logging — exclude high-frequency volume events.
    final severity = _severityFor(e.type);
    final bool shouldLog = e.type != 'onVolumeChanged';
    final List<CallLogEntry> log = shouldLog
        ? _appendLog(
            state.log,
            e.type,
            detail: e.data['message'] ?? e.data.toString(),
            severity: severity,
          )
        : state.log;

    switch (e.type) {
      case 'onAudioSessionStarted':
      case 'onConnectionRecover':
        _handleSessionSuccess(emit, log);

      case 'onAudioSessionDropped':
        // The SDK will attempt its own internal reconnect first.
        // We do NOT start Dart-level retries yet, to avoid conflicting
        // with the SDK's built-in recovery.
        emit(state.copyWith(status: CallStatus.reconnecting, log: log));

      case 'onAudioSessionStopped':
        // Suppressed during auto-reconnect.
        if (!_isAutoReconnecting) {
          emit(state.copyWith(status: CallStatus.disconnected, log: log));
        } else {
          emit(state.copyWith(log: log));
        }

      case 'onAudioSessionCancelledReconnect':
        // SDK gave up on its internal reconnect — now start our Dart-level
        // exponential-backoff retries (up to _maxReconnectAttempts).
        _handleReconnectFailure(emit, log);

      case 'onVideoTileAdded':
        _handleVideoTileAdded(e, emit, log);

      case 'onVideoTileRemoved':
        _handleVideoTileRemoved(e, emit, log);

      case 'onVideoTilePaused':
      case 'onVideoTileResumed':
      case 'onVideoTileSizeChanged':
      case 'onVideoSessionStartConnecting':
      case 'onVideoSessionStarted':
      case 'onVideoSessionStopped':
        emit(state.copyWith(log: log));

      case 'onActiveSpeaker':
        _handleActiveSpeaker(e, emit, log);

      case 'onAttendeesJoined':
        _handleAttendeeJoined(e, emit, log);

      case 'onMuted':
        _handleMuted(e, emit, log);

      case 'onUnmuted':
        _handleUnmuted(e, emit, log);

      case 'onAttendeesLeft':
        emit(
          state.copyWith(
            remoteStatus: RemoteParticipantStatus.left,
            isRemoteSpeaking: false,
            isLocalSpeaking: false,
            isRemoteMuted: false,
            networkQuality: '—',
            remoteVolumeLevel: '—',
            log: log,
          ),
        );

      case 'onSignalStrengthChanged':
        _handleSignalStrengthChanged(e, emit, log);

      case 'onVolumeChanged':
        _handleVolumeChanged(e, emit);

      case 'onAttendeesDropped':
        _handleAttendeesDropped(emit, log);

      case 'error':
        _handleError(e, emit, log);

      default:
        emit(state.copyWith(log: log));
    }
  }

  void _handleSessionSuccess(Emitter<CallState> emit, List<CallLogEntry> log) {
    _reconnectAttempts = 0;
    _isAutoReconnecting = false;
    emit(
      state.copyWith(status: CallStatus.connected, clearError: true, log: log),
    );
  }

  void _handleReconnectFailure(
    Emitter<CallState> emit,
    List<CallLogEntry> log,
  ) {
    if (_reconnectAttempts < CallBloc._maxReconnectAttempts &&
        _lastMeeting != null &&
        _lastAttendee != null) {
      _scheduleAutoReconnect();
      emit(
        state.copyWith(
          status: CallStatus.reconnecting,
          reconnectCount: _reconnectAttempts,
          log: log,
        ),
      );
    } else {
      _isAutoReconnecting = false;
      emit(
        state.copyWith(
          status: CallStatus.failed,
          errorMessage:
              'Could not restore the call. Please tap Retry to rejoin.',
          log: log,
        ),
      );
    }
  }

  void _handleError(
    ChimeEvent e,
    Emitter<CallState> emit,
    List<CallLogEntry> log,
  ) {
    final msg = e.data['message'] as String? ?? 'Unknown SDK error';
    emit(
      state.copyWith(status: CallStatus.failed, errorMessage: msg, log: log),
    );
  }

  void _handleAttendeesDropped(
    Emitter<CallState> emit,
    List<CallLogEntry> log,
  ) {
    emit(
      state.copyWith(
        remoteStatus: RemoteParticipantStatus.reconnecting,
        isRemoteSpeaking: false,
        log: log,
      ),
    );
  }

  void _handleVolumeChanged(ChimeEvent e, Emitter<CallState> emit) {
    final volId = e.data['attendeeId'] as String?;
    final rawVol = e.data['volume'] as String? ?? '';
    final isRemoteVol = volId != null && volId != _lastAttendee?.attendeeId;
    if (isRemoteVol) {
      final level = _mapVolumeLevel(rawVol);
      // Update state but do NOT append to event log — fires too frequently.
      emit(state.copyWith(remoteVolumeLevel: level));
    }
  }

  void _handleSignalStrengthChanged(
    ChimeEvent e,
    Emitter<CallState> emit,
    List<CallLogEntry> log,
  ) {
    final signalId = e.data['attendeeId'] as String?;
    final rawSignal = e.data['signalStrength'] as String? ?? '';
    final isRemoteSignal =
        signalId != null && signalId != _lastAttendee?.attendeeId;
    if (isRemoteSignal) {
      final quality = _mapSignalQuality(rawSignal);
      emit(state.copyWith(networkQuality: quality, log: log));
    } else {
      emit(state.copyWith(log: log));
    }
  }

  void _handleUnmuted(
    ChimeEvent e,
    Emitter<CallState> emit,
    List<CallLogEntry> log,
  ) {
    final unmutedId = e.data['attendeeId'] as String?;
    final isRemote =
        unmutedId != null && unmutedId != _lastAttendee?.attendeeId;
    if (isRemote) {
      emit(state.copyWith(isRemoteMuted: false, log: log));
    } else {
      emit(state.copyWith(log: log));
    }
  }

  void _handleMuted(
    ChimeEvent e,
    Emitter<CallState> emit,
    List<CallLogEntry> log,
  ) {
    final mutedId = e.data['attendeeId'] as String?;
    final isRemote = mutedId != null && mutedId != _lastAttendee?.attendeeId;
    if (isRemote) {
      emit(
        state.copyWith(isRemoteMuted: true, isRemoteSpeaking: false, log: log),
      );
    } else {
      emit(state.copyWith(log: log));
    }
  }

  void _handleAttendeeJoined(
    ChimeEvent e,
    Emitter<CallState> emit,
    List<CallLogEntry> log,
  ) {
    final joinedId =
        e.data['attendeeId'] as String? ??
        (e.data['attendees'] is List
                ? (e.data['attendees'] as List).firstOrNull
                : null)
            ?.toString();
    // The SDK fires onAttendeesJoined for every attendee, including the
    // local user. Ignore self-join so remoteStatus stays `none` until the
    // actual remote participant connects.
    final isRemote = joinedId != null && joinedId != _lastAttendee?.attendeeId;
    emit(
      state.copyWith(
        remoteStatus: isRemote ? RemoteParticipantStatus.joined : null,
        remoteAttendeeId: isRemote ? joinedId : null,
        log: log,
      ),
    );
  }

  void _handleActiveSpeaker(
    ChimeEvent e,
    Emitter<CallState> emit,
    List<CallLogEntry> log,
  ) {
    final speakerId =
        e.data['attendeeId'] as String? ??
        (e.data['attendees'] is List
                ? (e.data['attendees'] as List).firstOrNull
                : null)
            ?.toString();
    final localId = _lastAttendee?.attendeeId;
    final isActive = speakerId != null && speakerId.isNotEmpty;
    final remoteIsSpeaking = isActive && speakerId != localId;
    final localIsSpeaking = isActive && speakerId == localId;
    emit(
      state.copyWith(
        isRemoteSpeaking: remoteIsSpeaking,
        isLocalSpeaking: localIsSpeaking,
        log: log,
      ),
    );
  }

  void _handleVideoTileAdded(
    ChimeEvent e,
    Emitter<CallState> emit,
    List<CallLogEntry> log,
  ) {
    final tileId = e.data['tileId'] as int?;
    final isLocal = e.data['isLocalTile'] as bool? ?? false;
    if (tileId != null) {
      if (isLocal) {
        emit(state.copyWith(localTileId: tileId, log: log));
      } else {
        emit(state.copyWith(remoteTileId: tileId, log: log));
      }
    } else {
      emit(state.copyWith(log: log));
    }
  }

  void _handleVideoTileRemoved(
    ChimeEvent e,
    Emitter<CallState> emit,
    List<CallLogEntry> log,
  ) {
    final removedId = e.data['tileId'] as int?;
    final wasLocal = e.data['isLocalTile'] as bool? ?? false;
    if (removedId != null) {
      if (wasLocal) {
        emit(state.copyWith(clearLocalTile: true, cameraOn: false, log: log));
      } else if (removedId == state.remoteTileId) {
        emit(state.copyWith(clearRemoteTile: true, log: log));
      } else {
        emit(state.copyWith(log: log));
      }
    } else {
      emit(state.copyWith(log: log));
    }
  }
}
