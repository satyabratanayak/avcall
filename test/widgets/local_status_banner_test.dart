import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:avcall/features/meeting/widgets/local_status_banner.dart';

void main() {
  // Helper — wraps the widget in a minimal app so it can render.
  Widget buildSubject({
    IconData     icon         = Icons.info_outline_rounded,
    String       message      = 'Test message',
    Color        color        = Colors.blue,
    bool         showSpinner  = false,
    VoidCallback? onRetry,
    String       retryLabel   = 'Retry',
    VoidCallback? onDismiss,
  }) =>
      MaterialApp(
        theme: ThemeData(splashFactory: NoSplash.splashFactory),
        home: Scaffold(
          body: LocalStatusBanner(
            icon:        icon,
            message:     message,
            color:       color,
            showSpinner: showSpinner,
            onRetry:     onRetry,
            retryLabel:  retryLabel,
            onDismiss:   onDismiss,
          ),
        ),
      );

  group('LocalStatusBanner — content', () {
    testWidgets('renders the message text', (tester) async {
      await tester.pumpWidget(buildSubject(message: 'Camera access denied.'));
      expect(find.text('Camera access denied.'), findsOneWidget);
    });

    testWidgets('renders the icon when showSpinner is false', (tester) async {
      await tester.pumpWidget(
          buildSubject(icon: Icons.error_outline_rounded, showSpinner: false));
      expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('renders a spinner and no icon when showSpinner is true',
        (tester) async {
      await tester.pumpWidget(buildSubject(showSpinner: true));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      // The icon is replaced by the spinner — no icon widget should be present.
      expect(find.byIcon(Icons.info_outline_rounded), findsNothing);
    });
  });

  group('LocalStatusBanner — retry button', () {
    testWidgets('shows retry button with custom label when onRetry provided',
        (tester) async {
      await tester.pumpWidget(
          buildSubject(onRetry: () {}, retryLabel: 'Settings'));
      expect(find.text('Settings'), findsOneWidget);
    });

    testWidgets('calls onRetry when retry button is tapped', (tester) async {
      bool tapped = false;
      await tester.pumpWidget(
          buildSubject(onRetry: () => tapped = true, retryLabel: 'Settings'));
      await tester.tap(find.text('Settings'));
      expect(tapped, isTrue);
    });

    testWidgets('does not show retry button when onRetry is null',
        (tester) async {
      await tester.pumpWidget(buildSubject());
      // Default retryLabel is 'Retry'; no button should be rendered.
      expect(find.text('Retry'), findsNothing);
    });
  });

  group('LocalStatusBanner — dismiss button', () {
    testWidgets('shows ✕ icon when onDismiss is provided', (tester) async {
      await tester.pumpWidget(buildSubject(onDismiss: () {}));
      expect(find.byIcon(Icons.close_rounded), findsOneWidget);
    });

    testWidgets('calls onDismiss when ✕ is tapped', (tester) async {
      bool dismissed = false;
      await tester.pumpWidget(
          buildSubject(onDismiss: () => dismissed = true));
      await tester.tap(find.byIcon(Icons.close_rounded));
      expect(dismissed, isTrue);
    });

    testWidgets('does not show ✕ icon when onDismiss is null', (tester) async {
      await tester.pumpWidget(buildSubject());
      expect(find.byIcon(Icons.close_rounded), findsNothing);
    });
  });
}
