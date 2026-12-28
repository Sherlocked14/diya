import 'dart:convert';

import 'package:diya/core/result/result.dart';
import 'package:diya/features/plan/data/models/plan_model.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:diya/features/plan/domain/plan_day_codec.dart';
import 'package:json_annotation/json_annotation.dart';

class PlanDayCodecImpl implements PlanDayCodec {
  const new();

  @override
  String encode(PlanDay day) =>
      jsonEncode(PlanDayModel.fromEntity(day).toJson());

  @override
  Result<PlanDay> decode(String text) {
    try {
      final json = jsonDecode(text);
      if (json is! Map<String, dynamic>) {
        return const Err('The day is not a JSON object.');
      }
      return Ok(PlanDayModel.fromJson(json).toEntity());
    } on FormatException catch (e) {
      return Err('The day is not valid JSON: ${e.message}');
    } on CheckedFromJsonException catch (e) {
      return Err('The day has a wrong field: $e');
    }
  }
}
