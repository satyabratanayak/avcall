import 'package:flutter_test/flutter_test.dart';

import 'package:avcall/features/meeting/models/meeting_models.dart';

void main() {
  // ── Shared fixtures ──────────────────────────────────────────────────────────

  const placement = MediaPlacement(
    audioHostUrl:      'https://audio.chime.aws',
    audioFallbackUrl:  'https://fallback.chime.aws',
    signalingUrl:      'https://signaling.chime.aws',
    turnControlUrl:    'https://turn.chime.aws',
    eventIngestionUrl: 'https://events.chime.aws',
  );

  const meeting = MeetingInfo(
    meetingId:      'abc-123-def-456',
    mediaRegion:    'ap-southeast-1',
    mediaPlacement: placement,
  );

  const attendee = AttendeeInfo(
    attendeeId:     'att-001',
    joinToken:      'jwt.token.here',
    externalUserId: 'user@hipster.com',
  );

  // ── MeetingInfo serialisation ────────────────────────────────────────────────

  group('MeetingInfo', () {
    test('fromJson(toJson()) roundtrip preserves all fields', () {
      final json = meeting.toJson();
      final decoded = MeetingInfo.fromJson(json);

      expect(decoded.meetingId,   equals(meeting.meetingId));
      expect(decoded.mediaRegion, equals(meeting.mediaRegion));
      expect(decoded.mediaPlacement.audioHostUrl,
          equals(meeting.mediaPlacement.audioHostUrl));
      expect(decoded.mediaPlacement.audioFallbackUrl,
          equals(meeting.mediaPlacement.audioFallbackUrl));
      expect(decoded.mediaPlacement.signalingUrl,
          equals(meeting.mediaPlacement.signalingUrl));
      expect(decoded.mediaPlacement.turnControlUrl,
          equals(meeting.mediaPlacement.turnControlUrl));
      expect(decoded.mediaPlacement.eventIngestionUrl,
          equals(meeting.mediaPlacement.eventIngestionUrl));
    });

    test('fromJson uses default mediaRegion when key absent', () {
      final json = {
        'MeetingId': 'xyz',
        'MediaPlacement': placement.toJson(),
        // MediaRegion intentionally omitted
      };
      final decoded = MeetingInfo.fromJson(json);
      expect(decoded.mediaRegion, equals('ap-southeast-1'));
    });
  });

  // ── AttendeeInfo serialisation ───────────────────────────────────────────────

  group('AttendeeInfo', () {
    test('fromJson(toJson()) roundtrip preserves all fields', () {
      final json = attendee.toJson();
      final decoded = AttendeeInfo.fromJson(json);

      expect(decoded.attendeeId,     equals(attendee.attendeeId));
      expect(decoded.joinToken,      equals(attendee.joinToken));
      expect(decoded.externalUserId, equals(attendee.externalUserId));
    });
  });

  // ── DeepLinkPayload encode/decode roundtrip ──────────────────────────────────

  group('DeepLinkPayload', () {
    test('toDeepLink() → fromBase64() roundtrip preserves MeetingInfo', () {
      final payload = DeepLinkPayload(meeting: meeting);
      final link = payload.toDeepLink();

      // Link must start with the GitHub Pages base URL.
      expect(link, startsWith('https://satyabratanayak.github.io/c/?data='));

      // Extract the data parameter and decode it.
      final uri = Uri.parse(link);
      final dataParam = uri.queryParameters['data']!;
      final decoded = DeepLinkPayload.fromBase64(dataParam);

      expect(decoded.meeting.meetingId,   equals(meeting.meetingId));
      expect(decoded.meeting.mediaRegion, equals(meeting.mediaRegion));
      expect(decoded.meeting.mediaPlacement.audioHostUrl,
          equals(meeting.mediaPlacement.audioHostUrl));
      expect(decoded.meeting.mediaPlacement.signalingUrl,
          equals(meeting.mediaPlacement.signalingUrl));
    });

    test('toDeepLink() produces a URL well under 400 chars (WhatsApp friendly)', () {
      final payload = DeepLinkPayload(meeting: meeting);
      final link = payload.toDeepLink();
      expect(link.length, lessThan(400));
    });

    test('fromBase64 throws FormatException on invalid Base64', () {
      expect(
        () => DeepLinkPayload.fromBase64('not!!valid##base64'),
        throwsA(isA<FormatException>()),
      );
    });

    test('fromBase64 throws on empty string', () {
      expect(
        () => DeepLinkPayload.fromBase64(''),
        throwsA(anything),
      );
    });

    test('two calls to toDeepLink() produce the same link (deterministic)', () {
      final payload = DeepLinkPayload(meeting: meeting);
      expect(payload.toDeepLink(), equals(payload.toDeepLink()));
    });
  });
}
