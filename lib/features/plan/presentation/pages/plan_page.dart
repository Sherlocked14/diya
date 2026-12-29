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

/// The list, which finds the current day by itself: when it opens, whenever
/// another day becomes the current one, and when the screen or the text changes
/// size while that day is in sight.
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

  /// What the list was last laid out for. The width is its own: away from the
  /// open tab it follows a turn of the phone only on the way back.
  (Size, TextScaler, double width)? _sizes;

  /// Where the current day stood then, from the top of the list, and how much
  /// of the list the screen showed.
  ({double top, double bottom, double screen})? _place;

  int get _current => widget.state.status.position;

  @override
  void didUpdateWidget(_Days old) {
    super.didUpdateWidget(old);
    if (_current != old.state.status.position) _isPlaced = false;
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  bool get _isInSight {
    final place = _place;
    if (place == null) return false;
    final offset = _scroll.offset;
    return place.bottom > offset && place.top < offset + place.screen;
  }

  /// Runs while the list is being laid out: also beside another tab, but not
  /// under another page. A turn of the phone there is noticed on the way back.
  void _beforeLayout((Size, TextScaler, double width) sizes) {
    if (_sizes != sizes && _isInSight) _isPlaced = false;
    _sizes = sizes;
    WidgetsBinding.instance.addPostFrameCallback((_) => _afterLayout());
  }

  void _afterLayout() {
    if (!mounted) return;
    final tile = _currentTile.currentContext!.findRenderObject()! as RenderBox;
    final position = _scroll.position;
    final top = RenderAbstractViewport.of(tile).getOffsetToReveal(tile, 0);
    final height = tile.size.height;
    final screen = position.viewportDimension;
    // A keyboard on another tab lowers this one too, but only for a while.
    if (_place == null || View.of(context).viewInsets.bottom == 0) {
      _place = (top: top.offset, bottom: top.offset + height, screen: screen);
    }
    if (_isPlaced) return;
    final above = min(_above, max<double>(0, screen - height));
    position.jumpTo((top.offset - above).clamp(0, position.maxScrollExtent));
    setState(() => _isPlaced = true);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      _beforeLayout((
        MediaQuery.sizeOf(context),
        MediaQuery.textScalerOf(context),
        constraints.maxWidth,
      ));
      return Opacity(
        opacity: _isPlaced ? 1 : 0,
        // A screen reader keeps its place while nothing is drawn.
        alwaysIncludeSemantics: true,
        child: _List(
          widget.state,
          scroll: _scroll,
          currentTile: _currentTile,
          onOpenDay: widget.onOpenDay,
        ),
      );
    },
  );
}

class _List extends StatelessWidget {
  const new(
    this.state, {
    required this.scroll,
    required this.currentTile,
    required this.onOpenDay,
  });

  final PlanReady state;
  final ScrollController scroll;

  /// The key of the tile of the current day.
  final GlobalKey currentTile;

  final ValueChanged<int> onOpenDay;

  @override
  Widget build(BuildContext context) {
    final PlanReady(:phases, :rows, :status) = state;
    final text = context.text;
    return SingleChildScrollView(
      controller: scroll,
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
                        key: row.number == status.position
                            ? currentTile
                            : ValueKey(row.number),
                        row: row,
                        onPressed: () => onOpenDay(row.number),
                      ),
                ]),
            ],
          ),
        ),
      ),
    );
  }
}
