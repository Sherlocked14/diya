import 'package:diya/core/theme/space.dart';
import 'package:diya/core/theme/theme_context.dart';
import 'package:diya/core/time/moment_cubit.dart';
import 'package:diya/core/time/prahar.dart';
import 'package:diya/features/journey/presentation/cubits/pond_cubit.dart';
import 'package:diya/features/journey/presentation/cubits/pond_state.dart';
import 'package:diya/features/journey/presentation/widgets/lake_painter.dart';
import 'package:diya/features/journey/presentation/widgets/pond_flower.dart';
import 'package:diya/shared/widgets/pressable.dart';
import 'package:diya/shared/widgets/sky.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// A glimpse of the pond with its latest lotuses, which leads to the whole of
/// it. Takes no room while there is none.
class PondStrip extends StatelessWidget {
  const new({required this.onOpen, super.key});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => switch (context
      .watch<PondCubit>()
      .state) {
    final PondReady pond when pond.days.isNotEmpty => Padding(
      padding: const EdgeInsets.only(top: Space.l),
      child: Pressable(
        onPressed: onOpen,
        child: Semantics(
          label: 'Your pond, ${pond.spokenSum}',
          excludeSemantics: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: _Picture(pond),
              ),
              const SizedBox(height: Space.xs),
              Text(
                pond.sum,
                style: context.text.body.copyWith(color: context.colors.soft),
              ),
            ],
          ),
        ),
      ),
    ),
    _ => const SizedBox.shrink(),
  };
}

/// Stands still, because the page it is on moves.
class _Picture extends StatelessWidget {
  const new(this.pond);

  static const _height = 120.0;
  static const _seconds = AlwaysStoppedAnimation<double>(0);

  /// How far from the lower edge each lotus lies, from the left.
  static const _depths = [10.0, 24.0, 4.0, 20.0, 8.0];

  final PondReady pond;

  static double _sun() => 0.3;

  @override
  Widget build(BuildContext context) {
    final prahar = context.select<MomentCubit, Prahar>(
      (moment) => moment.state.prahar,
    );
    final latest = pond.days
        .expand((day) => day.lotuses.reversed)
        .take(_depths.length)
        .toList()
        .reversed;
    return RepaintBoundary(
      child: CustomPaint(
        painter: LakePainter(
          sky: Sky.of(prahar),
          openness: _sun,
          seconds: _seconds,
        ),
        child: SizedBox(
          height: _height,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.s),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final (i, each) in latest.indexed)
                  Flexible(
                    child: Padding(
                      padding: EdgeInsets.only(bottom: _depths[i]),
                      child: SizedBox(
                        width: 64,
                        height: 48,
                        child: PondFlower(
                          prahar: prahar,
                          openness: each.lotus.openness,
                          seed: i,
                          seconds: _seconds,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
