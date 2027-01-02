import 'dart:async';

import 'package:clock/clock.dart';
import 'package:diya/core/bell/bell.dart';
import 'package:diya/core/screen/screen_awake.dart';
import 'package:diya/core/theme/space.dart';
import 'package:diya/core/theme/theme_context.dart';
import 'package:diya/core/time/moment_cubit.dart';
import 'package:diya/core/time/prahar.dart';
import 'package:diya/features/journey/domain/entities/sitting.dart';
import 'package:diya/features/journey/presentation/cubits/lotus_cubit.dart';
import 'package:diya/features/journey/presentation/cubits/lotus_state.dart';
import 'package:diya/features/journey/presentation/widgets/length_choice.dart';
import 'package:diya/features/journey/presentation/widgets/lotus_scene.dart';
import 'package:diya/features/journey/presentation/widgets/mute_bell.dart';
import 'package:diya/features/journey/presentation/widgets/stay_awake.dart';
import 'package:diya/shared/haptics.dart';
import 'package:diya/shared/widgets/content_width.dart';
import 'package:diya/shared/widgets/diya_button.dart';
import 'package:diya/shared/widgets/diya_link.dart';
import 'package:diya/shared/widgets/save_failed.dart';
import 'package:diya/shared/widgets/unreadable_page.dart';
import 'package:diya/shared/widgets/whole_words.dart';
import 'package:diya/shared/wording/counted.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// A lake where a lotus opens for as long as the owner sits with one lamp.
class LotusPage extends StatelessWidget {
  const new({
    required this.screen,
    required this.bell,
    required this.onBack,
    super.key,
  });

  final ScreenAwake screen;
  final Bell bell;

  /// Called when the owner goes back, and when there is nothing to do here.
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => BlocConsumer<LotusCubit, LotusState>(
    listenWhen: (before, state) =>
        state is LotusOver || _hasJustOpened(before, state),
    listener: (context, state) {
      if (state is LotusOpen) return Haptics.finished();
      // The owner may have left already, and opened another page.
      if (ModalRoute.of(context)?.isCurrent ?? true) onBack();
    },
    // The page keeps its content while it slides away.
    buildWhen: (_, state) => state is! LotusOver,
    builder: (context, state) => switch (state) {
      LotusLoading() || LotusOver() => const Scaffold(),
      LotusFailed() => UnreadablePage(
        onRetry: context.read<LotusCubit>().retry,
      ),
      LotusShown() => StayAwake(
        screen: screen,
        isOn: state is LotusOpening,
        child: MuteBell(
          bell: bell,
          place: _placeOf(context.read()),
          isOn: state is LotusOpening || state is LotusOpen,
          child: _Lake(state, onBegun: bell.ask, onBack: onBack),
        ),
      ),
    },
  );

  static BellPlace _placeOf(LotusCubit cubit) =>
      (day: cubit.day, targetId: cubit.targetId);
}

/// Not so when a new sitting is thrown away and an older one is shown again.
bool _hasJustOpened(LotusState before, LotusState state) =>
    before is LotusOpening &&
    state is LotusOpen &&
    before.sitting.beganAt == state.sitting.beganAt;

class _Lake extends StatelessWidget {
  const new(this.state, {required this.onBegun, required this.onBack});

  /// The lotus is worth scrolling for below this.
  static const _leastHeight = 120.0;

  final LotusShown state;

  /// Called once a new sitting is saved.
  final VoidCallback onBegun;

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      top: false,
      left: false,
      right: false,
      child: Column(
        children: [
          Expanded(
            // From the bottom up, so the lotus takes what the words leave, and
            // the buttons are in sight where the page has to scroll.
            child: CustomScrollView(
              reverse: true,
              slivers: [
                SliverToBoxAdapter(child: _Words(state, onBegun: onBegun)),
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: _leastHeight),
                    child: _View(openness: _openness, onBack: onBack),
                  ),
                ),
              ],
            ),
          ),
          if (state.hasFailed) SaveFailed(failures: state.failures),
        ],
      ),
    ),
  );

  double _openness() => switch (state) {
    LotusClosed() => 0,
    LotusOpening(:final sitting) ||
    LotusResting(:final sitting) ||
    LotusOpen(:final sitting) => _shareDone(sitting),
  };

  static double _shareDone(Sitting sitting) =>
      sitting.progressAt(clock.now()).inMicroseconds /
      sitting.length.inMicroseconds;
}

/// The lake up to the top of the screen, with the way back over its sky.
class _View extends StatelessWidget {
  const new({required this.openness, required this.onBack});

