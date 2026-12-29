import 'package:diya/core/result/result.dart';
import 'package:diya/features/plan/data/models/plan_model.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:diya/features/plan/domain/plan_validator.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/plan_json.dart';

void main() {
  test('accepts the bundled plan', () {
    final plan = PlanModel.fromJson(planJson()).toEntity();

    expect(validatePlan(plan), Ok<Plan>(plan));
  });

  test('accepts revisions up to 9999', () {
    final last = PlanModel.fromJson(planJson()..['revision'] = 9999).toEntity();
    expect(validatePlan(last), Ok<Plan>(last));
  });

  /// Each entry breaks the real plan in one way and names what the
  /// message must mention.
  final broken = <String, (void Function(Map<String, dynamic>), String)>{
    'a missing day': ((p) => objects(p, 'days').removeAt(4), '22 days'),
    'no days': ((p) => objects(p, 'days').clear(), '0 days'),
    'an extra day': (
      (p) => objects(p, 'days').add({...objects(p, 'days').last, 'number': 24}),
      '24 days',
    ),
    'days out of order': (
      (p) {
        final days = objects(p, 'days');
        days.insert(0, days.removeAt(1));
      },
      'order',
    ),
    'a repeated day': ((p) => _day(p, 5)['number'] = 4, 'order'),
    'a repeated target ID': (
      (p) => _target(p, 8, 1)['id'] = 'd08-read',
      'd08-read',
    ),
    'an ID shared by reading and a target': (
      (p) => objects(_day(p, 8), 'reading').first['id'] = 'd08-push',
      'd08-push',
    ),
    'a blank target ID': ((p) => _target(p, 8, 0)['id'] = ' ', 'blank ID'),
    'a blank reading ID': (
      (p) => objects(_day(p, 8), 'reading').first['id'] = '',
      'blank ID',
    ),
    'a blank day title': ((p) => _day(p, 8)['title'] = ' ', 'blank title'),
    'a blank phase title': (
      (p) => objects(p, 'phases').first['title'] = '',
      'blank title',
    ),
    'revision 10000': ((p) => p['revision'] = 10000, 'revision 10000'),
    'the largest revision': (
      (p) => p['revision'] = 0x7FFFFFFFFFFFFFFF,
      'revision 9223372036854775807',
    ),
    'formatVersion 2': ((p) => p['formatVersion'] = 2, 'format version 2'),
    'a day with no targets': (
      (p) => objects(_day(p, 8), 'targets').clear(),
      'no targets',
    ),
    'followsReading with an empty reading list': (
      (p) => objects(_day(p, 8), 'reading').clear(),
      'reading',
    ),
    'a day in no phase': (
      (p) => objects(p, 'phases').last['to'] = 22,
      'phases',
    ),
    'a day in two phases': (
      (p) => objects(p, 'phases')[1]['from'] = 3,
      'phases',
    ),
    'a phase past the last day': (
      (p) => objects(p, 'phases').last['to'] = 24,
      'phases',
    ),
    'a phase that runs backwards': (
      (p) => objects(p, 'phases').add({'title': 'Extra', 'from': 9, 'to': 2}),
      'phases',
    ),
    'a gap and an overlap that still add up to 23': (
      (p) {
        objects(p, 'phases')[1]['to'] = 11;
        objects(p, 'phases')[3]['from'] = 14;
      },
      'phases',
    ),
    'a target with no text': (
      (p) => _target(p, 8, 1)['text'] = ' ',
      'blank text',
    ),
    'a reading item with no text': (
      (p) => objects(_day(p, 8), 'reading').first['text'] = '',
      'blank text',
    ),
    'two targets that follow the reading': (
      (p) => _target(p, 8, 1)['followsReading'] = true,
      'more than one',
    ),
    'a verse with no Hindi': (
      (p) =>
          (_day(p, 8)['verse'] as Map<String, dynamic>)['hindi'] = <String>[],
      'verse',
    ),
    'a verse that starts with a blank line': (
      (p) => (_day(p, 8)['verse'] as Map<String, dynamic>)['hindi'] = [' '],
      'verse',
    ),
  };

  for (final MapEntry(key: name, value: (breakIt, mention)) in broken.entries) {
    test('rejects $name', () {
      final json = planJson();
      breakIt(json);

      final result = validatePlan(PlanModel.fromJson(json).toEntity());

      expect(
        result,
        isA<Err<Plan>>().having((e) => e.message, 'message', contains(mention)),
      );
    });
  }

  test('refuses a huge phase at once instead of counting through it', () {
    final json = planJson();
    objects(json, 'phases').last['to'] = 20000000;
    final plan = PlanModel.fromJson(json).toEntity();
    final watch = Stopwatch()..start();

    expect(validatePlan(plan), isA<Err<Plan>>());
    expect(watch.elapsedMilliseconds, lessThan(500));
  });
}

Map<String, dynamic> _day(Map<String, dynamic> plan, int number) =>
    objects(plan, 'days')[number - 1];

Map<String, dynamic> _target(Map<String, dynamic> plan, int day, int index) =>
    objects(_day(plan, day), 'targets')[index];
