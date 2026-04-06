import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:avcall/features/meeting/bloc/call_bloc.dart';
import 'package:avcall/features/meeting/bloc/call_event.dart';
import 'package:avcall/features/meeting/bloc/call_state.dart';
import 'package:avcall/features/meeting/models/meeting_models.dart';
import 'package:avcall/features/meeting/services/chime_service.dart';

// ─── Mock ─────────────────────────────────────────────────────────────────────

class MockChimeService extends Mock implements ChimeService {}

// ─── Fixtures ─────────────────────────────────────────────────────────────────

final _meeting = MeetingInfo(
  meetingId:   'test-meeting-id',
  mediaRegion: 'ap-southeast-1',
  mediaPlacement: const MediaPlacement(
    audioHostUrl:      'https://audio.example.com',
    audioFallbackUrl:  'https://fallback.example.com',
    signalingUrl:      'https://signaling.example.com',
    turnControlUrl:    'https://turn.example.com',
    eventIngestionUrl: 'https://events.example.com',
  ),
);

const _attendee = AttendeeInfo(
  attendeeId:     'attendee-local-001',
  joinToken:      'token-abc',
  externalUserId: 'user-agent',
);

CallJoinRequested _joinEvent() => CallJoinRequested(
      meeting:  _meeting,
      attendee: _attendee,
      role:     'Agent',
    );

// ─── Permission channel mock ──────────────────────────────────────────────────
//
// permission_handler uses MethodChannel('flutter.baseflow.com/permissions/methods').
// In the test environment there is no native side, so we intercept calls and
// return PermissionStatus.granted (int value = 1) for every permission.

void _mockPermissionsGranted() {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
    const MethodChannel('flutter.baseflow.com/permissions/methods'),
    (MethodCall call) async {
      switch (call.method) {
        case 'requestPermissions':
          // Arguments is a List<int> of permission ints.
          // Return {permissionInt: 1} (1 = granted) for each.
          final perms = call.arguments as List<dynamic>;
          return {for (final p in perms) p as int: 1};
        case 'checkPermissionStatus':
          return 1; // granted
        case 'shouldShowRequestPermissionRationale':
          return false;
        default:
          return null;
      }
    },
  );
}

// ─── Tests ────────────────────────────────────────────────────────────────────

