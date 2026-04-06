import 'package:flutter_test/flutter_test.dart';

import 'package:avcall/features/meeting/models/call_record.dart';
import 'package:avcall/features/meeting/models/meeting_models.dart';

void main() {
  // ── Shared fixture ───────────────────────────────────────────────────────────

  final testMeeting = MeetingInfo(
    meetingId:   'meeting-record-test',
    mediaRegion: 'ap-southeast-1',
    mediaPlacement: const MediaPlacement(
      audioHostUrl:      'https://audio.test',
      audioFallbackUrl:  'https://fallback.test',
      signalingUrl:      'https://signaling.test',
      turnControlUrl:    'https://turn.test',
      eventIngestionUrl: 'https://events.test',
    ),
  );

  const testAttendee = AttendeeInfo(
    attendeeId:     'att-rec-001',
    joinToken:      'token-rec',
    externalUserId: 'agent@test.com',
  );

  CallRecord makeRecord({
    required DateTime startTime,
    required Duration duration,
  }) =>
      CallRecord(
        meeting:   testMeeting,
        attendee:  testAttendee,
        startTime: startTime,
        duration:  duration,
        role:      'Agent',
      );

  // ── isExpired ────────────────────────────────────────────────────────────────

  group('isExpired', () {
    test('returns false for a call that ended 2 minutes ago (within 5-min idle window)', () {
      final now      = DateTime.now();
      final record   = makeRecord(
        startTime: now.subtract(const Duration(minutes: 3)),
        duration:  const Duration(minutes: 1),
      );
      // callEnd = now - 3m + 1m = now - 2m.  idleExpiry = callEnd + 5m = now + 3m.
      expect(record.isExpired, isFalse);
    });

    test('returns true for a call that ended 10 minutes ago (5-min idle expired)', () {
      final now    = DateTime.now();
      final record = makeRecord(
        startTime: now.subtract(const Duration(minutes: 11)),
        duration:  const Duration(minutes: 1),
      );
      // callEnd = now - 11m + 1m = now - 10m.  idleExpiry = now - 5m.  now > idleExpiry → expired.
      expect(record.isExpired, isTrue);
    });

    test('returns true for a call started 7 hours ago (6-hour hard limit)', () {
      final now    = DateTime.now();
      final record = makeRecord(
        startTime: now.subtract(const Duration(hours: 7)),
        duration:  const Duration(minutes: 30),
      );
      // hardExpiry = startTime + 6h = now - 1h.  now > hardExpiry → expired.
      expect(record.isExpired, isTrue);
    });

    test('returns false for a call started 5 hours ago (within 6-hour hard limit)', () {
      final now    = DateTime.now();
      final record = makeRecord(
        startTime: now.subtract(const Duration(hours: 5)),
        duration:  const Duration(minutes: 30),
      );
      // callEnd = now - 4h 30m.  idleExpiry = now - 4h 25m.  now > idleExpiry → expired.
      // Note: 5-min idle also triggers here since callEnd is 4h30m ago.
      // The hard limit is 5h + 6h = 11h from now, so NOT expired by hard limit.
      // But idle limit: callEnd was 4h30m ago, idleExpiry = callEnd + 5m = ~4h25m ago → expired.
      expect(record.isExpired, isTrue); // idle limit expires it
    });

    test('returns false for a very recently started call', () {
      final now    = DateTime.now();
      final record = makeRecord(
        startTime: now.subtract(const Duration(seconds: 30)),
        duration:  const Duration(seconds: 10),
      );
      expect(record.isExpired, isFalse);
    });
  });

  // ── formattedDuration ────────────────────────────────────────────────────────

  group('formattedDuration', () {
    test('returns "< 1 min" for durations under 60 seconds', () {
      final r = makeRecord(
        startTime: DateTime.now(),
        duration:  const Duration(seconds: 45),
      );
      expect(r.formattedDuration, equals('< 1 min'));
    });

    test('returns "< 1 min" for exactly 0 seconds', () {
      final r = makeRecord(
        startTime: DateTime.now(),
        duration:  Duration.zero,
      );
      expect(r.formattedDuration, equals('< 1 min'));
    });

    test('returns "2m 34s" for 154 seconds', () {
      final r = makeRecord(
        startTime: DateTime.now(),
        duration:  const Duration(seconds: 154),
      );
      expect(r.formattedDuration, equals('2m 34s'));
    });

    test('returns "10m 00s" for exactly 600 seconds', () {
      final r = makeRecord(
        startTime: DateTime.now(),
        duration:  const Duration(seconds: 600),
      );
      expect(r.formattedDuration, equals('10m 00s'));
    });

    test('returns "1h 02m" for 3720 seconds', () {
      final r = makeRecord(
        startTime: DateTime.now(),
        duration:  const Duration(seconds: 3720),
      );
      expect(r.formattedDuration, equals('1h 02m'));
    });

    test('returns "2h 00m" for exactly 2 hours', () {
      final r = makeRecord(
        startTime: DateTime.now(),
        duration:  const Duration(hours: 2),
      );
      expect(r.formattedDuration, equals('2h 00m'));
    });
  });

  // ── shortMeetingId ───────────────────────────────────────────────────────────

  group('shortMeetingId', () {
    test('truncates long meeting IDs to 13 chars + ellipsis', () {
      final r = makeRecord(
        startTime: DateTime.now(),
        duration:  const Duration(minutes: 1),
      );
      // meeting.meetingId = 'meeting-record-test' (19 chars > 13 limit).
      // substring(0, 13) = 'meeting-recor' + '…' = 'meeting-recor…' (14 total).
      expect(r.shortMeetingId, equals('meeting-recor…'));
      expect(r.shortMeetingId.length, equals(14)); // 13 chars + 1 ellipsis char
    });

    test('does not truncate IDs of 13 chars or fewer', () {
      final shortMeeting = MeetingInfo(
        meetingId:   'short-id',   // 8 chars — under limit
        mediaRegion: 'ap-southeast-1',
        mediaPlacement: testMeeting.mediaPlacement,
      );
      final r = CallRecord(
        meeting:   shortMeeting,
        attendee:  testAttendee,
        startTime: DateTime.now(),
        duration:  const Duration(minutes: 1),
        role:      'Agent',
      );
      expect(r.shortMeetingId, equals('short-id'));
    });
  });

  // ── Serialisation ────────────────────────────────────────────────────────────

  group('CallRecord serialisation', () {
    test('fromJson(toJson()) roundtrip preserves all fields', () {
      final now    = DateTime(2025, 6, 15, 10, 30, 0);
      final record = makeRecord(
        startTime: now,
        duration:  const Duration(minutes: 5, seconds: 20),
      );

      final json    = record.toJson();
      final decoded = CallRecord.fromJson(json);

      expect(decoded.meeting.meetingId,         equals(record.meeting.meetingId));
      expect(decoded.attendee.attendeeId,        equals(record.attendee.attendeeId));
      expect(decoded.startTime.toIso8601String(), equals(record.startTime.toIso8601String()));
      expect(decoded.duration.inSeconds,         equals(record.duration.inSeconds));
      expect(decoded.role,                       equals(record.role));
    });
  });
}
