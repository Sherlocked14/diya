import 'dart:async';

import 'package:diya/core/theme/space.dart';
import 'package:diya/core/theme/theme_context.dart';
import 'package:diya/features/plan/presentation/cubits/day_cubit.dart';
import 'package:diya/features/plan/presentation/cubits/day_state.dart';
import 'package:diya/features/plan/presentation/widgets/notes_field.dart';
import 'package:diya/features/plan/presentation/widgets/reading_list.dart';
import 'package:diya/shared/widgets/content_width.dart';
import 'package:diya/shared/widgets/diya_link.dart';
import 'package:diya/shared/widgets/page_section.dart';
import 'package:diya/shared/widgets/save_failed.dart';
import 'package:diya/shared/widgets/unreadable_page.dart';
import 'package:diya/shared/widgets/whole_words.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// Everything one day of the plan asks for, and the owner's notes on it.
class DayPage extends StatelessWidget {
  const new({required this.onBack, required this.onReopened, super.key});

  final VoidCallback onBack;

  /// Called once the day is open again.
  final VoidCallback onReopened;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<DayCubit>();
    return BlocBuilder<DayCubit, DayState>(
      builder: (context, state) => switch (state) {
        DayLoading() => const Scaffold(),
        DayFailed() => UnreadablePage(onRetry: cubit.retry),
        // The cubit saves the note as it closes, but that is only once the page
        // has slid away.
        DayReady() => PopScope(
          onPopInvokedWithResult: (_, _) => unawaited(cubit.flush()),
          child: _Day(
            state,
            cubit: cubit,
            onBack: onBack,
            onReopen: () => unawaited(_reopen(context, cubit)),
          ),
        ),
      },
    );
  }

  Future<void> _reopen(BuildContext context, DayCubit cubit) async {
    if (!await cubit.reopen() || !context.mounted) return;
    // The owner may have gone back in the meantime.
    if (ModalRoute.of(context)?.isCurrent ?? true) onReopened();
  }
}

class _Day extends StatelessWidget {
  const new(
    this.state, {
    required this.cubit,
    required this.onBack,
    required this.onReopen,
  });

  final DayReady state;
  final DayCubit cubit;
  final VoidCallback onBack;
  final VoidCallback onReopen;

  @override
  Widget build(BuildContext context) {
    final DayReady(:day, :read, :note, :isClosed, :hasFailed) = state;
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
                          child: DiyaLink(label: 'Back', onPressed: onBack),
                        ),
                        const SizedBox(height: Space.s),
                        Semantics(
                          header: true,
                          child: WholeWords(day.title, style: text.title),
                        ),
                        Text(
                          'Day ${day.number}. ${day.subtitle}.',
                          style: text.body.copyWith(color: context.colors.soft),
                        ),
                        if (day.reading.isNotEmpty)
                          PageSection('Read first', [
                            ReadingList(
                              items: day.reading,
                              read: read,
                              onToggle: isClosed
                                  ? null
                                  : (item) {
                                      if (!cubit.toggleRead(item.id)) return;
                                      unawaited(HapticFeedback.lightImpact());
                                    },
                            ),
                          ]),
                        if (day.practice.isNotEmpty)
                          PageSection('Practise', [
                            for (final line in day.practice)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: Space.xs,
                                ),
                                child: Text(line, style: text.body),
                              ),
                          ]),
                        if (day.make.isNotEmpty)
                          PageSection('Make', [
                            Text(day.make, style: text.body),
                          ]),
                        if (day.byHand case final byHand?)
                          PageSection('By your own hand', [
                            Text(
                              '$byHand No AI for this part.',
                              style: text.body,
                            ),
                          ]),
                        if (day.questions.isNotEmpty)
                          PageSection('Be ready to answer', [
                            for (final question in day.questions)
                              Text(question, style: text.body),
                          ]),
                        // The key keeps what is being typed when a section
                        // above comes or goes.
                        PageSection(key: const ValueKey('notes'), 'Notes', [
                          NotesField(
                            initialText: note,
                            around: (day, hasFailed),
                            onChanged: cubit.noteChanged,
                            onHide: () => unawaited(cubit.flush()),
                          ),
                        ]),
                        if (state.canReopen) ...[
                          const SizedBox(height: Space.s),
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: DiyaLink(
                              label: 'Reopen this day',
                              onPressed: state.isReopening ? null : onReopen,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (hasFailed) const SaveFailed(),
          ],
        ),
      ),
    );
  }
}
