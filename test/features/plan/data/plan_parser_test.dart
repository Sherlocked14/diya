import 'dart:convert';

import 'package:diya/core/result/result.dart';
import 'package:diya/features/plan/data/plan_parser.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/plan_json.dart';

void main() {
  String changed(void Function(Map<String, dynamic>) change) {
    final json = planJson();
    change(json);
    return jsonEncode(json);
  }

  test('reads the bundled plan', () {
    expect(parsePlan(jsonEncode(planJson())), isA<Ok<Plan>>());
  });

  test('ignores fields it does not know', () {
    expect(parsePlan(changed((p) => p['colour'] = 'red')), isA<Ok<Plan>>());
  });

  for (final (name, text) in [
    ('an empty file', ''),
    ('a web page', '<!doctype html><title>404</title>'),
    ('half a file', jsonEncode(planJson()).substring(0, 5000)),
    ('null', 'null'),
    ('a list', '[]'),
    ('a number', '3'),
    ('a string', '"plan"'),
    ('an empty object', '{}'),
    ('a missing field', changed((p) => p.remove('revision'))),
    ('a wrong type', changed((p) => p['revision'] = 'two')),
    ('a null day', changed((p) => (p['days'] as List<dynamic>)[3] = null)),
    ('days that are not a list', changed((p) => p['days'] = 'none')),
    (
      'a number too big to hold',
      changed((p) => p['revision'] = 0)
          .replaceFirst('"revision":0', '"revision":1e400'),
    ),
    ('a broken rule', changed((p) => p['formatVersion'] = 2)),
  ]) {
    test('refuses $name without throwing', () {
      expect(parsePlan(text), isA<Err<Plan>>());
    });
  }
}
