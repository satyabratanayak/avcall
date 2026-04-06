import '../models/meeting_models.dart';

/// All external events dispatched to [CallBloc].
/// Internal-only events are defined as private classes in call_bloc.dart.
abstract class CallEvent {
  const CallEvent();
}

/// Initiate a new meeting session (also used after user-facing "Retry").
class CallJoinRequested extends CallEvent {
  final MeetingInfo meeting;
  final AttendeeInfo attendee;
  final String role;

  const CallJoinRequested({
    required this.meeting,
    required this.attendee,
    required this.role,
  });
}

/// User tapped the Leave button.
class CallLeaveRequested extends CallEvent {
  const CallLeaveRequested();
}

/// User tapped Mute / Unmute.
class CallToggleMuteRequested extends CallEvent {
  const CallToggleMuteRequested();
}

/// User tapped Speaker / Earpiece.
class CallToggleSpeakerRequested extends CallEvent {
  const CallToggleSpeakerRequested();
}

/// User tapped Retry after a [CallStatus.failed] state (uses last known
/// meeting/attendee stored inside the bloc).
class CallRetryRequested extends CallEvent {
  const CallRetryRequested();
}

/// User tapped the camera-on button.
class CallStartVideoRequested extends CallEvent {
  const CallStartVideoRequested();
}

/// User tapped the camera-off button.
class CallStopVideoRequested extends CallEvent {
  const CallStopVideoRequested();
}

/// User tapped the flip-camera button.
class CallSwitchCameraRequested extends CallEvent {
  const CallSwitchCameraRequested();
}
