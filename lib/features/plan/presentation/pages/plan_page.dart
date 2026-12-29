import 'dart:math';

import 'package:diya/core/theme/space.dart';
import 'package:diya/core/theme/theme_context.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:diya/features/plan/presentation/cubits/plan_cubit.dart';
import 'package:diya/features/plan/presentation/cubits/plan_state.dart';
import 'package:diya/features/plan/presentation/widgets/plan_day_tile.dart';
import 'package:diya/shared/widgets/content_width.dart';
import 'package:diya/shared/widgets/page_section.dart';
import 'package:diya/shared/widgets/unreadable_page.dart';
import 'package:diya/shared/widgets/whole_words.dart';
import 'package:diya/shared/wording/day_and_month.dart';
import 'package:diya/shared/wording/drift_label.dart';
import 'package:diya/shared/wording/number_word.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// The second tab: every day of the plan, and when it should come.
class PlanPage extends StatelessWidget {
  const new({required this.onOpenDay, super.key});

  /// Told the number of the day to open.
  final ValueChanged<int> onOpenDay;

  @override
  Widget build(BuildContext context) => BlocBuilder<PlanCubit, PlanState>(
    builder: (context, state) => switch (state) {
      PlanLoading() => const Scaffold(),
      PlanFailed() => UnreadablePage(onRetry: context.read<PlanCubit>().retry),
      PlanReady() => Scaffold(
        body: SafeArea(child: _Days(state, onOpenDay: onOpenDay)),
      ),
    },
  );
}

/// The list, which finds the current day by itself when it opens, and again
/// whenever another day becomes the current one.
class _Days extends StatefulWidget {
  const new(this.state, {required this.onOpenDay});

  final PlanReady state;
  final ValueChanged<int> onOpenDay;

  @override
  State<_Days> createState() => _DaysState();
}

class _DaysState extends State<_Days> {
  /// The room above the current day, where the screen is high enough.
  static const double _above = 300;

  final _scroll = ScrollController();
  final GlobalKey _currentTile = GlobalKey();

  /// False for one frame, in which the list is laid out but not drawn. Where
  /// the current day stands is only known after that.
  bool _isPlaced = false;

  int get _current => widget.state.status.position;

  @override
  void initState() {
    super.initState();
    _findCurrent();
  }

  @override
  void didUpdateWidget(_Days old) {
    super.didUpdateWidget(old);
    if (_current != old.state.status.position) _findCurrent();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _findCurrent() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    final tile = _currentTile.currentContext!.findRenderObject()! as RenderBox;
    final position = _scroll.position;
    final top = RenderAbstractViewport.of(tile).getOffsetToReveal(tile, 0);
    final room = max<double>(0, position.viewportDimension - tile.size.height);
    position.jumpTo(
      (top.offset - min(_above, room)).clamp(0, position.maxScrollExtent),
    );
    if (!_isPlaced) setState(() => _isPlaced = true);
  });

  @override
  Widget build(BuildContext context) {
    final PlanReady(:phases, :rows, :status) = widget.state;
    final text = context.text;
    return Opacity(
      opacity: _isPlaced ? 1 : 0,
      child: SingleChildScrollView(
        controller: _scroll,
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
                  child: WholeWords(
                    '${numberInWords(rows.length)} days',
                    style: text.title,
                  ),
                ),
                Text(
                  '${driftLabel(status.drift)}. '
                  '${status.isComplete ? 'Ended' : 'Ends'} '
                  '${dayAndMonth(status.finishDate)}.',
                  style: text.body.copyWith(color: context.colors.soft),
                ),
                for (final Phase(:title, :from, :to) in phases)
                  PageSection(title, [
                    for (final row in rows)
                      if (row.number >= from && row.number <= to)
                        PlanDayTile(
                          key: row.number == _current
                              ? _currentTile
                              : ValueKey(row.number),
                          row: row,
                          onPressed: () => widget.onOpenDay(row.number),
                        ),
                  ]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
