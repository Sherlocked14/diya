import 'dart:io';

import 'package:diya/core/bell/bell.dart';
import 'package:diya/core/bell/bell_impl.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  const channel = MethodChannel('io.github.sherlocked14.diya/bell');
  const place = (day: 8, targetId: 'd08-build');

  void answer(Future<Object?>? Function(MethodCall call)? handler) {
    messenger.setMockMethodCallHandler(channel, handler);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  }

  /// What Android sends when a bell is tapped while the app runs.
  Future<void> tellOfTap() => messenger.handlePlatformMessage(
    channel.name,
    channel.codec.encodeMethodCall(const MethodCall('tapped')),
    null,
  );

  test('sends the phone every word it knows', () async {
    final calls = <MethodCall>[];
    answer((call) async {
      calls.add(call);
      return null;
    });
    final time = DateTime(2027, 1, 8, 10, 45);
    BellImpl()
      ..ringAt(time, title: 'Open', text: '45 minutes', place: place)
      ..cancel()
      ..ask()
      ..mute(place)
      ..unmute(place);
    await pumpEventQueue();
    expect(calls, [
      isMethodCall(
        'ringAt',
        arguments: {
          'at': time.millisecondsSinceEpoch,
          'title': 'Open',
          'text': '45 minutes',
          'day': 8,
          'targetId': 'd08-build',
        },
      ),
      isMethodCall('cancel', arguments: null),
      isMethodCall('ask', arguments: null),
      isMethodCall('mute', arguments: {'day': 8, 'targetId': 'd08-build'}),
      isMethodCall('unmute', arguments: {'day': 8, 'targetId': 'd08-build'}),
    ]);
  });

  group('a tap', () {
    late Object? waiting;

    setUp(() {
      waiting = null;
      answer((call) async {
        if (call.method != 'takeTapped') return null;
        final taken = waiting;
        waiting = null;
        return taken;
      });
    });

    void tapOn(String targetId) => waiting = {'day': 8, 'targetId': targetId};

    test('that started the app is told, and then each one after', () async {
      final taps = <BellPlace>[];
      tapOn('d08-build');
      final listening = BellImpl().taps.listen(taps.add);
      addTearDown(listening.cancel);
      await pumpEventQueue();
      expect(taps, [place]);

      tapOn('d08-practise');
      await tellOfTap();
      await pumpEventQueue();
      expect(taps, [place, (day: 8, targetId: 'd08-practise')]);
    });

    test('is told only once', () async {
      final taps = <BellPlace>[];
      final bell = BellImpl();
      tapOn('d08-build');
      final first = bell.taps.listen(taps.add);
      await tellOfTap();
      await pumpEventQueue();
      await first.cancel();
      final second = bell.taps.listen(taps.add);
      addTearDown(second.cancel);
      await pumpEventQueue();
      expect(taps, [place]);
    });

    test('waits until somebody listens', () async {
      final taps = <BellPlace>[];
      final bell = BellImpl();
      await bell.taps.listen(taps.add).cancel();
      tapOn('d08-build');
      await tellOfTap();
      await pumpEventQueue();
      expect(taps, isEmpty);

      final listening = bell.taps.listen(taps.add);
      addTearDown(listening.cancel);
      await pumpEventQueue();
      expect(taps, [place]);
    });
  });

  test('a phone that cannot is no error', () async {
    Future<void> tryAll() async {
      final bell = BellImpl()
        ..ringAt(DateTime(2027), title: '', text: '', place: place)
        ..cancel()
        ..ask()
        ..mute(place);
      final listening = bell.taps.listen((_) {});
      await pumpEventQueue();
      await listening.cancel();
    }

    await tryAll();
    answer((_) => throw PlatformException(code: 'no bell'));
    await tryAll();
  });

  test('the Kotlin side listens to the same words', () {
    const folder = 'android/app/src/main/kotlin/io/github/sherlocked14/diya';
    final activity = File('$folder/MainActivity.kt').readAsStringSync();
    for (final word in [
      channel.name,
      'ringAt',
      'cancel',
      'ask',
      'mute',
      'unmute',
      'takeTapped',
      'tapped',
      'at',
      'title',
      'text',
    ]) {
      expect(activity, contains('"$word"'));
    }
    final bell = File('$folder/LotusBell.kt').readAsStringSync();
    expect(bell, contains('"day"'));
    expect(bell, contains('"targetId"'));
  });
}