  final ValueGetter<double> openness;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    // Only the hours of daylight are this bright.
    final isPale = colors.skyTop.computeLuminance() > 0.2;
    return AnnotatedRegion(
      value: (isPale ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light)
          .copyWith(statusBarColor: Colors.transparent),
      child: Stack(
        fit: StackFit.expand,
        children: [
          LotusScene(
            prahar: context.select<MomentCubit, Prahar>(
              (moment) => moment.state.prahar,
            ),
            openness: openness,
          ),
          SafeArea(
            bottom: false,
            child: Align(
              alignment: AlignmentDirectional.topStart,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.xl),
                child: DefaultTextStyle.merge(
                  style: TextStyle(color: colors.ink),
                  child: DiyaLink(label: 'Back', onPressed: onBack),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Words extends StatelessWidget {
  const new(this.state, {required this.onBegun});

  final LotusShown state;
  final VoidCallback onBegun;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<LotusCubit>();
    final state = this.state;
    final lamp = state.lamp;
    return SafeArea(
      top: false,
      bottom: false,
      child: ContentWidth(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Space.xl, 0, Space.xl, Space.l),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: switch (state) {
              LotusClosed(:final minutes, :final other) => [
                _Title(lamp),
                const _Line('How long will you sit?'),
                LengthChoice(
                  lengths: LotusCubit.lengths,
                  chosen: minutes,
                  onChosen: cubit.choose,
                ),
                if (other != null) _OtherLotus(other, when: 'begin'),
                const SizedBox(height: Space.m),
                _button('Begin', () => _begin(cubit)),
              ],
              LotusOpening(:final minutesLeft) => [
                _Title(lamp),
                _Line('${counted(minutesLeft, 'minute')} left'),
                const SizedBox(height: Space.m),
                _button('Pause', cubit.pause),
              ],
              LotusResting(:final minutesLeft, :final other) => [
                _Title(lamp),
                _Line('${counted(minutesLeft, 'minute')} left, resting'),
                if (other != null) _OtherLotus(other, when: 'go on'),
                const SizedBox(height: Space.m),
                _button('Go on', cubit.goOn),
                _again('Begin a new one', cubit),
              ],
              LotusOpen(:final sitting, :final isLit) => [
                const _Title('The lotus is open', isNews: true),
                _Line(
                  '${counted(sitting.length.inMinutes, 'minute')} with $lamp',
                ),
                const SizedBox(height: Space.m),
                if (isLit)
                  DiyaButton(
                    label: 'Sit again',
                    onPressed: _unlessSaving(cubit.sitAgain),
                  )
                else ...[
                  DiyaButton(
                    label: 'Light the lamp',
                    onPressed: _unlessSaving(() => unawaited(_light(cubit))),
                  ),
                  _again('Sit again', cubit),
                ],
              ],
            },
          ),
        ),
      ),
    );
  }

  VoidCallback? _unlessSaving(VoidCallback action) =>
      state.isSaving ? null : action;

  Widget _button(String label, Future<bool> Function() save) => DiyaButton(
    label: label,
    onPressed: _unlessSaving(() => unawaited(_feel(save))),
  );

  Widget _again(String label, LotusCubit cubit) => Center(
    child: DiyaLink(label: label, onPressed: _unlessSaving(cubit.sitAgain)),
  );

  Future<bool> _begin(LotusCubit cubit) async {
    final isSaved = await cubit.begin();
    if (isSaved) onBegun();
    return isSaved;
  }

  static Future<void> _feel(Future<bool> Function() save) async {
    if (await save()) Haptics.light();
  }

  /// The last lamp ends the day's work, so it is felt as more, as on Today.
  static Future<void> _light(LotusCubit cubit) async {
    final isLast = cubit.isLastUnlit;
    if (!await cubit.light()) return;
    isLast ? Haptics.finished() : Haptics.light();
  }
}

class _Title extends StatelessWidget {
  const new(this.text, {this.isNews = false});

  final String text;

  /// Whether a screen reader tells of it without being asked.
  final bool isNews;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    liveRegion: isNews,
    child: WholeWords(
      text,
      style: context.text.title,
      textAlign: TextAlign.center,
    ),
  );
}

class _Line extends StatelessWidget {
  const new(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: TextAlign.center,
    style: context.text.target.copyWith(color: context.colors.soft),
  );
}

/// Says that another lotus will rest, before the owner decides.
class _OtherLotus extends StatelessWidget {
  const new(this.other, {required this.when});

  final OtherLotus other;
  final String when;

  @override
  Widget build(BuildContext context) {
    final name = switch (other.name) {
      null => '',
      final name => ', with $name',
    };
    return Padding(
      padding: const EdgeInsets.only(top: Space.s),
      child: Text(
        'Another lotus is opening$name. It will rest when you $when.',
        textAlign: TextAlign.center,
        style: context.text.small,
      ),
    );
  }
}
