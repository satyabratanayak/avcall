import 'dart:convert';

import 'meeting_models.dart';

/// A persisted record of a completed call — stored in SharedPreferences so
/// the agent can review, copy the invite link, or rejoin recent sessions.
class CallRecord {
  final MeetingInfo meeting;
  final AttendeeInfo attendee;
  final DateTime startTime;
  final Duration duration;
  final String role;

  const CallRecord({
    required this.meeting,
    required this.attendee,
    required this.startTime,
    required this.duration,
    required this.role,
  });

  // ── Serialisation ───────────────────────────────────────────────────────────

  Map<String, dynamic> toJson() => {
    'meeting': jsonEncode(meeting.toJson()),
    'attendee': jsonEncode(attendee.toJson()),
    'startTime': startTime.toIso8601String(),
    'durationSeconds': duration.inSeconds,
    'role': role,
  };

  factory CallRecord.fromJson(Map<String, dynamic> json) => CallRecord(
    meeting: MeetingInfo.fromJson(
      jsonDecode(json['meeting'] as String) as Map<String, dynamic>,
    ),
    attendee: AttendeeInfo.fromJson(
      jsonDecode(json['attendee'] as String) as Map<String, dynamic>,
    ),
    startTime: DateTime.parse(json['startTime'] as String),
    duration: Duration(seconds: json['durationSeconds'] as int),
    role: json['role'] as String,
  );

  // ── Helpers ─────────────────────────────────────────────────────────────────

  /// Human-readable duration: "< 1 min", "2m 34s", "1h 02m"
  String get formattedDuration {
    final s = duration.inSeconds;
    if (s < 60) return '< 1 min';
    final h = duration.inHours;
    final m = duration.inMinutes.remainder(60);
    final sec = s.remainder(60);
    if (h > 0) return '${h}h ${m.toString().padLeft(2, '0')}m';
    return '${m}m ${sec.toString().padLeft(2, '0')}s';
  }

  /// Short meeting ID for display: "abc1-2345-…"
  String get shortMeetingId {
    final id = meeting.meetingId;
    return id.length > 13 ? '${id.substring(0, 13)}…' : id;
  }

  /// Whether this meeting has certainly expired on Chime's side.
  ///
  /// Amazon Chime ends a meeting under two conditions:
  ///   1. **5-min idle rule** — no attendees for 5 consecutive minutes.
  ///      Since the agent left when the call ended, the meeting dies
  ///      ~5 min after [startTime] + [duration].
  ///   2. **6-hour hard limit** — absolute expiry from creation time.
  ///      We use [startTime] as a proxy (meeting was created moments before).
  ///
  /// There is no per-rejoin limit — you can rejoin freely while the meeting
  /// is still alive.
  bool get isExpired {
    final now = DateTime.now();
    final callEnd = startTime.add(duration);
    final idleExpiry = callEnd.add(const Duration(minutes: 5));
    final hardExpiry = startTime.add(const Duration(hours: 6));
    return now.isAfter(idleExpiry) || now.isAfter(hardExpiry);
  }
}
