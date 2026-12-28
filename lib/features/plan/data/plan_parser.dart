import 'dart:convert';

import 'package:diya/core/result/result.dart';
import 'package:diya/features/plan/data/models/plan_model.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:diya/features/plan/domain/plan_validator.dart';
import 'package:json_annotation/json_annotation.dart';

/// Turns the text of a plan file into a plan the app can use.
///
/// Never throws, because the text may come from a download gone wrong.
Result<Plan> parsePlan(String text) {
  try {
    final json = jsonDecode(text);
    if (json is! Map<String, dynamic>) {
      return const Err('The plan is not a JSON object.');
    }
    return validatePlan(PlanModel.fromJson(json).toEntity());
  } on FormatException catch (e) {
    return Err('The plan is not valid JSON: ${e.message}');
  } on CheckedFromJsonException catch (e) {
    return Err('The plan has a wrong field: $e');
  }
}
