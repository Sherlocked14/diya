import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:clock/clock.dart';
import 'package:diya/core/theme/app_theme.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:diya/core/time/prahar.dart';
import 'package:diya/features/journey/domain/entities/journey_progress.dart';
import 'package:diya/features/journey/domain/usecases/close_day.dart';
import 'package:diya/features/journey/presentation/cubits/close_day_cubit.dart';
import 'package:diya/features/journey/presentation/cubits/closing_drafts.dart';
import 'package:diya/features/journey/presentation/pages/close_day_page.dart';
import 'package:diya/shared/widgets/diya_button.dart';
import 'package:diya/shared/widgets/diya_field.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/fake_repositories.dart';
import '../../../helpers/fake_sitting_repository.dart';
import '../../../helpers/fonts.dart';
import '../../../helpers/haptics.dart';
import '../../../helpers/plan_days.dart';
import '../../../helpers/reading.dart';
import '../../../helpers/screen.dart';

const _failure = 'That could not be saved. Try again.';
const _anyway =
    'You can close anyway, and your plan will remember what was left.';
const _allLit = 'Every lamp is lit.';

void main() {
  final day8 = planDay(8);
  final [_, practise, build, _, push] = day8.targets;
  final items = {for (final item in day8.reading) item.id};

  late FakePlanRepository plan;
  late FakeJourneyRepository journey;
  late FakeSittingRepository sittings;
  late ClosingDrafts drafts;
  late DateTime now;
  late GlobalKey<NavigatorState> navigator;

  setUpAll(loadFonts);
  setUp(() {
    plan = FakePlanRepository()..deliver();
    journey = FakeJourneyRepository()..deliver(begun(firstDay: 8));
    sittings = FakeSittingRepository()..deliver([]);
    drafts = ClosingDrafts();
    now = DateTime(2027, 1, 1, 22);
  });

  Future<T> atNow<T>(Future<T> Function() run) =>
      withClock(Clock(() => now), run);

  Route<void> route() => MaterialPageRoute(
    builder: (_) => BlocProvider(
      create: (_) => CloseDayCubit(
        plan,
        journey,
        sittings,
        CloseDay(plan, journey),
        drafts,
      ),
      child: CloseDayPage(onBack: () => navigator.currentState!.pop()),
    ),
  );

  /// Opens the page over another page.
  Future<void> open(WidgetTester tester, [JourneyProgress? progress]) =>
      atNow(() async {
        // An open page would leave when its day closes.
        await tester.pumpWidget(const SizedBox());
        if (progress != null) journey.deliver(progress);
        navigator = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            theme: AppTheme.of(Prahar.bihag),
            navigatorKey: navigator,
            home: const Scaffold(body: Text('home')),
          ),
        );
        navigator.currentState!.push(route()).ignore();
        await tester.pumpAndSettle();
      });

  Future<void> deliver(WidgetTester tester, JourneyProgress progress) =>
      atNow(() async {
        journey.deliver(progress);
        await tester.pumpAndSettle();
      });

  Finder labelled(String label) => find.bySemanticsLabel(label);
  final closeButton = find.byType(DiyaButton);
  final field = find.byType(EditableText);
  String typed(WidgetTester tester) =>
      tester.widget<EditableText>(field).controller.text;

  Future<void> tap(WidgetTester tester, Finder finder, {int times = 1}) =>
      atNow(() async {
        for (var i = 0; i < times; i++) {
          await tester.ensureVisible(finder);
          await tester.tap(finder);
          await tester.pump();
          await tester.pump();
        }
      });

  bool isEnabled(WidgetTester tester, Finder finder) =>
      tester.getSemantics(finder).flagsCollection.isEnabled == Tristate.isTrue;

  Object saved({int hours = 8, String line = ''}) =>
      (closed: day8, hours: hours, line: line, on: const AppDate(2027, 1, 1));

  final day8Closed = begun(
    firstDay: 8,
    logs: {8: closedLog(8, on: 1, copy: day8)},
  );

  group('what is shown', () {
    testWidgets('is every part, in order', (tester) async {
      await open(tester);
      final tops = [
        for (final text in [
          'Not yet',
          'Close SyncKit',
          'Five lamps are still unlit. $_anyway',
          'Hours today',
          '8',
          'One line about today',
          'What will you remember?',
          'Close the day',
        ])
          tester.getTopLeft(find.text(text)).dy,
      ];
      expect(tops, [...tops]..sort());
      expect(find.text(_failure), findsNothing);
    });

    testWidgets('closing with four lamps unlit says so', (tester) async {
      await open(
        tester,
        begun(
          firstDay: 8,
          lit: {
            8: {build.id, 'gone'},
          },
          // Not all of it, so the Read lamp is unlit.
          read: {
            8: {items.first},
          },
        ),
      );
      expect(find.text('Four lamps are still unlit. $_anyway'), findsOneWidget);
    });

    testWidgets('the sentence follows the lamps', (tester) async {
      final others = {for (final target in day8.targets.skip(1)) target.id};
      await open(tester);
      for (final (lit, read, sentence) in [
        (others, <String>{}, 'One lamp is still unlit. $_anyway'),
        (others, items, _allLit),
        ({practise.id, push.id}, items, 'Two lamps are still unlit. $_anyway'),
      ]) {
        await deliver(
          tester,
          begun(firstDay: 8, lit: {8: lit}, read: {8: read}),
        );
        expect(find.text(sentence), findsOneWidget);
      }
    });
  });

  group('the hours', () {
    testWidgets('each hour ticks, until there are no more', (tester) async {
      final felt = recordHaptics(tester);
      await open(tester);
      await tap(tester, labelled('More hours'), times: 9);
      expect(felt, List.filled(8, tick));
    });

    testWidgets('hours stay between 0 and 16', (tester) async {
      await open(tester);
      final fewer = labelled('Fewer hours');
      final more = labelled('More hours');
      await tap(tester, fewer, times: 10);
      expect(find.text('0'), findsOneWidget);
      expect(isEnabled(tester, fewer), isFalse);
      expect(isEnabled(tester, more), isTrue);
      await tap(tester, more, times: 20);
      expect(find.text('16'), findsOneWidget);
      expect(isEnabled(tester, more), isFalse);
      expect(isEnabled(tester, fewer), isTrue);
      await tap(tester, closeButton);
      expect(journey.saves, [saved(hours: 16)]);
    });

    testWidgets('stop at 0 and 16 for two taps in one frame', (tester) async {
      await open(tester);
      for (final (label, almost, last) in [
        ('More hours', 7, '16'),
        ('Fewer hours', 15, '0'),
      ]) {
        final button = labelled(label);
        await tap(tester, button, times: almost);
        await tester.tap(button);
        await tester.tap(button);
        await tester.pump();
        await tester.pump();
        expect(find.text(last), findsOneWidget);
      }
    });

    testWidgets('are announced when they change', (tester) async {
      await open(tester);
      await tap(tester, labelled('More hours'));
      expect(
        tester.getSemantics(find.text('9')),
        isSemantics(label: '9 hours', isLiveRegion: true),
      );
      await tap(tester, labelled('Fewer hours'), times: 8);
      expect(tester.getSemantics(find.text('1')), isSemantics(label: '1 hour'));
    });
  });

  group('the time sat', () {
    final ten = DateTime(2027, 1, 1, 10);

    /// As much as is asked for, with one lamp after the other.
    void sit(int minutes, {int day = 8}) => sittings.deliver([
      for (var done = 0; done < minutes; done += 90)
        sittingAt(
          ten.add(Duration(minutes: done)),
          day: day,
          targetId: done == 0 ? 'd08-build' : 'd08-practise',
          minutes: 90,
          stopped: minutes - done < 90 ? minutes - done : 90,
        ),
    ]);

    void expectHours(int hours, {String? sat}) {
      expect(find.text('$hours'), findsOneWidget);
      expect(
        find.textContaining('You sat'),
        sat == null ? findsNothing : findsOneWidget,
      );
      if (sat != null) expect(find.text('You sat for $sat'), findsOneWidget);
    }

    testWidgets('of every lamp gives the hours', (tester) async {
      sit(200);
      await open(tester);
      expectHours(3, sat: '3 h 20 min');
      expect(
        tester.getSemantics(find.text('You sat for 3 h 20 min')),
        isSemantics(label: 'You sat for 200 minutes'),
      );
      await tap(tester, closeButton);
      expect(journey.saves, [saved(hours: 3)]);
    });

    testWidgets('includes a lotus that still opens', (tester) async {
      sittings.deliver([
        sittingAt(now.subtract(const Duration(minutes: 40)), minutes: 90),
      ]);
      await open(tester);
      expectHours(1, sat: '40 min');
    });

    testWidgets('leaves 8 hours when there is none', (tester) async {
      await open(tester);
      expectHours(8);
      sit(200, day: 7);
      await open(tester);
      expectHours(8);
      sittings.deliver([sittingAt(now.subtract(const Duration(seconds: 59)))]);
      await open(tester);
      expectHours(8);
    });

    testWidgets('never changes hours that were chosen', (tester) async {
      sit(60);
      await open(tester);
      await tap(tester, labelled('Fewer hours'));
      sit(200);
      await open(tester);
      expectHours(0, sat: '3 h 20 min');
    });

    testWidgets('still gives the hours after only a line', (tester) async {
      sit(60);
      await open(tester);
      await tester.enterText(field, 'a line');
      sit(200);
      await open(tester);
      expectHours(3, sat: '3 h 20 min');
      expect(typed(tester), 'a line');
    });

    testWidgets('leaves what was saved before', (tester) async {
      sit(200);
      await open(
        tester,
        begun(firstDay: 8, logs: {8: reopenedLog(8, hours: 5)}),
      );
      expectHours(5, sat: '3 h 20 min');
    });

    testWidgets('stands still while the page is open', (tester) async {
      sittings.deliver([
        sittingAt(now.subtract(const Duration(minutes: 89)), minutes: 240),
      ]);
      await open(tester);
      expectHours(1, sat: '1 h 29 min');
      now = now.add(const Duration(minutes: 5));
      sit(200);
      await deliver(tester, begun(firstDay: 8));
      expectHours(1, sat: '1 h 29 min');
    });

    testWidgets('that cannot be read does not keep the day open', (
      tester,
    ) async {
      sittings.fail();
      await open(tester);
      expectHours(8);
      await tap(tester, closeButton);
      expect(journey.saves, [saved()]);
    });

    testWidgets('is waited for, so that the hours never jump', (tester) async {
      sittings = FakeSittingRepository();
      await open(tester);
      expect(find.text('Hours today'), findsNothing);
      sit(200);
      await atNow(tester.pumpAndSettle);
      expectHours(3, sat: '3 h 20 min');
    });

    testWidgets('fits a small screen with large text', (tester) async {
      setScreen(tester, const Size(320, 568), textScale: 2);
      sit(959);
      await open(tester);
      expectHours(16, sat: '15 h 59 min');
    });
  });

  group('the line', () {
    testWidgets('is saved without the spaces around it', (tester) async {
      await open(tester);
      await tester.enterText(field, '  the last test passed ');
      await tap(tester, closeButton);
      expect(journey.saves, [saved(line: 'the last test passed')]);
    });

    testWidgets('may be left empty', (tester) async {
      await open(tester);
      await tap(tester, closeButton);
      expect(journey.saves, [saved()]);
    });

    testWidgets('has no line breaks', (tester) async {
      await open(tester);
      await tester.enterText(field, 'one\ntwo\r\nthree');
      expect(typed(tester), 'one two three');
    });

    testWidgets('holds 120 code points', (tester) async {
      await open(tester);
      // Each of these letters is two.
      await tester.enterText(field, 'कि' * 61);
      await tap(tester, closeButton);
      expect(journey.saves, [saved(line: 'कि' * 60)]);
    });

    testWidgets('is within the limit even while a word is being composed', (
      tester,
    ) async {
      await open(tester);
      await tester.showKeyboard(field);
      for (final length in [119, 120, 125]) {
        tester.testTextInput.updateEditingValue(
          TextEditingValue(
            text: 'a' * length,
            selection: TextSelection.collapsed(offset: length),
            composing: TextRange(start: 0, end: length),
          ),
        );
        await tester.pump();
      }
      await tap(tester, closeButton);
      expect(journey.saves, [saved(line: 'a' * 120)]);
    });
  });

  group('a word that crosses the limit in one step', () {
    /// Shows [before], then [after] with its end still being composed.
    Future<void> compose(
      WidgetTester tester, {
      required String before,
      required String after,
      int? cursor,
    }) async {
      await open(tester);
      await tester.enterText(field, before);
      final end = cursor ?? after.length;
      tester.testTextInput.updateEditingValue(
        TextEditingValue(
          text: after,
          selection: TextSelection.collapsed(offset: end),
          composing: TextRange(
            start: end - (after.length - before.length),
            end: end,
          ),
        ),
      );
      await tester.pump();
      expect(typed(tester), after);
    }

    // The last letter is three code points, and only two would fit.
    final hindi = 'कि' * 59;
    for (final (name, before, after, kept) in [
      ('English', 'a' * 114, '${'a' * 114}bcdefghijk', '${'a' * 114}bcdefg'),
      ('Hindi', 'कि' * 57, 'कि' * 62, 'कि' * 60),
      ('a combined letter', hindi, '$hindiकिं', hindi),
    ]) {
      testWidgets('is saved as the field settles it, $name', (tester) async {
        await compose(tester, before: before, after: after);
        await tap(tester, closeButton);
        expect(journey.saves, [saved(line: kept)]);
        expect(kept.runes.length, lessThanOrEqualTo(120));

        // What leaving the field shows.
        await compose(tester, before: before, after: after);
        FocusManager.instance.primaryFocus!.unfocus();
        await tester.pump();
        expect(typed(tester), kept);
        expect(drafts.of(8)!.line, kept);
      });
    }

    testWidgets('in the middle keeps what follows it', (tester) async {
      final start = 'a' * 50;
      final end = 'z' * 64;
      await compose(
        tester,
        before: '$start$end',
        after: '${start}bcdefghijk$end',
        cursor: 60,
      );
      await tap(tester, closeButton);
      expect(journey.saves, [saved(line: '${start}bcdefg$end')]);
    });
  });

  group('while it is being saved', () {
    testWidgets('the line cannot be changed, and can again after a failure', (
      tester,
    ) async {
      final saving = Completer<void>();
      journey.onSave = () => saving.future;
      await open(tester);
      await tester.enterText(field, 'kept');
      expect(tester.testTextInput.hasAnyClients, isTrue);
      expect(tester.getSemantics(field), isSemantics(isReadOnly: false));
      await tap(tester, closeButton);
      expect(tester.testTextInput.hasAnyClients, isFalse);
      expect(
        tester.getSemantics(field),
        isSemantics(isTextField: true, isReadOnly: true),
      );
      expect(typed(tester), 'kept');

      saving.completeError(Exception('disk full'));
      await tester.pumpAndSettle();
      expect(find.text(_failure), findsOneWidget);
      expect(typed(tester), 'kept');
      expect(tester.getSemantics(field), isSemantics(isReadOnly: false));
      // Without another tap on the field.
      expect(tester.testTextInput.hasAnyClients, isTrue);
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: 'kept, and more',
          selection: TextSelection.collapsed(offset: 14),
        ),
      );
      await tester.pump();
      await tap(tester, closeButton);
      expect(journey.saves.last, saved(line: 'kept, and more'));
      await tester.pumpAndSettle();
    });

    testWidgets('the page stays on its own day at 4 am', (tester) async {
      final saving = Completer<void>();
      journey.onSave = () => saving.future;
      now = DateTime(2027, 1, 2, 3, 59);
      await open(tester);
      await tap(tester, closeButton);
      expect(journey.saves, hasLength(1));

      now = DateTime(2027, 1, 2, 4);
      await atNow(() async {
        journey.deliver(day8Closed);
        for (var i = 0; i < 40; i++) {
          await tester.pump(const Duration(milliseconds: 20));
          expect(find.text('Close Spectrum'), findsNothing);
        }
      });
      expect(find.byType(CloseDayPage), findsNothing);
      expect(find.text('home'), findsOneWidget);
      saving.complete();
      await tester.pumpAndSettle();
      expect(find.text('home'), findsOneWidget);
    });
  });

  group('what was chosen', () {
    Future<void> choose(WidgetTester tester) async {
      await tap(tester, labelled('More hours'), times: 3);
      await tester.enterText(field, 'a line ');
    }

    void expectKept(WidgetTester tester) {
      expect(find.text('11'), findsOneWidget);
      expect(typed(tester), 'a line ');
    }

    testWidgets('survives Not yet and going back', (tester) async {
      await open(tester);
      for (final leave in [
        () => tester.tap(find.text('Not yet')),
        tester.binding.handlePopRoute,
      ]) {
        drafts = ClosingDrafts();
        await open(tester);
        await choose(tester);
        await leave();
        await tester.pumpAndSettle();
        expect(find.text('home'), findsOneWidget);
        // A lamp that was forgotten.
        await open(
          tester,
          begun(
            firstDay: 8,
            lit: {
              8: {build.id},
            },
          ),
        );
        expectKept(tester);
      }
      expect(journey.saves, isEmpty);
    });

    testWidgets('stays when lamps change on the open page', (tester) async {
      await open(tester);
      await choose(tester);
      await deliver(
        tester,
        begun(
          firstDay: 8,
          lit: {
            8: {build.id},
          },
        ),
      );
      expectKept(tester);
    });

    testWidgets('belongs to one day', (tester) async {
      await open(tester);
      await choose(tester);
      await open(tester, begun(firstDay: 9));
      expect(find.text('Close Spectrum'), findsOneWidget);
      expect(find.text('8'), findsOneWidget);
      expect(typed(tester), isEmpty);
      await open(tester, begun(firstDay: 8));
      expectKept(tester);
    });

    testWidgets('is forgotten once the day is closed', (tester) async {
      await open(tester);
      await choose(tester);
      await tap(tester, closeButton);
      await tester.pumpAndSettle();
      expect(find.text('home'), findsOneWidget);
      await open(
        tester,
        begun(firstDay: 8, logs: {8: reopenedLog(8, hours: 5, line: 'old')}),
      );
      expect(find.text('5'), findsOneWidget);
      expect(typed(tester), 'old');
    });

    testWidgets('is forgotten when the page was left while saving', (
      tester,
    ) async {
      final saving = Completer<void>();
      journey.onSave = () => saving.future;
      await open(tester);
      await choose(tester);
      await tap(tester, closeButton);
      await tap(tester, find.text('Not yet'));
      await tester.pumpAndSettle();
      saving.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('home'), findsOneWidget);
      expect(drafts.of(8), isNull);
    });
  });

  testWidgets('a reopened day brings back its hours and line', (tester) async {
    await open(
      tester,
      begun(
        firstDay: 8,
        logs: {8: reopenedLog(8, hours: 11, line: 'It syncs.')},
      ),
    );
    expect(find.text('11'), findsOneWidget);
    expect(typed(tester), 'It syncs.');
    await tap(tester, closeButton);
    expect(journey.saves, [saved(hours: 11, line: 'It syncs.')]);
  });

  group('closing', () {
    testWidgets('a double tap saves once, and the button waits', (
      tester,
    ) async {
      final saving = Completer<void>();
      journey.onSave = () => saving.future;
      await open(tester);
      await atNow(() async {
        await tester.tap(closeButton);
        await tester.tap(closeButton);
        await tester.pumpAndSettle();
      });
      expect(isEnabled(tester, find.text('Close the day')), isFalse);
      await tap(tester, closeButton);
      expect(journey.saves, hasLength(1));
      expect(find.byType(CloseDayPage), findsOneWidget);

      saving.complete();
      await tester.pump();
      await tester.pump();
      // The page keeps its content while it slides away.
      expect(find.text('Close SyncKit'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('home'), findsOneWidget);
      expect(find.byType(CloseDayPage), findsNothing);
    });

    testWidgets('a failure keeps everything and can be tried again', (
      tester,
    ) async {
      setScreen(tester, const Size(360, 640));
      journey.onSave = () async => throw Exception('disk full');
      await open(tester);
      await tap(tester, labelled('Fewer hours'), times: 2);
      await tester.enterText(field, 'kept ');
      await tap(tester, closeButton);
      expect(find.byType(CloseDayPage), findsOneWidget);
      expect(
        tester.getSemantics(find.text(_failure)),
        isSemantics(label: _failure, isLiveRegion: true),
      );
      expect(find.text(_failure).hitTestable(), findsOneWidget);
      expect(find.text('6'), findsOneWidget);
      expect(typed(tester), 'kept ');
      expect(drafts.of(8), isNotNull);

      final saving = Completer<void>();
      journey.onSave = () => saving.future;
      await tap(tester, closeButton);
      expect(find.text(_failure), findsNothing);
      saving.complete();
      await tester.pumpAndSettle();
      expect(find.text('home'), findsOneWidget);
      expect(journey.saves, List.filled(2, saved(hours: 6, line: 'kept')));
    });

    testWidgets('feels finished once it is saved, not at the tap', (
      tester,
    ) async {
      final felt = recordHaptics(tester);
      final saving = Completer<void>();
      journey.onSave = () => saving.future;
      await open(tester);
      await tap(tester, closeButton);
      expect(felt, isEmpty);
      // The news can come before the answer.
      await deliver(tester, day8Closed);
      expect(felt, isEmpty);
      saving.complete();
      await tester.pumpAndSettle();
      expect(felt, [finished]);
    });

    testWidgets('each failure is felt', (tester) async {
      final felt = recordHaptics(tester);
      journey.onSave = () async => throw Exception('disk full');
      await open(tester);
      await tap(tester, closeButton, times: 2);
      expect(felt, [refused, refused]);
    });

    testWidgets('elsewhere sends the page back, once', (tester) async {
      final felt = recordHaptics(tester);
      await open(tester);
      await deliver(tester, day8Closed);
      expect(find.byType(CloseDayPage), findsNothing);
      expect(find.text('home'), findsOneWidget);
      expect(felt, isEmpty);
    });

    testWidgets('news before the answer sends the page back once', (
      tester,
    ) async {
      final saving = Completer<void>();
      journey.onSave = () => saving.future;
      await open(tester);
      await tap(tester, closeButton);
      await deliver(tester, day8Closed);
      expect(find.text('home'), findsOneWidget);
      saving.complete();
      await tester.pumpAndSettle();
      expect(find.text('home'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('leaves a page opened since alone', (tester) async {
      final saving = Completer<void>();
      journey.onSave = () => saving.future;
      await open(tester);
      await tap(tester, closeButton);
      navigator.currentState!.pop();
      navigator.currentState!
          .push(
            MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: Text('another')),
            ),
          )
          .ignore();
      await tester.pump(const Duration(milliseconds: 50));
      saving.complete();
      await tester.pumpAndSettle();
      expect(find.text('another'), findsOneWidget);
    });

    testWidgets('is not offered while resting', (tester) async {
      await open(tester, day8Closed);
      expect(find.text('home'), findsOneWidget);
    });
  });

  group('progress that cannot be read', () {
    testWidgets('says so and can be tried again', (tester) async {
      journey.fail();
      await open(tester);
      expect(
        find.text('Your progress could not be read. Nothing has been changed.'),
        findsOneWidget,
      );
      journey.deliverToNext(begun(firstDay: 8));
      await tap(tester, find.text('Try again'));
      expect(find.text('Close SyncKit'), findsOneWidget);
      expect((journey.listeners, plan.listeners), (1, 1));
    });

    testWidgets('keeps what is shown once something is', (tester) async {
      await open(tester);
      journey.fail();
      await tester.pumpAndSettle();
      expect(find.text('Close SyncKit'), findsOneWidget);
    });
  });

  testWidgets('a screen reader goes from top to bottom', (tester) async {
    setScreen(tester, const Size(360, 1000));
    journey.onSave = () async => throw Exception('disk full');
    await open(tester);
    await tap(tester, closeButton);
    final nodes = tester.semantics.simulatedAccessibilityTraversal().toList();
    expect(nodes.map((node) => node.label), [
      'Not yet',
      'Close SyncKit',
      'Five lamps are still unlit. $_anyway',
      'Hours today',
      'Fewer hours',
      '8 hours',
      'More hours',
      'One line about today',
      'One line about today\nWhat will you remember?',
      'Close the day',
      _failure,
    ]);
    for (final i in [1, 3, 7]) {
      expect(nodes[i], isSemantics(isHeader: true));
    }
    for (final i in [0, 4, 6, 9]) {
      expect(nodes[i], isSemantics(isButton: true, hasTapAction: true));
      expect(nodes[i].rect.size.shortestSide, greaterThanOrEqualTo(48));
    }
    expect(nodes[8], isSemantics(isTextField: true));
  });

  testWidgets('every day fits every screen', (tester) async {
    journey.onSave = () async => throw Exception('disk full');
    // The longest word, the longest title, and one of two words.
    for (final day in [3, 13, 21]) {
      for (final (size, scale) in screens) {
        final reason = 'day $day at $size, $scale times';
        setScreen(tester, size, textScale: scale);
        await open(tester, begun(firstDay: day));
        await tester.enterText(field, 'long words ' * 10);
        await tap(tester, closeButton);
        expect(find.text(_failure), findsOneWidget, reason: reason);
        await expectReadable(tester, size, reason: reason);
        for (final part in [find.byType(DiyaField), closeButton]) {
          await tester.ensureVisible(part);
          await tester.pump();
          expect(part.hitTestable(), findsOneWidget, reason: reason);
        }
      }
    }
  });

  for (final (size, scale) in [
    (const Size(360, 640), 1.0),
    (const Size(360, 640), 1.3),
    (const Size(320, 640), 2.0),
    (const Size(411, 860), 1.0),
  ]) {
    testWidgets('the field and the button are above the keyboard, '
        '${size.width} at $scale', (tester) async {
      setScreen(tester, size, textScale: scale);
      await open(tester);
      await tap(tester, field);
      for (final share in [0.3, 0.7, 1.0]) {
        tester.view.viewInsets = FakeViewPadding(bottom: 280 * share);
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byType(DiyaField)).top,
        greaterThanOrEqualTo(0),
      );
      expect(
        tester.getRect(closeButton).bottom,
        lessThanOrEqualTo(size.height - 280),
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a new plan leaves both above the keyboard', (tester) async {
    const size = Size(360, 640);
    setScreen(tester, size);
    await open(tester);
    await tap(tester, field);
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    await tester.pumpAndSettle();
    final before = tester.getRect(closeButton);
    expect(before.bottom, lessThanOrEqualTo(size.height - 280));
    const title = 'A much longer name than this day had before';
    plan.deliver(planWith(planDay(8, title: title)));
    await tester.pumpAndSettle();
    expect(find.text('Close $title'), findsOneWidget);
    expect(tester.getRect(closeButton), before);
  });

  testWidgets('so do lamps that go out, and a failure to save', (tester) async {
    const size = Size(360, 640);
    setScreen(tester, size);
    await open(
      tester,
      begun(
        firstDay: 8,
        lit: {
          8: {for (final target in day8.targets) target.id},
        },
        read: {8: items},
      ),
    );
    expect(find.text(_allLit), findsOneWidget);
    await tap(tester, field);
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    await tester.pumpAndSettle();
    final before = tester.getRect(closeButton);
    await deliver(tester, begun(firstDay: 8));
    expect(find.text(_allLit), findsNothing);
    expect(tester.getRect(closeButton), before);

    journey.onSave = () async => throw Exception('disk full');
    await tap(tester, closeButton);
    await tester.pumpAndSettle();
    expect(
      tester.getRect(closeButton).bottom,
      lessThanOrEqualTo(tester.getRect(find.text(_failure)).top),
    );
  });

  testWidgets('both can be reached in landscape with the keyboard up', (
    tester,
  ) async {
    setScreen(tester, const Size(640, 360), textScale: 1.3);
    await open(tester);
    await tap(tester, field);
    tester.view.viewInsets = const FakeViewPadding(bottom: 200);
    await tester.pumpAndSettle();
    final caret = tester.state<EditableTextState>(field).renderEditable;
    final top = caret.localToGlobal(Offset.zero).dy;
    expect(top, inInclusiveRange(0, 160 - 24 * 1.3));
    await tap(tester, closeButton);
    expect(journey.saves, hasLength(1));
  });

  testWidgets('leaving lets go of the journey', (tester) async {
    await open(tester);
    await tester.tap(find.text('Not yet'));
    await tester.pumpAndSettle();
    expect((journey.listeners, plan.listeners), (0, 0));
  });
}
