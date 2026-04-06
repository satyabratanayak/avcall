import 'dart:convert';

import 'package:aws_chime/aws_chime.dart';

import '../models/meeting_models.dart';

// Re-export ChimeEvent so callers (e.g. CallScreen) don't need to
// import from the plugin directly.
export 'package:aws_chime/aws_chime.dart' show ChimeEvent;

/// Feature-layer bridge between the app and the [aws_chime] plugin.
///
/// Responsibilities:
///  - Serialises Dart models ([MeetingInfo], [AttendeeInfo]) to the JSON
///    strings that [AwsChime] passes over the MethodChannel.
///  - Owns the per-session [AwsChime] instance lifecycle (startListening / dispose).
///
/// The plugin itself ([AwsChime]) handles all MethodChannel / EventChannel
/// plumbing and native Chime SDK calls.
class ChimeService {
  final _chime = AwsChime();

  /// Stream of all Chime SDK events — subscribe in [CallScreen].
  Stream<ChimeEvent> get events => _chime.events;

  /// Start forwarding native events into [events].
  /// Call once, before [joinMeeting].
  void startListening() => _chime.startListening();

  Future<void> joinMeeting(MeetingInfo meeting, AttendeeInfo attendee) => _chime
      .joinMeeting(jsonEncode(meeting.toJson()), jsonEncode(attendee.toJson()));

  Future<void> leaveMeeting() => _chime.leaveMeeting();

  Future<void> muteMic() => _chime.muteMic();

  Future<void> unmuteMic() => _chime.unmuteMic();

  Future<bool> isMuted() => _chime.isMuted();

  Future<void> setSpeaker(bool enabled) => _chime.setSpeaker(enabled);

  Future<void> startLocalVideo() => _chime.startLocalVideo();

  Future<void> stopLocalVideo() => _chime.stopLocalVideo();

  Future<void> switchCamera() => _chime.switchCamera();

  /// Cancel subscriptions and close the stream. Call in [CallScreen.dispose].
  void dispose() => _chime.dispose();
}
