import 'dart:async';

import 'package:diya/core/theme/space.dart';
import 'package:diya/core/theme/theme_context.dart';
import 'package:diya/features/journey/domain/usecases/close_day.dart';
import 'package:diya/features/journey/presentation/cubits/close_day_cubit.dart';
import 'package:diya/features/journey/presentation/cubits/close_day_state.dart';
import 'package:diya/features/journey/presentation/widgets/closing_line_field.dart';
import 'package:diya/shared/haptics.dart';
import 'package:diya/shared/widgets/above_keyboard.dart';
import 'package:diya/shared/widgets/content_width.dart';
import 'package:diya/shared/widgets/diya_button.dart';
import 'package:diya/shared/widgets/diya_link.dart';
import 'package:diya/shared/widgets/diya_stepper.dart';
import 'package:diya/shared/widgets/page_section.dart';
import 'package:diya/shared/widgets/save_failed.dart';
import 'package:diya/shared/widgets/unreadable_page.dart';
import 'package:diya/shared/widgets/whole_words.dart';
import 'package:diya/shared/wording/counted.dart';
import 'package:diya/shared/wording/number_word.dart';
import 'package:diya/shared/wording/time_sat.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// Where the open day is closed, with its hours and one line about it.
class CloseDayPage extends StatelessWidget {
  const new({required this.onBack, super.key});

  /// Called when the owner goes back, and once the day is closed.
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<CloseDayCubit>();
    return BlocConsumer<CloseDayCubit, CloseDayState>(
      listenWhen: (_, state) => state is CloseDayOver,
      listener: (context, _) {
        // The owner may have left already, and opened another page.
        if (ModalRoute.of(context)?.isCurrent ?? true) onBack();
      },
      // The page keeps its content while it slides away.
      buildWhen: (_, state) => state is! CloseDayOver,
      builder: (context, state) => switch (state) {
        CloseDayLoading() || CloseDayOver() => const Scaffold(),
        CloseDayFailed() => UnreadablePage(onRetry: cubit.retry),
        CloseDayReady() => _Closing(state, cubit: cubit, onBack: onBack),
      },
    );
  }
}

class _Closing extends StatelessWidget {
  const new(this.state, {required this.cubit, required this.onBack});

  static const _lineTitle = 'One line about today';

  final CloseDayReady state;
  final CloseDayCubit cubit;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final CloseDayReady(
      :title,
      :unlit,
      :minutesSat,
      :hours,
      :line,
      :isSaving,
      :hasFailed,
    ) = state;
    final text = context.text;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: ContentWidth(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      Space.xl,
                      Space.pageTop,
                      Space.xl,
                      Space.l,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: DiyaLink(label: 'Not yet', onPressed: onBack),
                        ),
                        const SizedBox(height: Space.s),
                        Semantics(
                          header: true,
                          child: WholeWords('Close $title', style: text.title),
                        ),
                        const SizedBox(height: Space.s),
                        Text(_lampsLeft(unlit), style: text.body),
                        PageSection('Hours today', [
                          if (minutesSat > 0) ...[
                            Text(
                              'You sat for ${timeSat(minutesSat)}',
                              semanticsLabel:
                                  'You sat for '
                                  '${counted(minutesSat, 'minute')}',
                              style: text.body.copyWith(
                                color: context.colors.soft,
                              ),
                            ),
                            const SizedBox(height: Space.s),
                          ],
                          DiyaStepper(
                            value: hours,
                            valueLabel: hours == 1 ? '1 hour' : '$hours hours',
                            lessLabel: 'Fewer hours',
                            moreLabel: 'More hours',
                            onLess: isSaving || hours == 0
                                ? null
                                : cubit.fewerHours,
                            onMore: isSaving || hours == CloseDay.maxHours
                                ? null
                                : cubit.moreHours,
                          ),
                        ]),
                        PageSection(_lineTitle, [
                          AboveKeyboard(
                            around: (title, unlit, hasFailed),
                            child: Column(
                              children: [
                                ClosingLineField(
                                  label: _lineTitle,
                                  initialText: line,
                                  isReadOnly: isSaving,
                                  onChanged: cubit.lineChanged,
                                ),
                                const SizedBox(height: Space.l),
                                DiyaButton(
                                  label: 'Close the day',
                                  onPressed: isSaving
                                      ? null
                                      : () => unawaited(_close()),
                                ),
                              ],
                            ),
                          ),
                        ]),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (hasFailed) SaveFailed(failures: state.failures),
          ],
        ),
      ),
    );
  }

  Future<void> _close() async {
    if (await cubit.confirm()) Haptics.finished();
  }

  static String _lampsLeft(int unlit) {
    if (unlit == 0) return 'Every lamp is lit.';
    final lamps = unlit == 1 ? 'lamp is' : 'lamps are';
    return '${numberWord(unlit)} $lamps still unlit. '
        'You can close anyway, and your plan will remember what was left.';
  }
}
