part of '../call_bloc.dart';

// ─── Leave handler ────────────────────────────────────────────────────────────

extension _LeaveHandler on CallBloc {
  Future<void> _onLeaveRequested(
    CallLeaveRequested event,
    Emitter<CallState> emit,
  ) async {
    // Clear saved credentials first so any pending Future.delayed auto-retry
    // becomes a no-op (it guards on _lastMeeting != null before joining).
    _lastMeeting = null;
    _lastAttendee = null;
    _isAutoReconnecting = false;
    _reconnectAttempts = 0;
    var log = _appendLog(state.log, 'meeting.leaving');
    emit(state.copyWith(log: log));
    try {
      await _chimeService.leaveMeeting();
      log = _appendLog(log, 'meeting.left');
    } catch (e) {
      log = _appendLog(
        log,
        'meeting.leaveError',
        detail: e.toString(),
        severity: LogSeverity.warn,
      );
    }
    emit(state.copyWith(status: CallStatus.disconnected, log: log));
  }
}
