import 'package:diya/core/theme/space.dart';
import 'package:diya/core/theme/theme_context.dart';
import 'package:diya/core/time/prahar.dart';
import 'package:diya/features/journey/presentation/cubits/pond_state.dart';
import 'package:diya/features/journey/presentation/widgets/pond_flower.dart';
import 'package:diya/features/journey/presentation/widgets/pond_places.dart';
import 'package:diya/shared/haptics.dart';
import 'package:diya/shared/widgets/content_width.dart';
import 'package:diya/shared/widgets/pressable.dart';
import 'package:diya/shared/widgets/whole_words.dart';
import 'package:diya/shared/wording/counted.dart';
import 'package:diya/shared/wording/time_sat.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

/// The water of one day, with its lotuses and the words under them.
class PondStretch extends StatelessWidget {
  const new({
    required this.day,
    required this.prahar,
    required this.seconds,
    required this.chosen,
    required this.onChosen,
    super.key,
  });

  /// Room beside the water, so that no lotus touches the edge of the screen.
  static const _edge = 12.0;

  final PondDay day;
  final Prahar prahar;
  final ValueListenable<double> seconds;

  /// The place in the day of the lotus that is told about, if any. It may have
  /// gone meanwhile, when the phone's clock is moved back.
  final int? chosen;

  final ValueChanged<int> onChosen;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    child: ContentWidth(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: _edge),
            child: RepaintBoundary(
              child: SizedBox(
                height: pondHeight(day.lotuses.length),
                child: LayoutBuilder(
                  builder: (context, constraints) =>
                      _water(constraints.maxWidth),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Space.xl,
              Space.s,
              Space.xl,
              Space.s,
            ),
            child: _Words(day, chosen: chosen),
          ),
        ],
      ),
    ),
  );

  Widget _water(double width) {
    final places = pondPlaces(
      day: day.day,
      lengths: day.lotuses.map((each) => each.lotus.length),
      width: width,
    );
    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (final (i, each) in day.lotuses.indexed)
          Positioned.fromRect(
            rect: places[i],
            child: Semantics(
              // After the words, which a screen reader hears first.
              sortKey: OrdinalSortKey(2.0 + i),
              child: Pressable(
                onPressed: () {
                  Haptics.tick();
                  onChosen(i);
                },
                child: Semantics(
                  label: each.words,
                  child: PondFlower(
                    prahar: prahar,
                    openness: each.lotus.openness,
                    seed: day.day * 10 + i,
                    seconds: seconds,
                    isChosen: i == chosen,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The name of the day, and under it the time of the day or the lotus that is
/// told about.
class _Words extends StatelessWidget {
  const new(this.day, {required this.chosen});

  final PondDay day;
  final int? chosen;

  @override
  Widget build(BuildContext context) {
    final style = context.text.body.copyWith(color: context.colors.soft);
    final spoken = counted(day.minutes, 'minute');
    final told = switch (chosen) {
      null => null,
      final i => day.lotuses.elementAtOrNull(i)?.words,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          sortKey: const OrdinalSortKey(0),
          child: WholeWords(day.heading, style: context.text.section),
        ),
        Semantics(
          sortKey: const OrdinalSortKey(1),
          // Room for two lines, so the days below stay where they are. Only
          // very large text may need more.
          child: Stack(
            children: [
              Visibility.maintain(
                visible: false,
                child: ExcludeSemantics(child: Text('\n', style: style)),
              ),
              Text(
                told ?? timeSat(day.minutes),
                semanticsLabel: spoken,
                style: style,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
