import 'package:flutter_test/flutter_test.dart';
import 'package:aws_chime/aws_chime.dart';

void main() {
  // AwsChime uses direct MethodChannel + EventChannel — no platform interface.
  // Unit tests mock the binary messenger instead.

  TestWidgetsFlutterBinding.ensureInitialized();

  group('AwsChime', () {
    test('can be instantiated', () {
      final plugin = AwsChime();
      expect(plugin, isNotNull);
      plugin.dispose();
    });

    test('ChimeEvent toString includes type', () {
      final event = ChimeEvent(type: 'onAudioSessionStarted', data: {});
      expect(event.toString(), contains('onAudioSessionStarted'));
    });

    test('ChimeEvent toString includes data when non-empty', () {
      final event = ChimeEvent(
        type: 'onAttendeesJoined',
        data: {'attendeeId': 'abc-123'},
      );
      expect(event.toString(), contains('abc-123'));
    });
  });
}
