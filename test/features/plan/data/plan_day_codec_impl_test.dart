import 'dart:convert';

import 'package:diya/core/result/result.dart';
import 'package:diya/features/plan/data/models/plan_model.dart';
import 'package:diya/features/plan/data/plan_day_codec_impl.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/plan_days.dart';
import '../../../helpers/plan_json.dart';

void main() {
  const codec = PlanDayCodecImpl();

  test('every day of the plan comes back as it was', () {
    for (final day in PlanModel.fromJson(planJson()).toEntity().days) {
      expect(codec.decode(codec.encode(day)), Ok(day));
    }
  });

  final day = jsonDecode(codec.encode(planDay(8))) as Map<String, dynamic>;
  for (final (name, text) in [
    ('empty text', ''),
    ('half a copy', codec.encode(planDay(8)).substring(0, 200)),
    ('a list', '[]'),
    ('null', 'null'),
    ('a missing field', jsonEncode({...day}..remove('title'))),
    ('a wrong type', jsonEncode({...day, 'number': 'eight'})),
    (
      'a wrong type inside a list',
      jsonEncode({
        ...day,
        'practice': [1],
      }),
    ),
    (
      'a wrong type inside the targets',
      jsonEncode({
        ...day,
        'targets': [1],
      }),
    ),
  ]) {
    test('$name is refused without throwing', () {
      expect(codec.decode(text), isA<Err<PlanDay>>());
    });
  }
}
