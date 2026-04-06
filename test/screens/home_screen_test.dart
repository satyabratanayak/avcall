import 'package:avcall/core/constants/app_strings.dart';
import 'package:avcall/features/home/home_screen.dart';
import 'package:avcall/features/meeting/screens/agent_screen.dart';
import 'package:avcall/features/meeting/screens/client_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // app_links calls a MethodChannel to fetch the initial deep link URI.
  // Return null (no pending link) so HomeScreen.initState completes cleanly.
  // The EventChannel stream (uriLinkStream) produces no events in tests by
  // default — Flutter's test binding returns null for unregistered channels.
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.llfbandit.app_links/messages'),
          (_) async => null,
        );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.llfbandit.app_links/messages'),
          null,
        );
  });

  Widget buildSubject() => MaterialApp(
    theme: ThemeData(splashFactory: NoSplash.splashFactory),
    home: const HomeScreen(),
  );

  // ── Initial render ──────────────────────────────────────────────────────────

  group('HomeScreen — initial render', () {
    testWidgets('mounts without throwing', (tester) async {
      await tester.pumpWidget(buildSubject());
      await tester.pump(); // settle async _initDeepLinks
      expect(find.byType(HomeScreen), findsOneWidget);
    });

    testWidgets('shows app brand name', (tester) async {
      await tester.pumpWidget(buildSubject());
      expect(find.text(AppStrings.appName), findsOneWidget);
    });

    testWidgets('shows Agent role card', (tester) async {
      await tester.pumpWidget(buildSubject());
      expect(find.text(AppStrings.roleAgent), findsOneWidget);
    });

    testWidgets('shows Client role card', (tester) async {
      await tester.pumpWidget(buildSubject());
      expect(find.text(AppStrings.roleClient), findsOneWidget);
    });

    testWidgets('shows Agent subtitle', (tester) async {
      await tester.pumpWidget(buildSubject());
      expect(find.textContaining('invite link'), findsWidgets);
    });

    testWidgets('shows footer text', (tester) async {
      await tester.pumpWidget(buildSubject());
      expect(find.text(AppStrings.appFooter), findsOneWidget);
    });
  });

  // ── Navigation ──────────────────────────────────────────────────────────────

  group('HomeScreen — navigation', () {
    testWidgets('tapping Agent card pushes AgentScreen', (tester) async {
      await tester.pumpWidget(buildSubject());
      await tester.tap(find.text(AppStrings.roleAgent));
      // One pump starts the push; a short advance lets the route settle
      // without draining the AgentScreen API timer (avoids pending-timer
      // warning from the 15 s Dio timeout).
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(AgentScreen), findsOneWidget);
    });

    testWidgets('tapping Client card pushes ClientScreen', (tester) async {
      await tester.pumpWidget(buildSubject());
      await tester.tap(find.text(AppStrings.roleClient));
      await tester.pumpAndSettle(); // ClientScreen makes no API call on mount
      expect(find.byType(ClientScreen), findsOneWidget);
    });
  });
}
