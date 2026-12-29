import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:clock/clock.dart';
import 'package:diya/core/theme/app_theme.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:diya/core/time/moment_cubit.dart';
import 'package:diya/core/time/prahar.dart';
import 'package:diya/features/goals/domain/entities/goal_repeat.dart';
import 'package:diya/features/goals/presentation/cubits/goals_cubit.dart';
import 'package:diya/features/goals/presentation/pages/goals_page.dart';
import 'package:diya/shared/widgets/diya_button.dart';
import 'package:diya/shared/widgets/diya_field.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/fake_goals_repository.dart';
import '../../../helpers/fonts.dart';
import '../../../helpers/haptics.dart';
import '../../../helpers/reading.dart';
import '../../../helpers/screen.dart';

const _failure = 'That could not be saved. Try again.';
const _today = AppDate(2027, 1, 1);
const _about =
    'Kept apart from the plan, so they never hold a day open. '
    'Press and hold a goal to remove it.';

void main() {
  final three = [
    goal(1, 'Water the plants'),
    goal(2, 'One hour of walking', tickedOn: {1}),
    goal(3, 'Call home', repeat: GoalRepeat.once),
  ];

  late FakeGoalsRepository goals;
  late DateTime now;
  late List<Object?> haptics;

  final field = find.byType(EditableText);
  final addButton = find.byType(DiyaButton);

  setUpAll(loadFonts);
  setUp(() {
    goals = FakeGoalsRepository()..deliver(three);
    now = DateTime(2027, 1, 1, 10);
  });

  Future<void> atNow(Future<void> Function() run) =>
      withClock(Clock(() => now), run);

  Future<void> open(WidgetTester tester) => atNow(() async {
    haptics = recordHaptics(tester);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.of(Prahar.yaman),
        home: BlocProvider(
          create: (_) => MomentCubit(),
          child: BlocProvider(
            create: (context) => GoalsCubit(goals, context.read()),
            child: const GoalsPage(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  });

  Finder row(String text) => find.textContaining(text, findRichText: true);

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pump();
    await tester.pump();
  }

  Future<void> hold(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.longPress(finder);
    await tester.pump();
  }

  Future<void> add(WidgetTester tester, String text) async {
    await tester.enterText(field, text);
    await tap(tester, addButton);
  }

  String typed(WidgetTester tester) =>
      tester.widget<EditableText>(field).controller.text;

  void expectTicked(WidgetTester tester, String text, {required bool isOn}) =>
      expect(
        tester.getSemantics(row(text)),
        isSemantics(hasToggledState: true, isToggled: isOn),
        reason: text,
      );

  bool isChosen(WidgetTester tester, String choice) =>
      tester.getSemantics(find.text(choice)).flagsCollection.isSelected ==
      Tristate.isTrue;

  group('what is shown', () {
    testWidgets('is every part, in order', (tester) async {
      await open(tester);
      final tops = [
        for (final part in [
          find.text('Your own goals'),
          find.text(_about),
          row('Water the plants, every day'),
          row('One hour of walking, every day'),
          row('Call home'),
          field,
          find.text('Every day'),
          find.text('Add goal'),
        ])
          tester.getTopLeft(part).dy,
      ];
      expect(tops, [...tops]..sort());
      expect(find.text('A new goal'), findsOneWidget);
      expect(row('Call home, every day'), findsNothing);
      expect(isChosen(tester, 'Every day'), isTrue);
      expect(isChosen(tester, 'Just once'), isFalse);
      expect(find.text(_failure), findsNothing);
    });

    testWidgets('a daily goal is unticked the next day', (tester) async {
      now = DateTime(2027, 1, 2, 3, 59);
      await open(tester);
      expectTicked(tester, 'One hour of walking', isOn: true);
      now = DateTime(2027, 1, 2, 4);
      await atNow(() => tester.pump(const Duration(minutes: 1)));
      await tester.pump();
      expectTicked(tester, 'One hour of walking', isOn: false);
      await tap(tester, row('One hour of walking'));
      expect(goals.saves, [
        (goal: 2, on: const AppDate(2027, 1, 2), ticked: true),
      ]);
    });

    testWidgets('goals that cannot be read say so', (tester) async {
      goals.fail();
      await open(tester);
      expect(find.textContaining('could not be read'), findsOneWidget);
      goals.deliverToNext(three);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Your own goals'), findsOneWidget);
    });
  });

  testWidgets('choosing another repeat ticks, the same one does not', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, find.text('Every day'));
    expect(haptics, isEmpty);
    await tap(tester, find.text('Just once'));
    expect(haptics, [tick]);
  });

  testWidgets('each failure is felt', (tester) async {
    await open(tester);
    goals.onSave = () async => throw Exception('disk full');
    await tap(tester, row('Water'));
    await add(tester, 'Swim');
    expect(haptics, [light, refused, refused]);
    await hold(tester, row('One hour'));
    await tester.pump(const Duration(seconds: 4));
    await tester.pump();
    expect(haptics.skip(3), [light, refused]);
  });

  testWidgets('ticking is felt, unticking is not', (tester) async {
    await open(tester);
    await tap(tester, row('Water'));
    expect(haptics, [light]);
    await tap(tester, row('One hour'));
    expect(haptics, hasLength(1));
    // Only the saved values are shown.
    expectTicked(tester, 'Water', isOn: false);
    goals.deliver([
      goal(1, 'Water the plants', tickedOn: {1}),
    ]);
    await tester.pumpAndSettle();
    expectTicked(tester, 'Water', isOn: true);
  });

  group('adding', () {
    testWidgets('an empty goal is not added', (tester) async {
      await open(tester);
      for (final text in ['', '   ']) {
        await add(tester, text);
        expect(goals.saves, isEmpty);
      }
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(goals.saves, isEmpty);
      expect(tester.testTextInput.isVisible, isFalse);
    });

    testWidgets('nothing leads to the field instead', (tester) async {
      await open(tester);
      final keyboard = tester.testTextInput;
      bool hasFocus() => tester.widget<EditableText>(field).focusNode.hasFocus;
      expect((hasFocus(), keyboard.isVisible), (false, false));
      await tap(tester, addButton);
      expect((hasFocus(), keyboard.isVisible), (true, true));

      // The back button puts the keyboard away, and the field keeps the focus.
      keyboard.hide();
      await tester.pump();
      expect((hasFocus(), keyboard.isVisible), (true, false));
      await tap(tester, addButton);
      expect((hasFocus(), keyboard.isVisible), (true, true));
      expect(goals.saves, isEmpty);
    });

    testWidgets('clears the field, and keeps the choice', (tester) async {
      await open(tester);
      await tap(tester, find.text('Just once'));
      expect(isChosen(tester, 'Just once'), isTrue);
      expect(isChosen(tester, 'Every day'), isFalse);
      await add(tester, ' Call home\nsoon ');
      expect(typed(tester), isEmpty);
      await add(tester, 'Swim');
      await tap(tester, find.text('Every day'));
      await add(tester, 'Read');
      expect(goals.saves, [
        (added: 'Call home soon', repeat: GoalRepeat.once, on: _today),
        (added: 'Swim', repeat: GoalRepeat.once, on: _today),
        (added: 'Read', repeat: GoalRepeat.daily, on: _today),
      ]);
    });

    testWidgets('works from the Done key', (tester) async {
      await open(tester);
      await tester.enterText(field, 'Swim');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(goals.saves, hasLength(1));
      expect(typed(tester), isEmpty);
    });

    testWidgets('holds 60 code points', (tester) async {
      await open(tester);
      for (final letter in ['a', 'आ', '😀']) {
        goals.saves.clear();
        await add(tester, letter * 60);
        await add(tester, letter * 61);
        expect(goals.saves, [
          for (var i = 0; i < 2; i++)
            (added: letter * 60, repeat: GoalRepeat.daily, on: _today),
        ]);
      }
    });

    testWidgets('a word still being composed is cut to 60', (tester) async {
      await open(tester);
      await tester.showKeyboard(field);
      final text = 'a' * 65;
      tester.testTextInput.updateEditingValue(
        TextEditingValue(
          text: text,
          selection: const TextSelection.collapsed(offset: 65),
          composing: const TextRange(start: 0, end: 65),
        ),
      );
      await tester.pump();
      expect(typed(tester), text);
      await tap(tester, addButton);
      expect(goals.saves, [
        (added: 'a' * 60, repeat: GoalRepeat.daily, on: _today),
      ]);
    });

    testWidgets('two quick taps add one goal', (tester) async {
      await open(tester);
      final slow = Completer<void>();
      goals.onSave = () => slow.future;
      await tester.enterText(field, 'Swim');
      await tester.tap(addButton);
      await tester.tap(addButton);
      await tester.pump();
      await tester.tap(addButton);
      expect(goals.saves, hasLength(1));
      expect(typed(tester), 'Swim');
      slow.complete();
      await tester.pump();
      expect(typed(tester), isEmpty);
      await tester.tap(addButton);
      expect(goals.saves, hasLength(1));
    });

    testWidgets('keeps what is typed while the goal is being saved', (
      tester,
    ) async {
      await open(tester);
      final slow = Completer<void>();
      goals.onSave = () => slow.future;
      await add(tester, 'Swim');
      await tester.enterText(field, 'Something else');
      slow.complete();
      await tester.pump();
      expect(typed(tester), 'Something else');
    });

    testWidgets('that fails keeps the text and says so', (tester) async {
      await open(tester);
      goals.onSave = () async => throw Exception('disk full');
      await add(tester, 'Swim');
      expect(typed(tester), 'Swim');
      expect(find.text(_failure), findsOneWidget);
      expect(
        tester.getSemantics(find.text(_failure)),
        isSemantics(isLiveRegion: true),
      );
      goals.onSave = () async {};
      await tap(tester, addButton);
      expect(typed(tester), isEmpty);
      expect(find.text(_failure), findsNothing);
    });
  });

  group('removing', () {
    testWidgets('a long press removes a goal, and Undo brings it back', (
      tester,
    ) async {
      await open(tester);
      await hold(tester, row('One hour'));
      expect(row('One hour'), findsNothing);
      expect(haptics, [light]);
      expect(find.text('Goal removed.').hitTestable(), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await tap(tester, find.text('Undo'));
      expect(find.text('Goal removed.').hitTestable(), findsNothing);
      expect(haptics, hasLength(1));
      expectTicked(tester, 'One hour', isOn: true);
      final tops = [
        for (final goal in three) tester.getTopLeft(row(goal.text)).dy,
      ];
      expect(tops, [...tops]..sort());
      await tester.pump(const Duration(seconds: 10));
      expect(goals.saves, isEmpty);
    });

    testWidgets('is final after four seconds', (tester) async {
      await open(tester);
      await hold(tester, row('One hour'));
      await tester.pump(const Duration(milliseconds: 3800));
      expect(find.text('Undo').hitTestable(), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 201));
      expect(find.text('Undo').hitTestable(), findsNothing);
      expect(goals.saves, [(removed: 2, on: _today)]);
    });

    testWidgets('that fails brings the goal back and says so', (tester) async {
      await open(tester);
      goals.onSave = () async => throw Exception('disk full');
      await hold(tester, row('One hour'));
      await tester.pump(const Duration(seconds: 4));
      await tester.pump();
      expect(row('One hour'), findsOneWidget);
      expect(find.text(_failure), findsOneWidget);
    });

    testWidgets('leaving the page writes it', (tester) async {
      await open(tester);
      await hold(tester, row('One hour'));
      await tester.pumpWidget(const SizedBox());
      expect(goals.saves, hasLength(1));
    });
  });

  group('a screen reader', () {
    void turnOn(WidgetTester tester) {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(accessibleNavigation: true);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
    }

    testWidgets('goes from top to bottom', (tester) async {
      setScreen(tester, const Size(360, 1000));
      goals.onSave = () async => throw Exception('disk full');
      await open(tester);
      await tap(tester, row('Water'));
      await hold(tester, row('One hour'));
      final nodes = tester.semantics.simulatedAccessibilityTraversal().toList();
      expect(nodes.map((node) => node.label), [
        'Your own goals',
        _about,
        'Water the plants, every day',
        'Call home',
        'New goal\nA new goal',
        'Every day',
        'Just once',
        'Add goal',
        _failure,
        'Goal removed.',
        'Undo',
      ]);
      expect(nodes.first, isSemantics(isHeader: true));
      for (final i in [2, 3, 5, 6, 7, 10]) {
        expect(nodes[i], isSemantics(isButton: true, hasTapAction: true));
        expect(nodes[i].rect.size.shortestSide, greaterThanOrEqualTo(48));
      }
      expect(nodes[4], isSemantics(isTextField: true));
      for (final i in [8, 9]) {
        expect(nodes[i], isSemantics(isLiveRegion: true));
      }
    });

    testWidgets('can remove a goal by name, with ten seconds for Undo', (
      tester,
    ) async {
      turnOn(tester);
      await open(tester);
      const action = CustomSemanticsAction(label: 'Remove goal');
      final node = tester.getSemantics(row('One hour'));
      expect(node, isSemantics(customActions: [action]));
      tester.semantics.customAction(
        find.semantics.byLabel('One hour of walking, every day'),
        action,
      );
      await tester.pump();
      await tester.pump();
      expect(row('One hour'), findsNothing);
      await tester.pump(const Duration(milliseconds: 9900));
      expect(find.text('Undo').hitTestable(), findsOneWidget);
      expect(goals.saves, isEmpty);
      await tester.pump(const Duration(milliseconds: 101));
      expect(goals.saves, hasLength(1));
    });

    testWidgets('hears of each goal removed', (tester) async {
      await open(tester);
      await hold(tester, row('One hour'));
      final first = tester.getSemantics(find.text('Goal removed.')).id;
      await hold(tester, row('Water'));
      // The same words in the same node would not be read out again.
      expect(tester.getSemantics(find.text('Goal removed.')).id, isNot(first));
    });
  });

  group('typing', () {
    /// Opens the keyboard at the end of a list of [count] goals.
    Future<void> type(WidgetTester tester, {required int count}) async {
      goals.deliver([
        for (var id = 1; id <= count; id++) goal(id, 'Goal $id.'),
      ]);
      await open(tester);
      await tap(tester, field);
      for (final share in [0.4, 1.0]) {
        tester.view.viewInsets = FakeViewPadding(bottom: 280 * share);
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle();
    }

    /// The lowest a thing can be without going behind the keyboard, or behind
    /// what stands on it.
    double floor(WidgetTester tester) => tester
        .getRect(
          find
              .descendant(
                of: find.byType(GoalsPage),
                matching: find.byType(SingleChildScrollView),
              )
              .first,
        )
        .bottom;

    for (final (size, scale) in [
      (const Size(360, 640), 1.0),
      (const Size(360, 640), 1.3),
      (const Size(320, 640), 2.0),
      (const Size(411, 860), 1.0),
    ]) {
      for (final count in [2, 12]) {
        testWidgets('is never moved or hidden by the line for Undo, '
            '$count goals, ${size.width} at $scale', (tester) async {
          setScreen(tester, size, textScale: scale);
          await type(tester, count: count);
          void expectInSight() {
            expect(
              tester.getRect(find.byType(DiyaField)).top,
              greaterThanOrEqualTo(0),
            );
            // The largest text leaves room for the field only.
            final lowest = scale < 2 ? addButton : find.byType(DiyaField);
            expect(
              tester.getRect(lowest).bottom,
              lessThanOrEqualTo(floor(tester)),
            );
            expect(floor(tester), lessThanOrEqualTo(size.height - 280));
          }

          expectInSight();
          final floorBefore = floor(tester);
          // The one nearest to the field that can be reached.
          final last = row('Goal $count.');
          if (last.hitTestable().evaluate().isEmpty) {
            await tester.drag(
              find.byType(Scrollable).first,
              const Offset(0, 80),
            );
            await tester.pumpAndSettle();
          }
          final before = tester.getTopLeft(field).dy;
          final height = tester.getRect(last).height;
          await tester.longPress(last);
          await tester.pumpAndSettle();
          // Only the goal's own row can have moved it.
          final after = tester.getTopLeft(field).dy;
          expect(floor(tester), floorBefore);
          expect(before - after, inInclusiveRange(-80, height + 40));
          expectInSight();
          await tester.pump(const Duration(seconds: 4));
          await tester.pumpAndSettle();
          expect(tester.getTopLeft(field).dy, after);
          expect(floor(tester), floorBefore);
        });
      }
    }

    testWidgets('stays in sight when Undo or a new goal pushes it down', (
      tester,
    ) async {
      setScreen(tester, const Size(360, 640));
      await type(tester, count: 8);
      await tester.longPress(row('Goal 8.'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(addButton).bottom,
        lessThanOrEqualTo(floor(tester)),
      );
      goals.deliver([for (var id = 1; id <= 9; id++) goal(id, 'Goal $id.')]);
      await tester.pumpAndSettle();
      expect(
        tester.getRect(addButton).bottom,
        lessThanOrEqualTo(floor(tester)),
      );
    });

    testWidgets('a long goal grows the field, all of it in sight', (
      tester,
    ) async {
      setScreen(tester, const Size(360, 640), textScale: 1.3);
      await type(tester, count: 8);
      final height = tester.getSize(find.byType(DiyaField)).height;
      await tester.enterText(field, 'long words ' * 6);
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byType(DiyaField)).height,
        greaterThan(height),
      );
      expect(
        tester.getRect(addButton).bottom,
        lessThanOrEqualTo(floor(tester)),
      );
    });

    for (final (size, scale) in [
      (const Size(320, 640), 2.0),
      (const Size(640, 360), 1.0),
    ]) {
      testWidgets('three lines are all in sight, $size at $scale', (
        tester,
      ) async {
        setScreen(tester, size, textScale: scale);
        final keyboard = size.width > size.height ? 200.0 : 280.0;
        goals.deliver([for (var id = 1; id <= 4; id++) goal(id, 'Goal $id.')]);
        await open(tester);
        await tap(tester, field);
        tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
        await tester.pumpAndSettle();
        void expectInSight(String reason) {
          final rect = tester.getRect(find.byType(DiyaField));
          expect(rect.top, greaterThanOrEqualTo(0), reason: reason);
          expect(
            rect.bottom,
            lessThanOrEqualTo(floor(tester) + 0.01),
            reason: reason,
          );
        }

        expectInSight('empty');
        await tester.enterText(field, 'W' * 60);
        await tester.pumpAndSettle();
        expect(
          tester.getSize(find.byType(DiyaField)).height,
          greaterThanOrEqualTo(3 * 24 * scale),
        );
        expectInSight('typed');
        goals.deliver([for (var id = 1; id <= 5; id++) goal(id, 'Goal $id.')]);
        await tester.pumpAndSettle();
        expectInSight('pushed down');
      });
    }

    testWidgets('can be reached in landscape, whatever the page says', (
      tester,
    ) async {
      for (final scale in [1.0, 1.3, 2.0]) {
        setScreen(tester, const Size(640, 360), textScale: scale);
        goals
          ..deliver(three)
          ..onSave = () async => throw Exception('disk full');
        await open(tester);
        await tap(tester, field);
        tester.view.viewInsets = const FakeViewPadding(bottom: 200);
        await tester.pumpAndSettle();
        await add(tester, 'Swim');
        await hold(tester, row('Water'));
        await tap(tester, field);
        await tester.pumpAndSettle();
        expect(find.text(_failure), findsOneWidget);
        expect(find.text('Undo').hitTestable(), findsOneWidget);
        final caret = tester.state<EditableTextState>(field).renderEditable;
        final top = caret.localToGlobal(Offset.zero).dy;
        expect(top, greaterThanOrEqualTo(0), reason: '$scale');
        expect(top + 24 * scale, lessThanOrEqualTo(floor(tester) + 0.01));
        expect(tester.takeException(), isNull);
        await tester.pump(const Duration(seconds: 4));
      }
    });
  });

  testWidgets('every goal fits every screen', (tester) async {
    final unbroken = 'w' * 60;
    const hindi = 'रोज़ एक घंटा टहलना और फिर माँ को फ़ोन करना नहीं भूलना है';
    for (final (size, scale) in screens) {
      setScreen(tester, size, textScale: scale);
      goals
        ..onSave = (() async => throw Exception('disk full'))
        ..deliver([
          goal(1, unbroken),
          goal(2, hindi, tickedOn: {1}),
          goal(3, 'Going'),
        ]);
      await open(tester);
      await add(tester, unbroken);
      await hold(tester, row('Going'));
      final reason = '$size, $scale times';
      expect(find.text(_failure), findsOneWidget, reason: reason);
      await expectReadable(tester, size, reason: reason, unbroken: unbroken);
      await tester.ensureVisible(addButton);
      await tester.pump();
      expect(addButton.hitTestable(), findsOneWidget, reason: reason);
      expect(find.text('Undo').hitTestable(), findsOneWidget, reason: reason);
      await tester.pump(const Duration(seconds: 4));
    }
  });
}
