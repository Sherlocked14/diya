import 'package:diya/features/journey/data/datasources/sitting_local_data_source.dart';
import 'package:diya/features/journey/data/models/sitting_model.dart';
import 'package:diya/features/journey/domain/entities/sitting.dart';
import 'package:diya/features/journey/domain/repositories/sitting_repository.dart';
import 'package:flutter/foundation.dart';

class SittingRepositoryImpl implements SittingRepository {
  const new(this._local);

  final SittingLocalDataSource _local;

  @override
  Stream<List<Sitting>> watch() => _local
      .watch()
      .map((rows) => [for (final row in rows) row.toSitting()])
      .distinct(listEquals);

  @override
  Future<void> begin({
    required int day,
    required String targetId,
    required Duration length,
  }) => _local.begin(day: day, targetId: targetId, minutes: length.inMinutes);

  @override
  Future<void> goOn({required int day, required String targetId}) =>
      _local.goOn(day: day, targetId: targetId);

  @override
  Future<void> pause() => _local.pause();
}
