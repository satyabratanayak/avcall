import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:avcall/features/meeting/screens/agent_screen.dart';

/// Widget smoke tests for AgentScreen.
///
/// These tests do NOT make real network calls or require platform channels.
/// They verify that the screen renders correctly and that key UI elements
/// are present in the initial state.
void main() {
  // ── Test helpers ─────────────────────────────────────────────────────────────

  // NoSplash.splashFactory prevents Flutter from loading the InkSparkle GLSL
  // shader ('shaders/ink_sparkle.frag'), which cannot be compiled in the test
  // runner environment and causes a spurious asset-decode exception when
  // tester.pump() fast-forwards past button-tap ripple frames.
  Widget buildSubject() => MaterialApp(
        theme: ThemeData(splashFactory: NoSplash.splashFactory),
        home: const AgentScreen(),
      );

  // ── Render ───────────────────────────────────────────────────────────────────

  group('AgentScreen — initial render', () {
    testWidgets('mounts without throwing', (tester) async {
      await tester.pumpWidget(buildSubject());
      // Allow SharedPreferences to load call history (no-op in test environment).
      await tester.pump();
      // No exception thrown — test passes.
    });

    testWidgets('shows the Agent role badge or page title', (tester) async {
      await tester.pumpWidget(buildSubject());
      await tester.pump();

      // Either the page title text or a badge containing "Agent" must be present.
      final agentFinder = find.textContaining('Agent', findRichText: true);
      expect(agentFinder, findsAtLeastNWidgets(1));
    });

    testWidgets('shows a Create Meeting button in initial state', (tester) async {
      await tester.pumpWidget(buildSubject());
      await tester.pump();

      // The Create Meeting button must be visible before any API call.
      expect(find.textContaining('Create Meeting', findRichText: true),
          findsAtLeastNWidgets(1));
    });

    testWidgets('Create Meeting button is enabled (not loading) on first render',
        (tester) async {
      await tester.pumpWidget(buildSubject());
      await tester.pump();

      // Find the ElevatedButton that contains "Create Meeting".
      final buttons = tester.widgetList<ElevatedButton>(
        find.byType(ElevatedButton),
      );
      // At least one ElevatedButton must exist and be enabled.
      expect(buttons.any((b) => b.onPressed != null), isTrue);
    });

    testWidgets('does NOT show an error banner initially', (tester) async {
      await tester.pumpWidget(buildSubject());
      await tester.pump();

      // No red error text should be visible on a fresh load.
      // We check for the ErrorBanner widget specifically.
      // If the import path changes, update this type reference.
      expect(find.byKey(const ValueKey('agent_error_banner')), findsNothing);
    });
  });

  // ── Loading state ─────────────────────────────────────────────────────────────

  group('AgentScreen — loading indicator', () {
    testWidgets('shows CircularProgressIndicator when tapping Create Meeting',
        (tester) async {
      await tester.pumpWidget(buildSubject());
      await tester.pump();

      // Tap the Create Meeting button.
      await tester.tap(find.textContaining('Create Meeting', findRichText: true).first);

      // pump() once — the setState for _loading = true should have run,
      // but the async API call has not completed yet (no network in tests).
      await tester.pump();

      // A CircularProgressIndicator must be visible while loading.
      expect(find.byType(CircularProgressIndicator), findsAtLeastNWidgets(1));

      // Advance time past the Dio connection timeout (15 s) so the pending
      // async chain resolves and the widget can be torn down cleanly.
      // Without this, the test runner flags a pending timer violation.
      await tester.pump(const Duration(seconds: 16));
    });
  });
}
