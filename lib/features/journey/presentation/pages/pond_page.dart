import 'dart:math';

import 'package:diya/core/theme/space.dart';
import 'package:diya/core/theme/theme_context.dart';
import 'package:diya/core/time/moment_cubit.dart';
import 'package:diya/core/time/prahar.dart';
import 'package:diya/features/journey/presentation/cubits/pond_cubit.dart';
import 'package:diya/features/journey/presentation/cubits/pond_state.dart';
import 'package:diya/features/journey/presentation/widgets/back_over_sky.dart';
import 'package:diya/features/journey/presentation/widgets/lake_frame.dart';
import 'package:diya/features/journey/presentation/widgets/lake_painter.dart';
import 'package:diya/features/journey/presentation/widgets/pond_stretch.dart';
import 'package:diya/features/journey/presentation/widgets/slow_clock.dart';
import 'package:diya/shared/widgets/content_width.dart';
import 'package:diya/shared/widgets/sky.dart';
import 'package:diya/shared/widgets/unreadable_page.dart';
import 'package:diya/shared/widgets/whole_words.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// Where every lotus stays: one long water, with a stretch for each day.
class PondPage extends StatelessWidget {
  const new({required this.onBack, super.key});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => BlocBuilder<PondCubit, PondState>(
    builder: (context, state) => switch (state) {
      PondLoading() => const Scaffold(),
      PondFailed() => UnreadablePage(onRetry: context.read<PondCubit>().retry),
      PondReady() => _Pond(state, onBack: onBack),
    },
  );
}

class _Pond extends StatefulWidget {
  const new(this.state, {required this.onBack});

  final PondReady state;
  final VoidCallback onBack;

  @override
  State<_Pond> createState() => _PondState();
}

class _PondState extends State<_Pond> {
  /// How far below the far shore the words begin, in the lake's own units.
  static const _wordsBelow = 80.0;

  final _scroll = ScrollController();

  /// The day and the place in it of the lotus that is told about.
  (int, int)? _chosen;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _choose((int, int) lotus) =>
      setState(() => _chosen = _chosen == lotus ? null : lotus);

  @override
  Widget build(BuildContext context) {
    final days = widget.state.days;
    final prahar = context.select<MomentCubit, Prahar>(
      (moment) => moment.state.prahar,
    );
    return Scaffold(
      body: AnnotatedRegion(
        // Once the sky is gone there is only dark water.
        value: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: Colors.transparent,
        ),
        child: SlowClock(
          builder: (context, seconds) => LayoutBuilder(
            builder: (context, constraints) {
              final Size(:width, :height) = constraints.biggest;
              final lake = Size(width, min(width * 540 / 390, height));
              final frame = LakeFrame.of(lake);
              return Stack(
                children: [
                  // Behind the pond, so that the first lotuses lie on it.
                  _Lake(
                    size: lake,
                    skyHeight: frame.fromTop(LakeFrame.horizon),
                    scroll: _scroll,
                    prahar: prahar,
                    seconds: seconds,
                  ),
                  CustomScrollView(
                    controller: _scroll,
                    slivers: [
                      SliverToBoxAdapter(
                        child: _Head(
                          widget.state,
                          wordsAt: frame.fromTop(
                            LakeFrame.horizon + _wordsBelow,
                          ),
                          onBack: widget.onBack,
                        ),
                      ),
                      SliverList.builder(
                        itemCount: days.length,
                        itemBuilder: (context, i) {
                          final day = days[i].day;
                          return PondStretch(
                            key: ValueKey(day),
                            day: days[i],
                            prahar: prahar,
                            seconds: seconds,
                            chosen: _chosen?.$1 == day ? _chosen!.$2 : null,
                            onChosen: (lotus) => _choose((day, lotus)),
                          );
                        },
                      ),
                      const SliverSafeArea(
                        top: false,
                        sliver: SliverToBoxAdapter(
                          child: SizedBox(height: Space.l),
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// The sky, the hills and the first of the water. It moves with the pond, and
/// is not drawn once it has left the screen.
class _Lake extends StatelessWidget {
  const new({
    required this.size,
    required this.skyHeight,
    required this.scroll,
    required this.prahar,
    required this.seconds,
  });

  final Size size;
  final double skyHeight;
  final ScrollController scroll;
  final Prahar prahar;
  final ValueListenable<double> seconds;

  /// Where the sun stands on its way over the hills.
  static double _sun() => 0.3;

  @override
  Widget build(BuildContext context) {
    final sky = Sky.of(prahar);
    final colors = context.colors;
    return ListenableBuilder(
      listenable: scroll,
      builder: (context, lake) {
        final gone = scroll.hasClients ? scroll.offset : 0.0;
        if (gone >= size.height) return const SizedBox.shrink();
        return Transform.translate(offset: Offset(0, -gone), child: lake);
      },
      child: SizedBox.fromSize(
        size: size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              child: CustomPaint(
                painter: LakePainter(
                  // In step with the water below, which fades to a new hour.
                  sky: Sky(
                    colors: colors,
                    sunAt: sky.sunAt,
                    starOpacity: sky.starOpacity,
                  ),
                  openness: _sun,
                  seconds: seconds,
                ),
              ),
            ),
            Align(
              alignment: Alignment.topCenter,
              child: AnnotatedRegion(
                value: BackOverSky.statusOver(colors),
                child: SizedBox(width: size.width, height: skyHeight),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Head extends StatelessWidget {
  const new(this.state, {required this.wordsAt, required this.onBack});

  final PondReady state;
  final double wordsAt;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    // The softer colour cannot be read on water this near the shore.
    final style = context.text.body;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: wordsAt),
          child: BackOverSky(onBack: onBack),
        ),
        ContentWidth(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(Space.xl, 0, Space.xl, Space.m),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: WholeWords('Your pond', style: context.text.title),
                ),
                if (state.days.isEmpty)
                  Text('Each sitting leaves a lotus here.', style: style)
                else
                  Text(
                    state.sum,
                    semanticsLabel: state.spokenSum,
                    style: style,
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
