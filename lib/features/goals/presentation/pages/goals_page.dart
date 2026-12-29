import 'package:diya/core/theme/space.dart';
import 'package:diya/core/theme/theme_context.dart';
import 'package:diya/features/goals/presentation/cubits/goals_cubit.dart';
import 'package:diya/features/goals/presentation/cubits/goals_state.dart';
import 'package:diya/features/goals/presentation/widgets/goal_form.dart';
import 'package:diya/features/goals/presentation/widgets/goal_removed.dart';
import 'package:diya/features/goals/presentation/widgets/goal_tile.dart';
import 'package:diya/shared/haptics.dart';
import 'package:diya/shared/widgets/content_width.dart';
import 'package:diya/shared/widgets/save_failed.dart';
import 'package:diya/shared/widgets/unreadable_page.dart';
import 'package:diya/shared/widgets/whole_words.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// The third tab: the owner's own goals, beside the plan.
class GoalsPage extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<GoalsCubit>();
    return BlocBuilder<GoalsCubit, GoalsState>(
      builder: (context, state) => switch (state) {
        GoalsLoading() => const Scaffold(),
        GoalsFailed() => UnreadablePage(onRetry: cubit.retry),
        GoalsReady() => Scaffold(
          body: SafeArea(child: _Goals(state, cubit: cubit)),
        ),
      },
    );
  }
}

class _Goals extends StatefulWidget {
  const new(this.state, {required this.cubit});

  final GoalsReady state;
  final GoalsCubit cubit;

  @override
  State<_Goals> createState() => _GoalsState();
}

class _GoalsState extends State<_Goals> {
  bool _isTyping = false;

  void _toggle(int id) {
    if (!widget.cubit.toggle(id, on: widget.state.today)) return;
    Haptics.light();
  }

  void _remove(int id) {
    final hasScreenReader = MediaQuery.accessibleNavigationOf(context);
    if (!widget.cubit.remove(id, hasScreenReader: hasScreenReader)) return;
    Haptics.light();
  }

  @override
  Widget build(BuildContext context) {
    final GoalsReady(:goals, :today, :removed, :hasFailed) = widget.state;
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
                        child: WholeWords('Your own goals', style: text.title),
                      ),
                      Text(
                        'Kept apart from the plan, so they never hold a day '
                        'open. Press and hold a goal to remove it.',
                        style: text.body.copyWith(color: context.colors.soft),
                      ),
                      const SizedBox(height: Space.m),
                      for (final goal in goals)
                        GoalTile(
                          key: ValueKey(goal.id),
                          goal: goal,
                          isTicked: goal.tickedOn.contains(today),
                          onToggle: () => _toggle(goal.id),
                          onRemove: () => _remove(goal.id),
                        ),
                      const SizedBox(height: Space.l),
                      Focus(
                        key: const ValueKey('form'),
                        canRequestFocus: false,
                        skipTraversal: true,
                        onFocusChange: (isTyping) =>
                            setState(() => _isTyping = isTyping),
                        child: GoalForm(
                          around: (goals.length, hasFailed),
                          onAdd: widget.cubit.add,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // On a low screen with a keyboard they could take all the room.
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: constraints.maxHeight / 2),
            child: _Messages(
              removed: removed,
              hasFailed: hasFailed,
              failures: widget.state.failures,
              keepsRoom: _isTyping,
              onUndo: widget.cubit.undoRemoval,
            ),
          ),
        ],
      ),
    );
  }
}

/// What stands below the scrolling part of the page.
class _Messages extends StatelessWidget {
  const new({
    required this.removed,
    required this.hasFailed,
    required this.failures,
    required this.keepsRoom,
    required this.onUndo,
  });

  /// ID of the goal that Undo would bring back, if there is one.
  final int? removed;

  final bool hasFailed;

  /// How many times saving has failed so far.
  final int failures;

  /// Whether the line for Undo has its place even when it is not there. While
  /// typing it must neither move the field nor cover it.
  final bool keepsRoom;

  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    primary: false,
    reverse: true,
    child: Column(
      children: [
        if (hasFailed) SaveFailed(failures: failures),
        if (removed != null || keepsRoom)
          Visibility(
            visible: removed != null,
            maintainSize: true,
            maintainAnimation: true,
            maintainState: true,
            // With a key of its own, each removal is read out.
            child: GoalRemoved(key: ValueKey(removed), onUndo: onUndo),
          ),
      ],
    ),
  );
}
