import 'package:avcall/core/constants/app_strings.dart';
import 'package:avcall/features/meeting/bloc/call_bloc.dart';
import 'package:avcall/features/meeting/bloc/call_event.dart';
import 'package:avcall/features/meeting/bloc/call_state.dart';
import 'package:avcall/features/meeting/widgets/top_banner_zone.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockCallBloc extends MockBloc<CallEvent, CallState>
    implements CallBloc {}

void main() {
  late _MockCallBloc bloc;

  setUp(() => bloc = _MockCallBloc());

  // Builds a minimal app with a BlocProvider so TopBannerZone can context.watch.
  Widget buildSubject({
    String? toastMsg,
    Color toastColor = Colors.black87,
    String? cameraWarning,
    VoidCallback? onDismissCameraWarning,
    String remoteRole = 'Client',
    CallState state = const CallState(),
  }) {
    when(() => bloc.state).thenReturn(state);
    whenListen(bloc, Stream.value(state), initialState: state);

    return MaterialApp(
      theme: ThemeData(splashFactory: NoSplash.splashFactory),
      home: BlocProvider<CallBloc>.value(
        value: bloc,
        child: Scaffold(
          body: TopBannerZone(
            toastMsg: toastMsg,
            toastColor: toastColor,
            cameraWarning: cameraWarning,
            onDismissCameraWarning: onDismissCameraWarning,
            remoteRole: remoteRole,
          ),
        ),
      ),
    );
  }

  group('TopBannerZone — idle (nothing to show)', () {
    testWidgets(
      'renders nothing when no toast, no warning, and state is idle',
      (tester) async {
        await tester.pumpWidget(buildSubject());
        await tester.pump();
        // No banner text from any priority level should be visible.
        expect(find.textContaining('Reconnecting'), findsNothing);
        expect(find.textContaining('Camera'), findsNothing);
        expect(find.textContaining('left the call'), findsNothing);
        expect(find.textContaining('reconnecting…'), findsNothing);
      },
    );
  });

  group('TopBannerZone — priority 1: toast', () {
    testWidgets('shows toast message', (tester) async {
      await tester.pumpWidget(
        buildSubject(toastMsg: AppStrings.linkCopiedSnack),
      );
      expect(find.text(AppStrings.linkCopiedSnack), findsOneWidget);
    });

    testWidgets('toast takes priority over camera warning', (tester) async {
      await tester.pumpWidget(
        buildSubject(
          toastMsg: AppStrings.linkCopiedSnack,
          cameraWarning: 'Camera denied.',
        ),
      );
      expect(find.text(AppStrings.linkCopiedSnack), findsOneWidget);
      expect(find.text('Camera denied.'), findsNothing);
    });

    testWidgets('toast takes priority over reconnecting Bloc state', (
      tester,
    ) async {
      await tester.pumpWidget(
        buildSubject(
          toastMsg: AppStrings.linkCopiedSnack,
          state: const CallState(status: CallStatus.reconnecting),
        ),
      );
      await tester.pump();
      expect(find.text(AppStrings.linkCopiedSnack), findsOneWidget);
      expect(find.textContaining('Reconnecting'), findsNothing);
    });
  });

  group('TopBannerZone — priority 2: reconnecting', () {
    testWidgets('shows reconnecting banner with spinner', (tester) async {
      await tester.pumpWidget(
        buildSubject(state: const CallState(status: CallStatus.reconnecting)),
      );
      await tester.pump();
      expect(find.textContaining('Reconnecting'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('shows attempt counter when reconnectCount > 0', (
      tester,
    ) async {
      await tester.pumpWidget(
        buildSubject(
          state: const CallState(
            status: CallStatus.reconnecting,
            reconnectCount: 2,
          ),
        ),
      );
      await tester.pump();
      expect(find.textContaining('attempt 2/'), findsOneWidget);
    });
  });

  group('TopBannerZone — priority 3: failed', () {
    testWidgets('shows error message and Retry button', (tester) async {
      await tester.pumpWidget(
        buildSubject(
          state: const CallState(
            status: CallStatus.failed,
            errorMessage: 'Connection timed out.',
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Connection timed out.'), findsOneWidget);
      expect(find.text(AppStrings.btnRetry), findsOneWidget);
    });

    testWidgets('does not show failed banner when errorMessage is null', (
      tester,
    ) async {
      await tester.pumpWidget(
        buildSubject(state: const CallState(status: CallStatus.failed)),
      );
      await tester.pump();
      expect(find.text(AppStrings.btnRetry), findsNothing);
    });
  });

  group('TopBannerZone — priority 4: camera warning', () {
    testWidgets('shows camera warning with Settings button and ✕', (
      tester,
    ) async {
      await tester.pumpWidget(
        buildSubject(
          cameraWarning: 'Camera access denied.',
          onDismissCameraWarning: () {},
        ),
      );
      expect(find.text('Camera access denied.'), findsOneWidget);
      expect(find.text('Settings'), findsOneWidget);
      expect(find.byIcon(Icons.close_rounded), findsOneWidget);
    });

    testWidgets('dismiss callback fires when ✕ is tapped', (tester) async {
      bool dismissed = false;
      await tester.pumpWidget(
        buildSubject(
          cameraWarning: 'Camera access denied.',
          onDismissCameraWarning: () => dismissed = true,
        ),
      );
      await tester.tap(find.byIcon(Icons.close_rounded));
      expect(dismissed, isTrue);
    });
  });

  group('TopBannerZone — priority 5: remote status', () {
    testWidgets('shows "left the call" banner when remoteStatus is left', (
      tester,
    ) async {
      await tester.pumpWidget(
        buildSubject(
          remoteRole: 'Agent',
          state: const CallState(remoteStatus: RemoteParticipantStatus.left),
        ),
      );
      await tester.pump();
      expect(find.text('Agent left the call'), findsOneWidget);
    });

    testWidgets(
      'shows "is reconnecting" banner when remoteStatus is reconnecting',
      (tester) async {
        await tester.pumpWidget(
          buildSubject(
            remoteRole: 'Agent',
            state: const CallState(
              remoteStatus: RemoteParticipantStatus.reconnecting,
            ),
          ),
        );
        await tester.pump();
        expect(find.text('Agent is reconnecting…'), findsOneWidget);
      },
    );
  });
}
