import 'package:diya/features/journey/domain/entities/sitting.dart';

abstract interface class SittingRepository {
  /// Every sitting in the order it was begun, now and after every change.
  Stream<List<Sitting>> watch();

  /// Begins a new sitting and stops the one that runs, unless [day] is closed.
  /// The [length] is in whole minutes.
  Future<void> begin({
    required int day,
    required String targetId,
    required Duration length,
  });

  /// Goes on from where the last sitting with this lamp was paused. Does
  /// nothing if it still runs or is done, if there is none, or if [day] is
  /// closed.
  Future<void> goOn({required int day, required String targetId});

  /// Stops the sitting that runs. A new one that has not lasted a minute is
  /// thrown away.
  Future<void> pause();
}