void main() {
  // ServicesBinding is needed by permission_handler (MethodChannel).
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockChimeService mockChime;
  late StreamController<ChimeEvent> chimeStream;

  setUpAll(() {
    registerFallbackValue(_meeting);
    registerFallbackValue(_attendee);
  });

  setUp(() {
    mockChime   = MockChimeService();
    chimeStream = StreamController<ChimeEvent>.broadcast();

    when(() => mockChime.events).thenAnswer((_) => chimeStream.stream);
    when(() => mockChime.startListening()).thenReturn(null);
    when(() => mockChime.joinMeeting(any(), any())).thenAnswer((_) async {});
    when(() => mockChime.leaveMeeting()).thenAnswer((_) async {});
    when(() => mockChime.muteMic()).thenAnswer((_) async {});
    when(() => mockChime.unmuteMic()).thenAnswer((_) async {});
    when(() => mockChime.setSpeaker(any())).thenAnswer((_) async {});
    when(() => mockChime.dispose()).thenReturn(null);

    _mockPermissionsGranted();
  });

  tearDown(() async {
    await chimeStream.close();
  });

  // ── Initial state ─────────────────────────────────────────────────────────

  group('initial state', () {
    test('is idle with no error, no log, camera off', () {
      final bloc = CallBloc(chimeService: mockChime);
      expect(bloc.state.status,       CallStatus.idle);
      expect(bloc.state.muted,        isFalse);
      expect(bloc.state.cameraOn,     isFalse);
      expect(bloc.state.log,          isEmpty);
      expect(bloc.state.errorMessage, isNull);
      bloc.close();
    });
  });

  // ── SDK event: onAudioSessionStarted → connected ──────────────────────────

  group('SDK event: onAudioSessionStarted', () {
    blocTest<CallBloc, CallState>(
      'transitions to connected and clears any previous error',
      build: () => CallBloc(chimeService: mockChime),
      act: (bloc) async {
        bloc.add(_joinEvent());
        await Future.delayed(const Duration(milliseconds: 150));
        chimeStream.add(ChimeEvent(type: 'onAudioSessionStarted', data: const {}));
        await Future.delayed(const Duration(milliseconds: 50));
      },
      expect: () => contains(
        isA<CallState>()
            .having((s) => s.status,       'status',       CallStatus.connected)
            .having((s) => s.errorMessage, 'errorMessage', isNull),
      ),
    );
  });

  // ── SDK event: onAudioSessionDropped → reconnecting ───────────────────────

  group('SDK event: onAudioSessionDropped', () {
    blocTest<CallBloc, CallState>(
      'transitions to reconnecting',
      build: () => CallBloc(chimeService: mockChime),
      act: (bloc) async {
        bloc.add(_joinEvent());
        await Future.delayed(const Duration(milliseconds: 150));
        chimeStream.add(ChimeEvent(type: 'onAudioSessionDropped', data: const {}));
        await Future.delayed(const Duration(milliseconds: 50));
      },
      expect: () => contains(
        isA<CallState>().having((s) => s.status, 'status', CallStatus.reconnecting),
      ),
    );
  });

  // ── SDK event: onAudioSessionStopped → disconnected ──────────────────────

  group('SDK event: onAudioSessionStopped', () {
    blocTest<CallBloc, CallState>(
      'transitions to disconnected when not auto-reconnecting',
      build: () => CallBloc(chimeService: mockChime),
      act: (bloc) async {
        bloc.add(_joinEvent());
        await Future.delayed(const Duration(milliseconds: 150));
        chimeStream.add(ChimeEvent(type: 'onAudioSessionStopped', data: const {}));
        await Future.delayed(const Duration(milliseconds: 50));
      },
      expect: () => contains(
        isA<CallState>().having((s) => s.status, 'status', CallStatus.disconnected),
      ),
    );
  });

  // ── SDK event: onAttendeesJoined → remoteStatus = joined ─────────────────

  group('SDK event: onAttendeesJoined', () {
    blocTest<CallBloc, CallState>(
      'sets remoteStatus to joined for a non-local attendeeId',
      build: () => CallBloc(chimeService: mockChime),
      act: (bloc) async {
        bloc.add(_joinEvent());
        await Future.delayed(const Duration(milliseconds: 150));
        chimeStream.add(ChimeEvent(
          type: 'onAttendeesJoined',
          data: const {'attendeeId': 'remote-attendee-999'},
        ));
        await Future.delayed(const Duration(milliseconds: 50));
      },
      expect: () => contains(
        isA<CallState>().having(
          (s) => s.remoteStatus, 'remoteStatus', RemoteParticipantStatus.joined,
        ),
      ),
    );
  });

  // ── SDK event: onAttendeesLeft → remoteStatus = left + reset metrics ──────

  group('SDK event: onAttendeesLeft', () {
    blocTest<CallBloc, CallState>(
      'sets remoteStatus to left and resets networkQuality + remoteVolumeLevel',
      build: () => CallBloc(chimeService: mockChime),
      act: (bloc) async {
        bloc.add(_joinEvent());
        await Future.delayed(const Duration(milliseconds: 150));
        chimeStream.add(ChimeEvent(type: 'onAttendeesLeft', data: const {}));
        await Future.delayed(const Duration(milliseconds: 50));
      },
      expect: () => contains(
        isA<CallState>()
            .having((s) => s.remoteStatus,     'remoteStatus',     RemoteParticipantStatus.left)
            .having((s) => s.networkQuality,    'networkQuality',   '—')
            .having((s) => s.remoteVolumeLevel, 'remoteVolumeLevel', '—'),
      ),
    );
  });

  // ── SDK event: onVolumeChanged → remoteVolumeLevel ────────────────────────

  group('SDK event: onVolumeChanged', () {
    blocTest<CallBloc, CallState>(
      'maps "High" volume for a remote attendeeId',
      build: () => CallBloc(chimeService: mockChime),
      act: (bloc) async {
        bloc.add(_joinEvent());
        await Future.delayed(const Duration(milliseconds: 150));
        chimeStream.add(ChimeEvent(
          type: 'onVolumeChanged',
          data: const {'attendeeId': 'remote-999', 'volume': 'High'},
        ));
        await Future.delayed(const Duration(milliseconds: 50));
      },
      expect: () => contains(
        isA<CallState>().having(
          (s) => s.remoteVolumeLevel, 'remoteVolumeLevel', 'High',
        ),
      ),
    );

    blocTest<CallBloc, CallState>(
      'does not update remoteVolumeLevel for the local attendeeId',
      build: () => CallBloc(chimeService: mockChime),
      act: (bloc) async {
        bloc.add(_joinEvent());
        await Future.delayed(const Duration(milliseconds: 150));
        chimeStream.add(ChimeEvent(
          type: 'onVolumeChanged',
          // Same ID as _attendee.attendeeId → local → must be ignored.
          data: const {'attendeeId': 'attendee-local-001', 'volume': 'Highest'},
        ));
        await Future.delayed(const Duration(milliseconds: 50));
      },
      verify: (bloc) {
        expect(bloc.state.remoteVolumeLevel, equals('—'));
      },
    );
  });

  // ── SDK event: onSignalStrengthChanged → networkQuality ──────────────────

  group('SDK event: onSignalStrengthChanged', () {
    for (final entry in const {'High': 'Good', 'Low': 'Low'}.entries) {
      blocTest<CallBloc, CallState>(
        'maps "${entry.key}" → "${entry.value}"',
        build: () => CallBloc(chimeService: mockChime),
        act: (bloc) async {
          bloc.add(_joinEvent());
          await Future.delayed(const Duration(milliseconds: 150));
          chimeStream.add(ChimeEvent(
            type: 'onSignalStrengthChanged',
            data: {'attendeeId': 'remote-999', 'signalStrength': entry.key},
          ));
          await Future.delayed(const Duration(milliseconds: 50));
        },
        expect: () => contains(
          isA<CallState>().having(
            (s) => s.networkQuality, 'networkQuality', entry.value,
          ),
        ),
      );
    }
  });

  // ── SDK event: onVideoTileAdded ───────────────────────────────────────────

  group('SDK event: onVideoTileAdded', () {
    blocTest<CallBloc, CallState>(
      'sets remoteTileId for a remote tile',
      build: () => CallBloc(chimeService: mockChime),
      act: (bloc) async {
        bloc.add(_joinEvent());
        await Future.delayed(const Duration(milliseconds: 150));
        chimeStream.add(ChimeEvent(
          type: 'onVideoTileAdded',
          data: const {'tileId': 42, 'isLocalTile': false},
        ));
        await Future.delayed(const Duration(milliseconds: 50));
      },
      expect: () => contains(
        isA<CallState>().having((s) => s.remoteTileId, 'remoteTileId', 42),
      ),
    );

    blocTest<CallBloc, CallState>(
      'sets localTileId for a local tile',
      build: () => CallBloc(chimeService: mockChime),
      act: (bloc) async {
        bloc.add(_joinEvent());
        await Future.delayed(const Duration(milliseconds: 150));
        chimeStream.add(ChimeEvent(
          type: 'onVideoTileAdded',
          data: const {'tileId': 7, 'isLocalTile': true},
        ));
        await Future.delayed(const Duration(milliseconds: 50));
      },
      expect: () => contains(
        isA<CallState>().having((s) => s.localTileId, 'localTileId', 7),
      ),
    );
  });

  // ── CallLeaveRequested ────────────────────────────────────────────────────

  group('CallLeaveRequested', () {
    blocTest<CallBloc, CallState>(
      'emits disconnected and appends meeting.leaving to log',
      build: () => CallBloc(chimeService: mockChime),
      seed:  () => const CallState(status: CallStatus.connected),
      act:   (bloc) => bloc.add(const CallLeaveRequested()),
      wait:  const Duration(milliseconds: 100),
      expect: () => [
        isA<CallState>().having(
          (s) => s.log.first.type, 'log.first.type', 'meeting.leaving',
        ),
        isA<CallState>().having(
          (s) => s.status, 'status', CallStatus.disconnected,
        ),
      ],
    );
  });

  // ── CallToggleMuteRequested ───────────────────────────────────────────────

  group('CallToggleMuteRequested', () {
    blocTest<CallBloc, CallState>(
      'toggles muted false → true',
      build: () => CallBloc(chimeService: mockChime),
      seed:  () => const CallState(status: CallStatus.connected, muted: false),
      act:   (bloc) => bloc.add(const CallToggleMuteRequested()),
      expect: () => [isA<CallState>().having((s) => s.muted, 'muted', isTrue)],
    );

    blocTest<CallBloc, CallState>(
      'toggles muted true → false',
      build: () => CallBloc(chimeService: mockChime),
      seed:  () => const CallState(status: CallStatus.connected, muted: true),
      act:   (bloc) => bloc.add(const CallToggleMuteRequested()),
      expect: () => [isA<CallState>().having((s) => s.muted, 'muted', isFalse)],
    );
  });

  // ── CallJoinRequested — SDK joinMeeting throws ────────────────────────────

  group('CallJoinRequested — SDK error', () {
    blocTest<CallBloc, CallState>(
      'emits failed with errorMessage when joinMeeting throws',
      build: () {
        when(() => mockChime.joinMeeting(any(), any()))
            .thenThrow(Exception('SDK join error'));
        return CallBloc(chimeService: mockChime);
      },
      act:  (bloc) => bloc.add(_joinEvent()),
      wait: const Duration(milliseconds: 200),
      expect: () => contains(
        isA<CallState>()
            .having((s) => s.status,       'status',       CallStatus.failed)
            .having((s) => s.errorMessage, 'errorMessage', isNotNull),
      ),
    );
  });
}
