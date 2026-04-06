import 'dart:convert';

/// A single event emitted by the native Amazon Chime SDK layer.
///
/// [type]      — e.g. `onAudioSessionStarted`, `onAttendeesJoined`, `error`
/// [data]      — key/value pairs that vary per event type
/// [timestamp] — moment the Dart layer received this event
class ChimeEvent {
  final String type;
  final Map<String, dynamic> data;
  final DateTime timestamp;

  ChimeEvent({required this.type, required this.data})
      : timestamp = DateTime.now();

  @override
  String toString() =>
      '[${timestamp.toIso8601String()}] $type'
      '${data.isNotEmpty ? ' ${jsonEncode(data)}' : ''}';
}
