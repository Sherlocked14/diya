import 'package:diya/core/result/result.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';

const _formatVersion = 1;
const _totalDays = 23;

/// Far more than will ever be needed. A slip such as a huge number would
/// otherwise keep out every later plan.
const _maxRevision = 9999;

/// Checks that the app can carry someone through [plan] from start to end.
Result<Plan> validatePlan(Plan plan) {
  final problem = _problemIn(plan);
  return problem == null ? Ok(plan) : Err(problem);
}

String? _problemIn(Plan plan) {
  if (plan.formatVersion != _formatVersion) {
    return 'The plan has format version ${plan.formatVersion}, '
        'and only $_formatVersion can be read.';
  }
  if (plan.revision > _maxRevision) {
    return 'The plan has revision ${plan.revision}, above $_maxRevision.';
  }
  if (plan.days.length != _totalDays) {
    return 'The plan has ${plan.days.length} days instead of $_totalDays.';
  }
  for (final (index, day) in plan.days.indexed) {
    if (day.number != index + 1) {
      return 'Days must run in order from 1 to $_totalDays, '
          'but day ${day.number} is in place ${index + 1}.';
    }
    final problem = _problemInDay(day);
    if (problem != null) return 'Day ${day.number} $problem.';
  }
  if (plan.phases.any((phase) => phase.title.trim().isEmpty)) {
    return 'A phase has a blank title.';
  }
  if (!_coverEveryDayOnce(plan.phases)) {
    return 'The phases must cover days 1 to $_totalDays exactly once.';
  }
  return null;
}

bool _coverEveryDayOnce(List<Phase> phases) {
  var next = 1;
  for (final phase in [...phases]..sort((a, b) => a.from.compareTo(b.from))) {
    if (phase.from != next || phase.to < phase.from) return false;
    next = phase.to + 1;
  }
  return next == _totalDays + 1;
}

String? _problemInDay(PlanDay day) {
  if (day.title.trim().isEmpty) return 'has a blank title';
  if (day.targets.isEmpty) return 'has no targets';
  if (day.reading.isEmpty && day.targets.any((t) => t.followsReading)) {
    return 'has a target that follows an empty reading list';
  }
  if (day.targets.where((t) => t.followsReading).length > 1) {
    return 'has more than one target that follows the reading list';
  }
  final texts = [
    ...day.reading.map((item) => item.text),
    ...day.targets.map((target) => target.text),
  ];
  if (texts.any((text) => text.trim().isEmpty)) {
    return 'has an item with blank text';
  }
  // Today shows the first line of the verse.
  if (day.verse.hindi.isEmpty || day.verse.hindi.first.trim().isEmpty) {
    return 'has a verse with no first line';
  }
  final seen = <String>{};
  for (final id in [
    ...day.reading.map((item) => item.id),
    ...day.targets.map((target) => target.id),
  ]) {
    if (id.trim().isEmpty) return 'has a blank ID';
    if (!seen.add(id)) return 'uses the ID $id twice';
  }
  return null;
}
