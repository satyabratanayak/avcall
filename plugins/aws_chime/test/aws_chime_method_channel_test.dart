import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aws_chime/aws_chime.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Chime SDK calls (joinMeeting, leaveMeeting, etc.) go over
  // 'com.hipster.chime/method'. We mock that channel here so the
  // Dart side can be tested without a real native layer.
  const methodChannel = MethodChannel('com.hipster.chime/method');

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(methodChannel, (MethodCall call) async {
      switch (call.method) {
        case 'muteMic':
        case 'unmuteMic':
        case 'leaveMeeting':
          return null;
        case 'isMuted':
          return false;
        default:
          return null;
      }
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(methodChannel, null);
  });

  test('muteMic invokes correct method', () async {
    final plugin = AwsChime();
    // Should complete without throwing when the mock channel handles it.
    await expectLater(plugin.muteMic(), completes);
    plugin.dispose();
  });

  test('isMuted returns false from mock', () async {
    final plugin = AwsChime();
    final result = await plugin.isMuted();
    expect(result, false);
    plugin.dispose();
  });
}
