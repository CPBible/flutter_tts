import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tts/flutter_tts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('flutter_tts');
  late FlutterTts tts;
  final calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return 1;
    });
    tts = FlutterTts();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('tokenless speak keeps the legacy platform payload', () async {
    await tts.speak('legacy text');

    expect(calls.single.method, 'speak');
    expect(calls.single.arguments, 'legacy text');
  });

  test('tokenized speak carries the opaque token separately from text',
      () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      await tts.speak('private text', utteranceToken: 'utterance-a');
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }

    expect(calls.single.method, 'speak');
    expect(calls.single.arguments, {
      'text': 'private text',
      'utteranceToken': 'utterance-a',
    });
  });

  test('a token on an unsupported platform fails deterministically', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    try {
      await expectLater(
        tts.speak('private text', utteranceToken: 'utterance-a'),
        throwsA(isA<UnsupportedError>()),
      );
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
    expect(calls, isEmpty);
  });

  test('start progress and completion preserve each callback token', () async {
    final starts = <Object?>[];
    final progress = <Object?>[];
    final completions = <Object?>[];
    tts.setStartHandlerWithToken(starts.add);
    tts.setProgressHandlerWithToken(
      (text, start, end, word, token) => progress.add(token),
    );
    tts.setCompletionHandlerWithToken(completions.add);

    await tts.platformCallHandler(
      const MethodCall('speak.onStart', {'utteranceToken': 'a'}),
    );
    await tts.platformCallHandler(const MethodCall('speak.onProgress', {
      'text': 'irrelevant',
      'start': '0',
      'end': '4',
      'word': 'irre',
      'utteranceToken': 'a',
    }));
    await tts.platformCallHandler(
      const MethodCall('speak.onComplete', {'utteranceToken': 'a'}),
    );

    expect(starts, ['a']);
    expect(progress, ['a']);
    expect(completions, ['a']);
  });

  test('late callbacks retain old tokens after a replacement starts', () async {
    final events = <String>[];
    tts.setStartHandlerWithToken((token) => events.add('start:$token'));
    tts.setCancelHandlerWithToken((token) => events.add('cancel:$token'));
    tts.setCompletionHandlerWithToken(
      (token) => events.add('complete:$token'),
    );

    await tts.platformCallHandler(
      const MethodCall('speak.onStart', {'utteranceToken': 'new'}),
    );
    await tts.platformCallHandler(
      const MethodCall('speak.onCancel', {'utteranceToken': 'old'}),
    );
    await tts.platformCallHandler(
      const MethodCall('speak.onComplete', {'utteranceToken': 'old'}),
    );

    expect(events, ['start:new', 'cancel:old', 'complete:old']);
  });

  test('pause continue and cancellation preserve their source token', () async {
    final events = <String>[];
    tts.setPauseHandlerWithToken((token) => events.add('pause:$token'));
    tts.setContinueHandlerWithToken((token) => events.add('continue:$token'));
    tts.setCancelHandlerWithToken((token) => events.add('cancel:$token'));

    await tts.platformCallHandler(
      const MethodCall('speak.onPause', {'utteranceToken': 'a'}),
    );
    await tts.platformCallHandler(
      const MethodCall('speak.onContinue', {'utteranceToken': 'a'}),
    );
    await tts.platformCallHandler(
      const MethodCall('speak.onCancel', {'utteranceToken': 'a'}),
    );

    expect(events, [
      'pause:a',
      'continue:a',
      'cancel:a',
    ]);
  });

  test('legacy error handler receives its exact original payload', () async {
    final errors = <Object?>[];
    tts.setErrorHandler(errors.add);

    const payload = <String, Object?>{
      'error': 'synthetic error',
      'unrelated': 7,
    };
    await tts.platformCallHandler(
      const MethodCall('speak.onError', payload),
    );

    expect(errors, [same(payload)]);
  });

  test('legacy and token-aware callbacks both remain active', () async {
    var legacyCompletions = 0;
    final tokenCompletions = <Object?>[];
    tts.setCompletionHandler(() => legacyCompletions++);
    tts.setCompletionHandlerWithToken(tokenCompletions.add);

    await tts.platformCallHandler(
      const MethodCall('speak.onComplete', {'utteranceToken': 'a'}),
    );
    await tts.platformCallHandler(
      const MethodCall('speak.onComplete'),
    );

    expect(legacyCompletions, 2);
    expect(tokenCompletions, ['a', null]);
  });

  test('the last FlutterTts instance owns the static channel handler',
      () async {
    final firstEvents = <String?>[];
    final secondEvents = <String?>[];
    final first = FlutterTts()..setCompletionHandlerWithToken(firstEvents.add);
    expect(first, isNotNull);
    FlutterTts().setCompletionHandlerWithToken(secondEvents.add);

    final completer = Completer<void>();
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(
      'flutter_tts',
      const StandardMethodCodec().encodeMethodCall(
        const MethodCall(
          'speak.onComplete',
          {'utteranceToken': 'latest'},
        ),
      ),
      (_) => completer.complete(),
    );
    await completer.future;

    expect(firstEvents, isEmpty);
    expect(secondEvents, ['latest']);
  });
}
