import 'package:clock/clock.dart';
import 'package:diya/features/journey/domain/entities/sitting.dart';
import 'package:diya/features/journey/domain/repositories/sitting_repository.dart';
import 'package:diya/features/journey/domain/sitting_rules.dart';
import 'package:diya/features/journey/presentation/cubits/sitting_watch.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// The minutes left of a lotus that opens, or else all the minutes kept.
typedef LampTime = ({int minutes, bool isLeft});

typedef LampKey = ({int day, String targetId});

/// The time of each lamp that has any. If it cannot be read there is none, and
/// Today works without it.
class SittingTimesCubit extends Cubit<Map<LampKey, LampTime>> {
  new(SittingRepository sittings) : super(const {}) {
    _watch = SittingWatch(sittings, onChange: _show, onError: addError);
  }

  late final SittingWatch _watch;

  void _show(List<Sitting> sittings) {
    final now = clock.now();
    final running = runningSitting(sittings, now);
    final times = <LampKey, LampTime>{};
    for (final Sitting(:day, :targetId) in sittings) {
      final kept = timeKept(sittings, day: day, targetId: targetId, now: now);
      if (kept.inMinutes == 0) continue;
      times[(day: day, targetId: targetId)] = (
        minutes: kept.inMinutes,
        isLeft: false,
      );
    }
    if (running != null) {
      times[(day: running.day, targetId: running.targetId)] = (
        minutes: running.minutesLeftAt(now),
        isLeft: true,
      );
    }
    // The minutes of a lotus are told often, and most rows stay as they are.
    if (!mapEquals(times, state)) emit(times);
  }

  @override
  Future<void> close() {
    if (!isClosed) _watch.close();
    return super.close();
  }
}
