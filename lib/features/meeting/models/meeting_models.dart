import 'dart:convert';
import 'dart:io';

import '../../../core/constants/app_constants.dart';

/// Chime SDK MediaPlacement — all URLs required to establish a session.
class MediaPlacement {
  final String audioHostUrl;
  final String audioFallbackUrl;
  final String signalingUrl;
  final String turnControlUrl;
  final String eventIngestionUrl;

  const MediaPlacement({
    required this.audioHostUrl,
    required this.audioFallbackUrl,
    required this.signalingUrl,
    required this.turnControlUrl,
    required this.eventIngestionUrl,
  });

  factory MediaPlacement.fromJson(Map<String, dynamic> json) => MediaPlacement(
    audioHostUrl: json['AudioHostUrl'] as String,
    audioFallbackUrl: json['AudioFallbackUrl'] as String,
    signalingUrl: json['SignalingUrl'] as String,
    turnControlUrl: json['TurnControlUrl'] as String,
    eventIngestionUrl: json['EventIngestionUrl'] as String? ?? '',
  );

  Map<String, dynamic> toJson() => {
    'AudioHostUrl': audioHostUrl,
    'AudioFallbackUrl': audioFallbackUrl,
    'SignalingUrl': signalingUrl,
    'TurnControlUrl': turnControlUrl,
    'EventIngestionUrl': eventIngestionUrl,
  };
}

/// Core meeting metadata returned by the API.
class MeetingInfo {
  final String meetingId;
  final String mediaRegion;
  final MediaPlacement mediaPlacement;

  const MeetingInfo({
    required this.meetingId,
    required this.mediaRegion,
    required this.mediaPlacement,
  });

  factory MeetingInfo.fromJson(Map<String, dynamic> json) => MeetingInfo(
    meetingId: json['MeetingId'] as String,
    mediaRegion: json['MediaRegion'] as String? ?? 'ap-southeast-1',
    mediaPlacement: MediaPlacement.fromJson(
      json['MediaPlacement'] as Map<String, dynamic>,
    ),
  );

  Map<String, dynamic> toJson() => {
    'MeetingId': meetingId,
    'MediaRegion': mediaRegion,
    'MediaPlacement': mediaPlacement.toJson(),
  };
}

/// Attendee credentials — required to join a Chime session.
class AttendeeInfo {
  final String attendeeId;
  final String joinToken;
  final String externalUserId;

  const AttendeeInfo({
    required this.attendeeId,
    required this.joinToken,
    required this.externalUserId,
  });

  factory AttendeeInfo.fromJson(Map<String, dynamic> json) => AttendeeInfo(
    attendeeId: json['AttendeeId'] as String,
    joinToken: json['JoinToken'] as String,
    externalUserId: json['ExternalUserId'] as String,
  );

  Map<String, dynamic> toJson() => {
    'AttendeeId': attendeeId,
    'JoinToken': joinToken,
    'ExternalUserId': externalUserId,
  };
}

/// Payload carried in the deep link `hipstercall://join?data=<base64>`.
///
/// We embed the full [MeetingInfo] (including MediaPlacement) because the
/// client API endpoint only returns an AttendeeInfo — it cannot reconstruct
/// the MediaPlacement URLs needed to initialise the Chime SDK.
class DeepLinkPayload {
  final MeetingInfo meeting;

  const DeepLinkPayload({required this.meeting});

  // ── Encoding ───────────────────────────────────────────────────────────────

  /// Compact key map to minimise JSON size before compression.
  Map<String, dynamic> _toCompactMap() {
    final mp = meeting.mediaPlacement;
    return {
      'i': meeting.meetingId,
      'r': meeting.mediaRegion,
      'a': mp.audioHostUrl,
      'f': mp.audioFallbackUrl,
      's': mp.signalingUrl,
      't': mp.turnControlUrl,
      'e': mp.eventIngestionUrl,
    };
  }

  /// Compact + zlib-compressed Base64 for embedding in the https:// deep link.
  /// Reduces ~785-char URL → ~348 chars so it fits WhatsApp's link limit.
  String _toCompressedBase64() {
    final jsonStr = jsonEncode(_toCompactMap());
    final compressed = zlib.encode(utf8.encode(jsonStr));
    return base64Url.encode(compressed).replaceAll('=', '');
  }

  // ── Decoding ───────────────────────────────────────────────────────────────

  /// Decode from the `data` query parameter of a deep link URI.
  factory DeepLinkPayload.fromBase64(String encoded) {
    final bytes = base64Url.decode(base64Url.normalize(encoded));
    final decompressed = zlib.decode(bytes);
    final compact =
        jsonDecode(utf8.decode(decompressed)) as Map<String, dynamic>;
    return DeepLinkPayload(
      meeting: MeetingInfo(
        meetingId: compact['i'] as String,
        mediaRegion: compact['r'] as String,
        mediaPlacement: MediaPlacement(
          audioHostUrl: compact['a'] as String,
          audioFallbackUrl: compact['f'] as String,
          signalingUrl: compact['s'] as String,
          turnControlUrl: compact['t'] as String,
          eventIngestionUrl: compact['e'] as String,
        ),
      ),
    );
  }

  // ── Link builders ──────────────────────────────────────────────────────────

  /// Compressed https:// link via GitHub Pages (satyabratanayak.github.io/c/).
  /// ~348 chars — fits WhatsApp's URL auto-link limit.
  /// TinyURL shortens this further to ~28 chars as primary share method.
  String toDeepLink() =>
      '${AppConstants.shareBaseUrl}?data=${_toCompressedBase64()}';
}
