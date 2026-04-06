import 'dart:async';

import 'package:flutter/services.dart';

import 'chime_event.dart';

/// Dart API for the Amazon Chime SDK Flutter plugin.
///
/// Create one instance per call session. Call [startListening] before
/// [joinMeeting], and [dispose] when the session ends.
///
/// Channel names intentionally match the hard-coded values in the native
/// [AwsChimePlugin] so they are always in sync.
class AwsChime {
  static const _methodChannel = MethodChannel('com.hipster.chime/method');
  static const _eventChannel  = EventChannel('com.hipster.chime/events');

  StreamSubscription<dynamic>? _eventSub;
  final _controller = StreamController<ChimeEvent>.broadcast();

  /// Stream of all Amazon Chime SDK lifecycle events.
  Stream<ChimeEvent> get events => _controller.stream;

  /// Begin forwarding native events into [events].
  /// Call once, immediately after constructing this instance.
  void startListening() {
    _eventSub = _eventChannel.receiveBroadcastStream().listen(
      (dynamic raw) {
        if (raw is Map) {
          final type = raw['type'] as String? ?? 'unknown';
          final data = Map<String, dynamic>.from(
              raw['data'] as Map? ?? const <String, dynamic>{});
          _controller.add(ChimeEvent(type: type, data: data));
        }
      },
      onError: (Object e) {
        _controller
            .add(ChimeEvent(type: 'error', data: {'message': e.toString()}));
      },
    );
  }

  /// Join a meeting.
  ///
  /// Both [meetingJson] and [attendeeJson] are JSON-encoded strings.
  /// The plugin parses them natively — keeping the channel payload simple.
  Future<void> joinMeeting(String meetingJson, String attendeeJson) =>
      _methodChannel.invokeMethod<void>('joinMeeting', {
        'meeting':  meetingJson,
        'attendee': attendeeJson,
      });

  Future<void> leaveMeeting() =>
      _methodChannel.invokeMethod<void>('leaveMeeting');

  Future<void> muteMic() =>
      _methodChannel.invokeMethod<void>('muteMic');

  Future<void> unmuteMic() =>
      _methodChannel.invokeMethod<void>('unmuteMic');

  Future<bool> isMuted() async =>
      await _methodChannel.invokeMethod<bool>('isMuted') ?? false;

  /// Route audio to the loud external speaker ([enabled] = true)
  /// or back to the earpiece ([enabled] = false).
  Future<void> setSpeaker(bool enabled) =>
      _methodChannel.invokeMethod<void>('toggleSpeaker', {'enabled': enabled});

  /// Start sending local camera video to the meeting.
  Future<void> startLocalVideo() =>
      _methodChannel.invokeMethod<void>('startLocalVideo');

  /// Stop sending local camera video.
  Future<void> stopLocalVideo() =>
      _methodChannel.invokeMethod<void>('stopLocalVideo');

  /// Switch between front and back camera.
  Future<void> switchCamera() =>
      _methodChannel.invokeMethod<void>('switchCamera');

  /// Cancel the native event subscription and close the broadcast stream.
  void dispose() {
    _eventSub?.cancel();
    _controller.close();
  }
}
