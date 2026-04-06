part of '../call_bloc.dart';

// ─── Join & auto-reconnect handlers ──────────────────────────────────────────

extension _JoinHandler on CallBloc {
  Future<void> _onJoinRequested(
    CallJoinRequested event,
    Emitter<CallState> emit,
  ) async {
    _lastMeeting = event.meeting;
    _lastAttendee = event.attendee;
    _lastRole = event.role;
    _reconnectAttempts = 0;
    _isAutoReconnecting = false;

    var log = _appendLog(state.log, 'permission.request', detail: 'microphone');
    emit(
      state.copyWith(status: CallStatus.joining, clearError: true, log: log),
    );

    final micStatus = await Permission.microphone.request();
    log = _appendLog(log, 'permission.result', detail: micStatus.toString());

    if (!micStatus.isGranted) {
      final msg = micStatus.isPermanentlyDenied
          ? 'Microphone permanently denied — enable in Settings.'
          : 'Microphone access is required to join. Please allow it.';
      if (micStatus.isPermanentlyDenied) openAppSettings();
      emit(
        state.copyWith(
          status: CallStatus.failed,
          errorMessage: msg,
          log: _appendLog(
            log,
            'permission.denied',
            detail: msg,
            severity: LogSeverity.error,
          ),
        ),
      );
      return;
    }

    // Camera — optional for audio-only calls; warn but do not block join.
    final camStatus = await Permission.camera.request();
    log = _appendLog(
      log,
      'permission.camera',
      detail: camStatus.toString(),
      severity: camStatus.isGranted ? LogSeverity.info : LogSeverity.warn,
    );
    if (!camStatus.isGranted) {
      final warning = camStatus.isPermanentlyDenied
          ? 'Camera access permanently denied — enable in Settings to use video.'
          : 'Camera access denied — video will be unavailable this call.';
      emit(state.copyWith(log: log, cameraWarning: warning));
    } else {
      emit(state.copyWith(log: log));
    }

    // Subscribe to native events once per Bloc instance.
    if (_eventSub == null) {
      _chimeService.startListening();
      _eventSub = _chimeService.events.listen(
        (e) {
          if (!isClosed) add(_ChimeEventReceived(e));
        },
        onError: (Object err) {
          dev.log(
            '[CallBloc] event stream error: $err',
            name: 'CallBloc',
            error: err,
          );
          if (!isClosed) {
            add(
              _ChimeEventReceived(
                ChimeEvent(type: 'error', data: {'message': err.toString()}),
              ),
            );
          }
        },
      );
    }

    log = _appendLog(log, 'meeting.joining', detail: event.role);
    emit(state.copyWith(log: log));

    try {
      await _chimeService
          .joinMeeting(event.meeting, event.attendee)
          .timeout(AppValues.joinTimeout);
      log = _appendLog(log, 'meeting.joinDispatched');
      emit(state.copyWith(log: log));
    } on TimeoutException {
      const msg = 'Connection timed out. Check your internet and try again.';
      emit(
        state.copyWith(
          status: CallStatus.failed,
          errorMessage: msg,
          log: _appendLog(
            log,
            'meeting.timeout',
            detail: msg,
            severity: LogSeverity.error,
          ),
        ),
      );
    } catch (e) {
      dev.log('[CallBloc] joinMeeting error: $e', name: 'CallBloc', error: e);
      final msg = _friendlyError(e.toString());
      emit(
        state.copyWith(
          status: CallStatus.failed,
          errorMessage: msg,
          log: _appendLog(
            log,
            'meeting.joinError',
            detail: e.toString(),
            severity: LogSeverity.error,
          ),
        ),
      );
    }
  }

  Future<void> _onRetryRequested(
    CallRetryRequested event,
    Emitter<CallState> emit,
  ) async {
    if (_lastMeeting == null || _lastAttendee == null) return;
    await _onJoinRequested(
      CallJoinRequested(
        meeting: _lastMeeting!,
        attendee: _lastAttendee!,
        role: _lastRole ?? 'Unknown',
      ),
      emit,
    );
  }

  void _scheduleAutoReconnect() {
    if (_reconnectAttempts >= CallBloc._maxReconnectAttempts) return;
    if (_lastMeeting == null || _lastAttendee == null) return;
    _isAutoReconnecting = true;
    _reconnectAttempts++;
    // Exponential backoff: 1 s, 2 s, 4 s
    final delay = Duration(seconds: 1 << (_reconnectAttempts - 1));
    Future.delayed(delay, () {
      if (!isClosed) add(const _AutoRetryJoin());
    });
  }

  Future<void> _onAutoRetryJoin(
    _AutoRetryJoin event,
    Emitter<CallState> emit,
  ) async {
    if (_lastMeeting == null || _lastAttendee == null) return;
    final log = _appendLog(
      state.log,
      'meeting.autoRetry',
      detail:
          'attempt $_reconnectAttempts/${CallBloc._maxReconnectAttempts}',
    );
    emit(state.copyWith(log: log));
    try {
      await _chimeService
          .joinMeeting(_lastMeeting!, _lastAttendee!)
          .timeout(AppValues.joinTimeout);
    } on TimeoutException {
      if (!isClosed) {
        emit(
          state.copyWith(
            status: CallStatus.failed,
            errorMessage: 'Reconnection timed out. Please tap Retry to rejoin.',
            log: _appendLog(
              state.log,
              'meeting.retryTimeout',
              severity: LogSeverity.error,
            ),
          ),
        );
      }
    } catch (e) {
      if (!isClosed) {
        emit(
          state.copyWith(
            status: CallStatus.failed,
            errorMessage: 'Could not reconnect. Please tap Retry to rejoin.',
            log: _appendLog(
              state.log,
              'meeting.retryFailed',
              detail: e.toString(),
              severity: LogSeverity.error,
            ),
          ),
        );
      }
    }
  }
}
