import 'package:diya/core/database/app_database.dart';
import 'package:diya/features/journey/domain/entities/sitting.dart';

extension SittingModel on SittingRow {
  Sitting toSitting() => Sitting(
    day: day,
    targetId: targetId,
    beganAt: beganAt,
    length: Duration(minutes: minutes),
    before: Duration(seconds: secondsBefore),
    stoppedAt: stoppedAt,
  );
}
