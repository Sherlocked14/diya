import 'dart:io';

import 'package:diya/core/screen/screen_awake_impl.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  const channel = MethodChannel('io.github.sherlocked14.diya/screen');

  void answer(Future<Object?>? Function(MethodCall call)? handler) {
    messenger.setMockMethodCallHandler(channel, handler);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  }

  test('asks the phone', () async {
    final calls = <MethodCall>[];
    answer((call) async {
      calls.add(call);
      return null;
    });
    const ScreenAwakeImpl()
      ..keep(on: true)
      ..keep(on: false);
    await pumpEventQueue();
    expect(calls, [
      isMethodCall('keepOn', arguments: true),
      isMethodCall('keepOn', arguments: false),
    ]);
  });

  test('a phone that cannot is no error', () async {
    const ScreenAwakeImpl().keep(on: true);
    await pumpEventQueue();
    answer((_) => throw PlatformException(code: 'no window'));
    const ScreenAwakeImpl().keep(on: true);
    await pumpEventQueue();
  });

  test('the Kotlin side listens to the same words', () {
    final kotlin = File(
      'android/app/src/main/kotlin/io/github/sherlocked14/diya/MainActivity.kt',
    ).readAsStringSync();
    expect(kotlin, contains('"${channel.name}"'));
    expect(kotlin, contains('"keepOn"'));
  });
}
