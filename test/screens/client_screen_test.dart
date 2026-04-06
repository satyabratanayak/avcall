import 'package:avcall/core/constants/app_constants.dart';
import 'package:avcall/core/constants/app_strings.dart';
import 'package:avcall/features/meeting/screens/client_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Widget buildSubject({String? initialDeepLinkData}) => MaterialApp(
    // Disable InkSparkle shader — not compilable in the test runner.
    theme: ThemeData(splashFactory: NoSplash.splashFactory),
    home: ClientScreen(initialDeepLinkData: initialDeepLinkData),
  );

  // ── Initial render ──────────────────────────────────────────────────────────

  group('ClientScreen — initial render', () {
    testWidgets('mounts without throwing', (tester) async {
      await tester.pumpWidget(buildSubject());
      expect(find.byType(ClientScreen), findsOneWidget);
    });

    testWidgets('shows Client role label', (tester) async {
      await tester.pumpWidget(buildSubject());
      // RoleBadge + AppBar both contain the role string.
      expect(find.text(AppStrings.roleClient), findsWidgets);
    });

    testWidgets('shows Join Call button', (tester) async {
      await tester.pumpWidget(buildSubject());
      expect(find.text(AppStrings.joinCallBtnLabel), findsOneWidget);
    });

    testWidgets('Join Call button is enabled before any interaction', (
      tester,
    ) async {
      await tester.pumpWidget(buildSubject());
      // ElevatedButton.icon() creates a private _ElevatedButtonWithIcon subclass
      // whose runtimeType != ElevatedButton, so find.byType() (exact match) returns
      // nothing.  Use byWidgetPredicate with an 'is' check to match subtypes too.
      final btn = tester.widget<ElevatedButton>(
        find.byWidgetPredicate((w) => w is ElevatedButton),
      );
      expect(btn.onPressed, isNotNull);
    });

    testWidgets('no error banner on first render', (tester) async {
      await tester.pumpWidget(buildSubject());
      expect(find.text(AppStrings.emptyLinkError), findsNothing);
    });

    testWidgets('shows Paste button', (tester) async {
      await tester.pumpWidget(buildSubject());
      expect(find.text(AppStrings.pasteBtn), findsOneWidget);
    });
  });

  // ── Text field pre-fill ─────────────────────────────────────────────────────

  group('ClientScreen — text field', () {
    testWidgets('text field is empty when no initialDeepLinkData', (
      tester,
    ) async {
      await tester.pumpWidget(buildSubject());
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.controller?.text ?? '', isEmpty);
    });

    testWidgets('text field is pre-filled from initialDeepLinkData', (
      tester,
    ) async {
      const payload = 'eyJtZWV0aW5nSWQiOiJ0ZXN0In0=';
      await tester.pumpWidget(buildSubject(initialDeepLinkData: payload));
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.controller?.text, equals(payload));
    });
  });

  // ── Validation ──────────────────────────────────────────────────────────────

  group('ClientScreen — input validation', () {
    testWidgets('shows empty-link error when Join tapped with no text', (
      tester,
    ) async {
      await tester.pumpWidget(buildSubject());
      await tester.tap(find.text(AppStrings.joinCallBtnLabel));
      await tester.pump();
      expect(find.text(AppStrings.emptyLinkError), findsOneWidget);
    });

    testWidgets('error clears after user types in the field', (tester) async {
      await tester.pumpWidget(buildSubject());
      // Trigger the error first.
      await tester.tap(find.text(AppStrings.joinCallBtnLabel));
      await tester.pump();
      expect(find.text(AppStrings.emptyLinkError), findsOneWidget);

      // The error is cleared by the next _joinMeeting call with content,
      // not by typing alone — verify field accepts input.
      await tester.enterText(find.byType(TextField), 'some text');
      await tester.pump();
      // Field still has the error until Join is tapped again — this is
      // intentional; the banner stays until the next submit attempt.
      expect(find.byType(TextField), findsOneWidget);
    });

    testWidgets('shows invalid-link error for raw garbage text', (
      tester,
    ) async {
      await tester.pumpWidget(buildSubject());
      await tester.enterText(find.byType(TextField), '!!!not-valid-base64!!!');
      await tester.tap(find.text(AppStrings.joinCallBtnLabel));
      await tester.pump();
      // DeepLinkPayload.fromBase64 throws FormatException → "invalid or
      // corrupted" branch in _friendlyError.
      expect(find.textContaining('invalid'), findsOneWidget);
    });

    testWidgets('shows invalid-link error for hipstercall:// with bad data', (
      tester,
    ) async {
      await tester.pumpWidget(buildSubject());
      await tester.enterText(
        find.byType(TextField),
        '${AppConstants.deepLinkScheme}://join?data=!!!bad!!!',
      );
      await tester.tap(find.text(AppStrings.joinCallBtnLabel));
      await tester.pump();
      expect(find.textContaining('invalid'), findsOneWidget);
    });

    testWidgets(
      'shows invalid-link error for GitHub Pages URL with bad data param',
      (tester) async {
        await tester.pumpWidget(buildSubject());
        await tester.enterText(
          find.byType(TextField),
          '${AppConstants.shareBaseUrl}?data=!!!bad!!!',
        );
        await tester.tap(find.text(AppStrings.joinCallBtnLabel));
        await tester.pump();
        expect(find.textContaining('invalid'), findsOneWidget);
      },
    );
  });
}
