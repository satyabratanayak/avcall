import 'package:avcall/core/constants/app_strings.dart';
import 'package:avcall/features/meeting/bloc/call_bloc.dart';
import 'package:avcall/features/meeting/bloc/call_event.dart';
import 'package:avcall/features/meeting/bloc/call_state.dart';
import 'package:avcall/features/meeting/widgets/diagnostics_sheet.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockCallBloc extends MockBloc<CallEvent, CallState>
    implements CallBloc {}

void main() {
  late _MockCallBloc bloc;

  const kMeetingId = 'mtg-abc-123';
  const kAttendeeId = 'att-xyz-789';

  const kState = CallState(
    status: CallStatus.connected,
    muted: false,
    speakerOn: true,
    cameraOn: true,
    networkQuality: 'Good',
    remoteVolumeLevel: 'High',
    reconnectCount: 1,
  );

  setUp(() {
    bloc = _MockCallBloc();
    when(() => bloc.state).thenReturn(kState);
    whenListen(bloc, Stream.value(kState), initialState: kState);
  });

  // Wraps DiagnosticsSheet in a BlocProvider so context.watch<CallBloc> works.
  Widget buildSubject({String role = AppStrings.roleAgent}) => MaterialApp(
    theme: ThemeData(splashFactory: NoSplash.splashFactory),
    home: BlocProvider<CallBloc>.value(
      value: bloc,
      child: Scaffold(
        body: SingleChildScrollView(
          child: DiagnosticsSheet(
            meetingId: kMeetingId,
            role: role,
            localAttendeeId: kAttendeeId,
          ),
        ),
      ),
    ),
  );

  group('DiagnosticsSheet — structure', () {
    testWidgets('renders the Diagnostics title', (tester) async {
      await tester.pumpWidget(buildSubject());
      expect(find.text(AppStrings.diagnosticsTitle), findsOneWidget);
    });

    testWidgets('renders all diagnostic row labels', (tester) async {
      await tester.pumpWidget(buildSubject());
      for (final label in [
        AppStrings.diagStatus,
        AppStrings.diagMuted,
        AppStrings.diagSpeaker,
        AppStrings.diagCamera,
        AppStrings.diagNetworkQuality,
        AppStrings.diagRemoteVolume,
        AppStrings.diagRemoteTile,
        AppStrings.diagReconnects,
        AppStrings.diagMeetingId,
      ]) {
        expect(
          find.text(label),
          findsOneWidget,
          reason: 'Expected row label "$label"',
        );
      }
    });
  });

  group('DiagnosticsSheet — live values', () {
    testWidgets('shows meeting ID', (tester) async {
      await tester.pumpWidget(buildSubject());
      expect(find.text(kMeetingId), findsOneWidget);
    });

    testWidgets('shows local attendee ID', (tester) async {
      await tester.pumpWidget(buildSubject());
      expect(find.text(kAttendeeId), findsOneWidget);
    });

    testWidgets('shows status label from Bloc state', (tester) async {
      await tester.pumpWidget(buildSubject());
      expect(find.text('Connected'), findsOneWidget);
    });

    testWidgets('shows network quality from Bloc state', (tester) async {
      await tester.pumpWidget(buildSubject());
      expect(find.text('Good'), findsOneWidget);
    });

    testWidgets('shows remote volume from Bloc state', (tester) async {
      await tester.pumpWidget(buildSubject());
      expect(find.text('High'), findsOneWidget);
    });

    testWidgets('shows reconnect count from Bloc state', (tester) async {
      await tester.pumpWidget(buildSubject());
      expect(find.text('1'), findsOneWidget);
    });
  });

  group('DiagnosticsSheet — role-specific label', () {
    testWidgets('shows Agent ID label when role is Agent', (tester) async {
      await tester.pumpWidget(buildSubject(role: AppStrings.roleAgent));
      expect(find.text(AppStrings.diagAgentId), findsOneWidget);
      expect(find.text(AppStrings.diagClientId), findsNothing);
    });

    testWidgets('shows Client ID label when role is Client', (tester) async {
      await tester.pumpWidget(buildSubject(role: AppStrings.roleClient));
      expect(find.text(AppStrings.diagClientId), findsOneWidget);
      expect(find.text(AppStrings.diagAgentId), findsNothing);
    });
  });

  group('DiagnosticsSheet — copy button', () {
    testWidgets('shows "Copy" label initially', (tester) async {
      await tester.pumpWidget(buildSubject());
      expect(find.text('Copy'), findsOneWidget);
      expect(find.text('Copied'), findsNothing);
    });

    testWidgets('flips to "Copied" immediately after tap', (tester) async {
      await tester.pumpWidget(buildSubject());
      await tester.tap(find.text('Copy'));
      await tester.pump();
      expect(find.text('Copied'), findsOneWidget);
    });

    testWidgets('reverts back to "Copy" after the 2-second reset timer', (
      tester,
    ) async {
      await tester.pumpWidget(buildSubject());
      await tester.tap(find.text('Copy'));
      await tester.pump(); // process tap → _copied = true
      expect(find.text('Copied'), findsOneWidget);
      // Fire the 2-second reset timer.
      await tester.pump(const Duration(seconds: 2));
      // Let the 200ms AnimatedSwitcher fade fully complete.
      await tester.pumpAndSettle();
      expect(find.text('Copy'), findsOneWidget);
      expect(find.text('Copied'), findsNothing);
    });

    testWidgets('second tap while "Copied" is shown does nothing', (
      tester,
    ) async {
      await tester.pumpWidget(buildSubject());
      await tester.tap(find.text('Copy'));
      await tester.pump();
      expect(find.text('Copied'), findsOneWidget);
      // The guard `if (_copied) return` prevents double-dispatch.
      await tester.tap(find.text('Copied'));
      await tester.pump();
      expect(find.text('Copied'), findsOneWidget);
    });
  });
}
