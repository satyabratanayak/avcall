part of '../call_bloc.dart';

// ─── Mute / speaker / camera handlers ────────────────────────────────────────

extension _MediaHandler on CallBloc {
  Future<void> _onToggleMute(
    CallToggleMuteRequested event,
    Emitter<CallState> emit,
  ) async {
    try {
      if (state.muted) {
        await _chimeService.unmuteMic();
        final role = (_lastRole ?? 'unknown').toLowerCase();
        emit(
          state.copyWith(
            muted: false,
            log: _appendLog(state.log, 'audio.unmuted.$role'),
          ),
        );
      } else {
        await _chimeService.muteMic();
        final role = (_lastRole ?? 'unknown').toLowerCase();
        emit(
          state.copyWith(
            muted: true,
            log: _appendLog(state.log, 'audio.muted.$role'),
          ),
        );
      }
    } catch (e) {
      emit(
        state.copyWith(
          log: _appendLog(
            state.log,
            'audio.muteError',
            detail: e.toString(),
            severity: LogSeverity.warn,
          ),
        ),
      );
    }
  }

  Future<void> _onToggleSpeaker(
    CallToggleSpeakerRequested event,
    Emitter<CallState> emit,
  ) async {
    final newState = !state.speakerOn;
    try {
      await _chimeService.setSpeaker(newState);
      emit(
        state.copyWith(
          speakerOn: newState,
          log: _appendLog(
            state.log,
            newState ? 'audio.speakerOn' : 'audio.speakerOff',
          ),
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          log: _appendLog(
            state.log,
            'audio.speakerError',
            detail: e.toString(),
            severity: LogSeverity.warn,
          ),
        ),
      );
    }
  }

  Future<void> _onStartVideo(
    CallStartVideoRequested event,
    Emitter<CallState> emit,
  ) async {
    try {
      await _chimeService.startLocalVideo();
      if (!state.isFrontCamera) {
        await _chimeService.switchCamera();
        emit(
          state.copyWith(
            cameraOn: true,
            isFrontCamera: true,
            log: _appendLog(state.log, 'video.localStarted'),
          ),
        );
      } else {
        emit(
          state.copyWith(
            cameraOn: true,
            log: _appendLog(state.log, 'video.localStarted'),
          ),
        );
      }
    } catch (e) {
      emit(
        state.copyWith(
          log: _appendLog(
            state.log,
            'video.startError',
            detail: e.toString(),
            severity: LogSeverity.warn,
          ),
        ),
      );
    }
  }

  Future<void> _onStopVideo(
    CallStopVideoRequested event,
    Emitter<CallState> emit,
  ) async {
    try {
      await _chimeService.stopLocalVideo();
      emit(
        state.copyWith(
          cameraOn: false,
          clearLocalTile: true,
          log: _appendLog(state.log, 'video.localStopped'),
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          log: _appendLog(
            state.log,
            'video.stopError',
            detail: e.toString(),
            severity: LogSeverity.warn,
          ),
        ),
      );
    }
  }

  Future<void> _onSwitchCamera(
    CallSwitchCameraRequested event,
    Emitter<CallState> emit,
  ) async {
    try {
      await _chimeService.switchCamera();
      emit(
        state.copyWith(
          isFrontCamera: !state.isFrontCamera,
          log: _appendLog(state.log, 'video.cameraSwitched'),
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          log: _appendLog(
            state.log,
            'video.switchError',
            detail: e.toString(),
            severity: LogSeverity.warn,
          ),
        ),
      );
    }
  }
}
