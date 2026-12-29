import 'dart:async';

import 'package:diya/core/saving/toggle_wishes.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  /// What is stored, by key.
  late Map<String, bool> shown;
  late List<(String, bool)> saves;
  late List<Object> errors;
  late int settled;
  late Future<void> Function() onSave;
  late ToggleWishes<String> wishes;

  setUp(() {
    shown = {};
    saves = [];
    errors = [];
    settled = 0;
    onSave = () async {};
    wishes = ToggleWishes(
      onSettled: () => settled++,
      onError: (error, _) => errors.add(error),
    );
  });

  bool flip(String key) => wishes.flip(
    key,
    isOn: () => shown[key] ?? false,
    save: (isOn) {
      saves.add((key, isOn));
      return onSave();
    },
  );

  Future<void> broken() async => throw Exception('disk full');

  test('the first tap flips what is saved, the next ones the last tap', () {
    shown['a'] = true;
    expect([for (var i = 0; i < 3; i++) flip('a')], [false, true, false]);
    expect(saves, [('a', false), ('a', true), ('a', false)]);
  });

  test('each switch has a wish of its own', () {
    expect((flip('a'), flip('b')), (true, true));
  });

  test('a wish still being saved outlives news', () {
    onSave = () => Completer<void>().future;
    flip('a');
    wishes.forgetSaved();
    expect(flip('a'), isFalse);
  });

  test('a saved wish lasts until the news of it', () async {
    flip('a');
    await pumpEventQueue();
    expect(flip('a'), isFalse);
    await pumpEventQueue();

    flip('b');
    await pumpEventQueue();
    // Turned off from elsewhere, before this news.
    wishes.forgetSaved();
    expect(flip('b'), isTrue);
  });

  test('a wish that is already shown when saved is forgotten', () async {
    onSave = () async => shown['a'] = true;
    flip('a');
    await pumpEventQueue();
    shown['a'] = false;
    expect(flip('a'), isTrue);
  });

  test('a failure is reported and forgets the wish', () async {
    onSave = broken;
    flip('a');
    await pumpEventQueue();
    expect(errors, hasLength(1));
    expect(wishes.failed, 'a');
    expect(settled, 1);
    expect(flip('a'), isTrue);
  });

  test('a failure leaves a later wish alone', () async {
    final first = Completer<void>();
    onSave = () => first.future;
    flip('a');
    onSave = () => Completer<void>().future;
    flip('a');
    flip('a');
    first.completeError(Exception('disk full'));
    await pumpEventQueue();
    expect(flip('a'), isFalse);
  });

  test('only a save that began after a failure clears it', () async {
    final early = Completer<void>();
    onSave = () => early.future;
    flip('a');
    onSave = broken;
    flip('b');
    await pumpEventQueue();
    early.complete();
    await pumpEventQueue();
    expect(wishes.failed, 'b');

    onSave = () async {};
    flip('c');
    await pumpEventQueue();
    expect(wishes.failed, isNull);
  });
}
