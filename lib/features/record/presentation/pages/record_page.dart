import 'dart:async';

import 'package:diya/core/theme/space.dart';
import 'package:diya/core/theme/theme_context.dart';
import 'package:diya/features/record/domain/entities/backup.dart';
import 'package:diya/features/record/presentation/cubits/backup_cubit.dart';
import 'package:diya/features/record/presentation/cubits/backup_state.dart';
import 'package:diya/features/record/presentation/cubits/record_cubit.dart';
import 'package:diya/features/record/presentation/cubits/record_state.dart';
import 'package:diya/features/record/presentation/widgets/diary_entry_tile.dart';
import 'package:diya/features/record/presentation/widgets/hours_chart.dart';
import 'package:diya/features/record/presentation/widgets/restore_question.dart';
import 'package:diya/shared/widgets/content_width.dart';
import 'package:diya/shared/widgets/diya_link.dart';
import 'package:diya/shared/widgets/footer_message.dart';
import 'package:diya/shared/widgets/unreadable_page.dart';
import 'package:diya/shared/widgets/whole_words.dart';
import 'package:diya/shared/wording/counted.dart';
import 'package:diya/shared/wording/drift_label.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// The fourth tab: what has been done, and the way to back it up.
class RecordPage extends StatelessWidget {
  const new({required this.pond, required this.onOpenVerse, super.key});

  /// What the hours have grown into, which takes no room before there is any.
  final Widget pond;

  /// Told the number of the day whose verse to open.
  final ValueChanged<int> onOpenVerse;

  Future<void> _ask(BuildContext context, Backup backup) async {
    final cubit = context.read<BackupCubit>();
    await askToRestore(context, backup) ? cubit.restore() : cubit.cancel();
  }

  @override
  Widget build(BuildContext context) => BlocListener<BackupCubit, BackupState>(
    listener: (context, state) {
      if (state case BackupAsking(:final backup)) {
        unawaited(_ask(context, backup));
      }
    },
    child: BlocBuilder<RecordCubit, RecordState>(
      builder: (context, state) => switch (state) {
        RecordLoading() => const Scaffold(),
        RecordFailed() => UnreadablePage(
          onRetry: context.read<RecordCubit>().retry,
        ),
        RecordReady() => Scaffold(
          body: SafeArea(
            child: _Record(state, pond: pond, onOpenVerse: onOpenVerse),
          ),
        ),
      },
    ),
  );
}

class _Record extends StatelessWidget {
  const new(this.state, {required this.pond, required this.onOpenVerse});

  final RecordReady state;
  final Widget pond;
  final ValueChanged<int> onOpenVerse;

  @override
  Widget build(BuildContext context) {
    final RecordReady(:entries) = state;
    final text = context.text;
    return LayoutBuilder(
      builder: (context, constraints) => Column(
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
                      Semantics(
                        header: true,
                        child: WholeWords(_title, style: text.title),
                      ),
                      Text(
                        _summary,
                        style: text.body.copyWith(color: context.colors.soft),
                      ),
                      pond,
                      if (entries.isNotEmpty) ...[
                        const SizedBox(height: Space.l),
                        HoursChart(
                          hours: {
                            for (final entry in entries) entry.day: entry.hours,
                          },
                          totalDays: state.status.totalDays,
                        ),
                      ],
                      const SizedBox(height: Space.m),
                      for (final entry in entries)
                        DiaryEntryTile(
                          key: ValueKey(entry.day),
                          entry: entry,
                          onPressed: () => onOpenVerse(entry.day),
                        ),
                      const SizedBox(height: Space.m),
                      const _BackupLinks(),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // Large text on a low screen could take all the room.
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: constraints.maxHeight / 2),
            child: const _BackupMessage(),
          ),
        ],
      ),
    );
  }

  String get _title {
    if (state.entries.isEmpty) return 'No hours yet';
    final hours = counted(state.hours, 'hour');
    return state.status.isComplete ? '$hours in all' : '$hours so far';
  }

  String get _summary {
    if (state.entries.isEmpty) {
      return 'Each day you close adds its hours and its line to this page.';
    }
    final closed = '${counted(state.entries.length, 'day')} closed.';
    final drift = driftLabel(state.status.drift);
    return state.status.isComplete
        ? '$closed Finished ${drift.toLowerCase()}.'
        : '$closed $drift.';
  }
}

class _BackupLinks extends StatelessWidget {
  const new();

  /// A message makes the page lower, which would hide the links under it.
  void _keepInSight(BuildContext context) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        // Scrollable.ensureVisible would also open this tab from another one.
        Scrollable.of(context).position.ensureVisible(
          context.findRenderObject()!,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        );
      });

  @override
  Widget build(BuildContext context) => BlocConsumer<BackupCubit, BackupState>(
    listenWhen: (_, state) => state is BackupIdle && state.message != null,
    listener: (context, _) => _keepInSight(context),
    builder: (context, state) {
      final gold = context.colors.gold;
      final cubit = context.read<BackupCubit>();
      final isIdle = state is BackupIdle;
      return Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: Space.l,
        children: [
          DiyaLink(
            label: 'Export a backup',
            lineColor: gold,
            onPressed: isIdle ? cubit.export : null,
          ),
          DiyaLink(
            label: 'Restore',
            lineColor: gold,
            onPressed: isIdle ? cubit.choose : null,
          ),
        ],
      );
    },
  );
}

class _BackupMessage extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) =>
      switch (context.watch<BackupCubit>().state) {
        BackupIdle(:final message?) => SingleChildScrollView(
          primary: false,
          child: FooterMessage(message),
        ),
        _ => const SizedBox.shrink(),
      };
}
