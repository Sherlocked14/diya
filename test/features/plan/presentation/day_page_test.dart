import 'dart:async';

import 'package:diya/core/theme/app_theme.dart';
import 'package:diya/core/theme/diya_colors.dart';
import 'package:diya/core/time/prahar.dart';
import 'package:diya/features/journey/domain/entities/journey_progress.dart';
import 'package:diya/features/journey/domain/usecases/reopen_day.dart';
import 'package:diya/features/plan/presentation/cubits/day_cubit.dart';
import 'package:diya/features/plan/presentation/pages/day_page.dart';
import 'package:diya/shared/widgets/diya_field.dart';
import 'package:diya/shared/widgets/lamp.dart';
import 'package:diya/shared/widgets/pressable.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/fake_repositories.dart';
import '../../../helpers/fonts.dart';
import '../../../helpers/haptics.dart';
import '../../../helpers/plan_days.dart';
import '../../../helpers/reading.dart';
import '../../../helpers/screen.dart';

const _failure = 'That could not be saved. Try again.';
const _unreadable =
    'Your progress could not be read. Nothing has been changed.';
const _long = 'one\ntwo\nthree\nfour\nfive\nsix\nseven\neight';

void main() {
  final day8 = planDay(8);
  final [item1, item2, item3] = day8.reading;

  late FakePlanRepository plan;
  late FakeJourneyRepository journey;
  late GlobalKey<NavigatorState> navigator;
  late int reopenings;

  setUpAll(loadFonts);
  setUp(() {
    plan = FakePlanRepository()..deliver();
    journey = FakeJourneyRepository()..deliver(begun(firstDay: 8));
    navigator = GlobalKey();
    reopenings = 0;
  });

  Route<void> route(int day) => MaterialPageRoute(
    builder: (_) => BlocProvider(
      create: (_) => DayCubit(plan, journey, ReopenDay(journey), day),
      child: DayPage(
        onBack: () => navigator.currentState!.pop(),
        onReopened: () {
          reopenings++;
          navigator.currentState!.pop();
        },
      ),
    ),
  );

  /// Opens the page of [day] over another page.
  Future<void> open(
    WidgetTester tester, {
    int day = 8,
    JourneyProgress? progress,
  }) async {
    if (progress != null) journey.deliver(progress);
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        theme: AppTheme.of(Prahar.todi),
        navigatorKey: navigator,
        home: const Scaffold(body: Text('home')),
      ),
    );
    navigator.currentState!.push(route(day)).ignore();
    await tester.pumpAndSettle();
  }

  Future<void> deliver(WidgetTester tester, JourneyProgress progress) async {
    journey.deliver(progress);
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pump();
    await tester.pump();
  }

  final field = find.byType(EditableText);
  EditableText editable(WidgetTester tester) => tester.widget(field);
  String typed(WidgetTester tester) => editable(tester).controller.text;

  ({int day, String note}) saved(String text) => (day: 8, note: text);

  group('what is shown', () {
    testWidgets('is every part of the day, in order', (tester) async {
      await open(tester);
      final texts = [
        'Back',
        'SyncKit',
        'Day 8. A sync engine you will reuse.',
        'Read first',
        for (final item in day8.reading) item.text,
        'Practise',
        ...day8.practice,
        'Make',
        day8.make,
        'By your own hand',
        'The whole sync engine. No AI for this part.',
        'Be ready to answer',
        ...day8.questions,
        'Notes',
        'Anything worth keeping',
      ];
      final tops = [
        for (final text in texts) tester.getTopLeft(find.text(text)).dy,
      ];
      expect(tops, [...tops]..sort());
      expect(find.text(_failure), findsNothing);
      expect(find.text('Reopen this day'), findsNothing);
    });

    testWidgets('sections with nothing in them are left out', (tester) async {
      await open(tester, day: 1);
      expect(find.text('Read first'), findsOneWidget);
      expect(find.text('Make'), findsOneWidget);
      expect(find.text('Notes'), findsOneWidget);
      expect(find.text('Practise'), findsNothing);
      expect(find.text('By your own hand'), findsNothing);
      expect(find.textContaining('No AI'), findsNothing);
      expect(find.text('Be ready to answer'), findsNothing);
    });

    testWidgets('leaves out reading and making when there is none', (
      tester,
    ) async {
      plan.deliver(
        planWith(planDay(8, changes: {'reading': <Object>[], 'make': ''})),
      );
      await open(tester);
      expect(find.text('Read first'), findsNothing);
      expect(find.text('Make'), findsNothing);
    });

    testWidgets('has 44 above it, which scrolls away', (tester) async {
      setScreen(tester, const Size(360, 640));
      await open(tester);
      final back = find.ancestor(
        of: find.text('Back'),
        matching: find.byType(Pressable),
      );
      expect(tester.getTopLeft(back).dy, 44);
      await tester.drag(find.text('Make'), const Offset(0, -300));
      await tester.pump();
      expect(tester.getTopLeft(back).dy, lessThan(0));
    });
  });

  group('the reading list', () {
    testWidgets('an item is ticked with a tap, once it is saved', (
      tester,
    ) async {
      final haptics = recordHaptics(tester);
      await open(tester);
      final item = find.text(item1.text);
      expect(
        tester.getSemantics(item),
        isSemantics(
          label: item1.text,
          isButton: true,
          hasTapAction: true,
          hasToggledState: true,
          isToggled: false,
        ),
      );

      await tap(tester, item);
      expect(journey.saves, [(day: 8, items: item1.id, read: true)]);
      expect(haptics, [light]);
      expect(tester.getSemantics(item), isSemantics(isToggled: false));

      await deliver(
        tester,
        begun(
          firstDay: 8,
          read: {
            8: {item1.id},
          },
        ),
      );
      expect(tester.getSemantics(item), isSemantics(isToggled: true));
      expect(haptics, hasLength(1));
      await tap(tester, item);
      expect(journey.saves.last, (day: 8, items: item1.id, read: false));
      expect(haptics, hasLength(1));
    });

    testWidgets('a closed day shows its saved copy and cannot be ticked', (
      tester,
    ) async {
      final copy = planDay(
        8,
        title: 'As it was',
        changes: {
          'reading': [
            {'id': item1.id, 'text': 'Read then'},
            {'id': item2.id, 'text': 'Not read then'},
          ],
        },
      );
      await open(
        tester,
        progress: begun(
          firstDay: 8,
          logs: {8: closedLog(8, on: 1, copy: copy)},
          read: {
            8: {item1.id},
          },
        ),
      );
      expect(find.text('As it was'), findsOneWidget);
      expect(find.text('SyncKit'), findsNothing);
      expect(find.text(item1.text), findsNothing);

      final lamps = tester.widgetList<Lamp>(find.byType(Lamp));
      expect([for (final lamp in lamps) lamp.isLit], [true, false]);
      for (final (text, value) in [
        ('Read then', 'Ticked'),
        ('Not read then', 'Not ticked'),
      ]) {
        final item = find.text(text);
        expect(
          tester.getSemantics(item),
          isSemantics(
            label: text,
            value: value,
            isButton: false,
            hasTapAction: false,
            isFocusable: false,
          ),
        );
        expect(
          find.ancestor(of: item, matching: find.byType(Pressable)),
          findsNothing,
        );
        final style = tester.renderObject<RenderParagraph>(item).text.style!;
        expect(style.color, DiyaColors.of(Prahar.todi).soft);
        await tap(tester, item);
      }
      expect(journey.saves, isEmpty);
    });

    testWidgets('a day finished before the app shows all of it ticked', (
      tester,
    ) async {
      await open(tester, day: 7);
      final lamps = tester.widgetList<Lamp>(find.byType(Lamp));
      expect(lamps, hasLength(3));
      expect(lamps.every((lamp) => lamp.isLit), isTrue);
    });

    testWidgets('a failed tick is told until one works', (tester) async {
      setScreen(tester, const Size(360, 640));
      journey.onSave = () async => throw Exception('disk full');
      await open(tester);
      await tester.ensureVisible(find.text(item1.text));
      await tester.pump();
      final before = tester.getRect(find.text(item1.text));
      await tap(tester, find.text(item1.text));
      expect(
        tester.getSemantics(find.text(_failure)),
        isSemantics(label: _failure, isLiveRegion: true),
      );
      expect(find.text(_failure).hitTestable(), findsOneWidget);
      expect(tester.getRect(find.text(item1.text)), before);
      expect(tester.widget<Lamp>(find.byType(Lamp).first).isLit, isFalse);

      journey.onSave = () async {};
      await tap(tester, find.text(item1.text));
      expect(find.text(_failure), findsNothing);
    });
  });

  testWidgets('each failure is felt, of a tick and of a note', (tester) async {
    final felt = recordHaptics(tester);
    journey.onSave = () async => throw Exception('disk full');
    await open(tester);
    await tap(tester, find.text(item1.text));
    await tap(tester, find.text(item1.text));
    expect(felt, [light, refused, light, refused]);
    await tester.enterText(field, 'all of this');
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(felt.skip(4), [refused]);
  });

  testWidgets('a failed tick is not told once its item has gone', (
    tester,
  ) async {
    journey.onSave = () async => throw Exception('disk full');
    await open(tester);
    await tap(tester, find.text(item2.text));
    expect(find.text(_failure), findsOneWidget);
    plan.deliver(
      planWith(
        planDay(
          8,
          changes: {
            'reading': [
              for (final item in [item1, item3])
                {'id': item.id, 'text': item.text},
            ],
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(item2.text), findsNothing);
    expect(find.text(_failure), findsNothing);
  });

  group('notes', () {
    testWidgets('leaving straight after typing keeps the note', (tester) async {
      for (final (name, leave) in [
        ('Back', () => tester.tap(find.text('Back'))),
        ('the system', () => tester.binding.handlePopRoute()),
      ]) {
        journey.saves.clear();
        await open(tester);
        await tester.enterText(field, 'all of this');
        // The field comes into sight first.
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        await tester.ensureVisible(find.text('Back'));
        await tester.pump();
        expect(journey.saves, isEmpty);
        await leave();
        // Before the page has even begun to move.
        expect(journey.saves, [saved('all of this')], reason: name);
        await tester.pumpAndSettle();
        expect(find.text('home'), findsOneWidget);
        expect(journey.saves, hasLength(1));
      }
    });

    testWidgets('a predictive back gesture keeps the note', (tester) async {
      await open(tester);
      await tester.enterText(field, 'all of this');
      Future<void> send(String method, [Map<String, Object?>? event]) =>
          tester.binding.defaultBinaryMessenger.handlePlatformMessage(
            'flutter/backgesture',
            const StandardMethodCodec().encodeMethodCall(
              MethodCall(method, event),
            ),
            (_) {},
          );
      Map<String, Object?> at(double progress) => {
        'touchOffset': [5.0, 300.0],
        'progress': progress,
        'swipeEdge': 0,
      };
      await send('startBackGesture', at(0));
      await tester.pump();
      await send('updateBackGestureProgress', at(0.5));
      await tester.pump();
      expect(journey.saves, isEmpty);
      await send('commitBackGesture');
      await tester.pumpAndSettle();
      expect(journey.saves, [saved('all of this')]);
      expect(find.text('home'), findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('a page that is replaced keeps the note', (tester) async {
      await open(tester);
      await tester.enterText(field, 'all of this');
      navigator.currentState!
          .pushAndRemoveUntil(route(9), (_) => false)
          .ignore();
      await tester.pumpAndSettle();
      expect(journey.saves, [saved('all of this')]);
      expect(typed(tester), isEmpty);
    });

    testWidgets('sending the app to the background keeps the note', (
      tester,
    ) async {
      final setState = tester.binding.handleAppLifecycleStateChanged;
      addTearDown(() => setState(AppLifecycleState.resumed));
      await open(tester);
      await tester.enterText(field, 'all of this');
      setState(AppLifecycleState.inactive);
      expect(journey.saves, isEmpty);
      setState(AppLifecycleState.hidden);
      expect(journey.saves, [saved('all of this')]);
      await tester.pump();

      // A keyboard may still finish a word between the two.
      await tester.enterText(field, 'all of this too');
      setState(AppLifecycleState.paused);
      expect(journey.saves.last, saved('all of this too'));
      expect(journey.saves, hasLength(2));
    });

    testWidgets('are saved half a second after the last letter', (
      tester,
    ) async {
      await open(tester, progress: begun(firstDay: 8, notes: {8: 'old'}));
      await tester.enterText(field, 'older');
      await tester.pump(const Duration(milliseconds: 499));
      expect(journey.saves, isEmpty);
      await tester.pump(const Duration(milliseconds: 1));
      expect(journey.saves, [saved('older')]);
    });

    testWidgets('are not saved for being looked at', (tester) async {
      await open(tester, progress: begun(firstDay: 8, notes: {8: 'old'}));
      expect(typed(tester), 'old');
      await tap(tester, field);
      editable(tester).controller.selection = const TextSelection.collapsed(
        offset: 1,
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('Back'));
      await tester.pumpAndSettle();
      expect(journey.saves, isEmpty);
    });

    testWidgets('being typed are left alone by news, closing and reopening', (
      tester,
    ) async {
      await open(tester, progress: begun(firstDay: 8, notes: {8: 'old'}));
      await tap(tester, field);
      const typing = TextEditingValue(
        text: 'old new',
        selection: TextSelection.collapsed(offset: 5),
        composing: TextRange(start: 4, end: 7),
      );
      tester.testTextInput.updateEditingValue(typing);
      await tester.pump();
      for (final progress in [
        begun(firstDay: 8, notes: {8: 'from elsewhere'}),
        begun(
          firstDay: 8,
          logs: {
            8: closedLog(
              8,
              on: 1,
              // With fewer sections, so the field moves up.
              copy: planDay(8, changes: {'practice': <String>[], 'make': ''}),
            ),
          },
          notes: {8: 'old'},
        ),
        begun(firstDay: 8),
      ]) {
        await deliver(tester, progress);
        expect(editable(tester).controller.value, typing);
        expect(editable(tester).focusNode.hasFocus, isTrue);
      }
    });

    testWidgets('that cannot be saved stay, and are tried again', (
      tester,
    ) async {
      await open(tester);
      journey.onSave = () async => throw Exception('disk full');
      await tester.enterText(field, 'kept');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();
      expect(find.text(_failure), findsOneWidget);
      expect(typed(tester), 'kept');

      journey.onSave = () async {};
      await tester.enterText(field, 'kept.');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();
      expect(journey.saves, [saved('kept'), saved('kept.')]);
      expect(find.text(_failure), findsNothing);
    });

    testWidgets('can be cleared', (tester) async {
      await open(tester, progress: begun(firstDay: 8, notes: {8: 'old'}));
      await tester.enterText(field, '');
      await tester.pump(const Duration(milliseconds: 500));
      expect(journey.saves, [saved('')]);
    });

    testWidgets('keep the spaces and line breaks at both ends', (tester) async {
      const text = ' \n  one\n\n two \n ';
      await open(tester);
      await tester.enterText(field, text);
      await tester.pump(const Duration(milliseconds: 500));
      expect(journey.saves, [saved(text)]);

      await open(tester, progress: begun(firstDay: 8, notes: {8: text}));
      expect(typed(tester), text);
    });

    testWidgets('can still be written on a closed day', (tester) async {
      await open(
        tester,
        progress: begun(firstDay: 8, logs: {8: closedLog(8, on: 1)}),
      );
      await tester.enterText(field, 'later');
      await tester.pump(const Duration(milliseconds: 500));
      expect(journey.saves, [saved('later')]);
    });

    testWidgets('cannot be typed before the saved ones have loaded', (
      tester,
    ) async {
      journey = FakeJourneyRepository();
      await open(tester);
      expect(find.byType(DiyaField), findsNothing);
      await deliver(tester, begun(firstDay: 8, notes: {8: 'old'}));
      expect(typed(tester), 'old');
    });

    testWidgets('show three lines, and scroll inside the field', (
      tester,
    ) async {
      await open(tester);
      final before = tester.getSize(field).height;
      expect(before, closeTo(3 * 24, 1));
      await tester.enterText(field, _long);
      await tester.pump();
      expect(tester.getSize(field).height, before);
      final inside = tester.state<ScrollableState>(
        find.descendant(of: field, matching: find.byType(Scrollable)),
      );
      expect(inside.position.maxScrollExtent, greaterThan(0));
    });
  });

  group('reopening', () {
    final link = find.text('Reopen this day');
    final closed = begun(
      firstDay: 7,
      logs: {
        7: closedLog(7, on: 1),
        8: closedLog(8, on: 2, copy: day8),
      },
    );

    testWidgets('is offered below the notes of the last closed day only', (
      tester,
    ) async {
      for (final (day, isOffered) in [
        (6, false),
        (7, false),
        (8, true),
        (9, false),
      ]) {
        await open(tester, day: day, progress: closed);
        expect(link, isOffered ? findsOneWidget : findsNothing);
      }
      await open(tester, progress: closed);
      expect(
        tester.getTopLeft(link).dy,
        greaterThan(tester.getBottomLeft(find.byType(DiyaField)).dy),
      );
      final node = tester.getSemantics(link);
      expect(node, isSemantics(isButton: true, hasTapAction: true));
      expect(node.rect.height, greaterThanOrEqualTo(48));
    });

    testWidgets('saves the notes first, then leaves', (tester) async {
      await open(tester, progress: closed);
      await tester.enterText(field, 'all of this');
      await tap(tester, link);
      expect(journey.saves, [saved('all of this'), (reopened: 8)]);
      await tester.pumpAndSettle();
      expect(reopenings, 1);
      expect(find.text('home'), findsOneWidget);
    });

    testWidgets('happens once for two taps', (tester) async {
      final saving = Completer<void>();
      journey.onSave = () => saving.future;
      await open(tester, progress: closed);
      await tester.ensureVisible(link);
      await tester.tap(link);
      await tester.tap(link);
      await tester.pump();
      await tester.pump();
      expect(tester.getSemantics(link), isSemantics(isEnabled: false));
      saving.complete();
      await tester.pumpAndSettle();
      expect(journey.saves, [(reopened: 8)]);
      expect(reopenings, 1);
    });

    testWidgets('that fails says so, and stays', (tester) async {
      final felt = recordHaptics(tester);
      setScreen(tester, const Size(360, 640));
      journey.onSave = () async => throw Exception('disk full');
      await open(tester, progress: closed);
      await tap(tester, link);
      expect(journey.saves, [(reopened: 8)]);
      expect(
        tester.getSemantics(find.text(_failure)),
        isSemantics(label: _failure, isLiveRegion: true),
      );
      expect(find.text(_failure).hitTestable(), findsOneWidget);
      expect(felt, [refused]);
      expect(reopenings, 0);

      journey.onSave = () async {};
      await tap(tester, link);
      expect(reopenings, 1);
      await tester.pumpAndSettle();
    });

    testWidgets('waits until the notes are safe', (tester) async {
      journey.onSave = () async => throw Exception('disk full');
      await open(tester, progress: closed);
      await tester.enterText(field, 'all of this');
      await tap(tester, link);
      expect(journey.saves, [saved('all of this')]);
      expect(find.text(_failure), findsOneWidget);
      expect(typed(tester), 'all of this');
      expect(reopenings, 0);

      journey.onSave = () async {};
      await tap(tester, link);
      expect(journey.saves.skip(1), [saved('all of this'), (reopened: 8)]);
      expect(reopenings, 1);
      await tester.pumpAndSettle();
    });

    testWidgets('leaves alone whoever has already gone back', (tester) async {
      final saving = Completer<void>();
      journey.onSave = () => saving.future;
      await open(tester, progress: closed);
      await tap(tester, link);
      navigator.currentState!.pop();
      await tester.pump();
      saving.complete();
      await tester.pumpAndSettle();
      expect(reopenings, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('fits every screen', (tester) async {
      for (final (size, scale) in screens) {
        setScreen(tester, size, textScale: scale);
        journey.onSave = () async => throw Exception('disk full');
        await open(tester, progress: closed);
        await tap(tester, link);
        await expectReadable(tester, size, reason: '$size, $scale times');
        await tester.ensureVisible(link);
        await tester.pump();
        expect(link.hitTestable(), findsOneWidget);
      }
    });
  });

  group('the keyboard', () {
    const keyboard = 280.0;

    Future<void> showKeyboard(WidgetTester tester) async {
      // It slides in.
      for (final share in [0.3, 0.7, 1]) {
        tester.view.viewInsets = FakeViewPadding(bottom: keyboard * share);
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle();
    }

    for (final (size, scale) in [
      (const Size(360, 640), 1.0),
      (const Size(360, 640), 1.3),
      (const Size(320, 640), 2.0),
      (const Size(411, 860), 1.0),
    ]) {
      for (final note in ['', _long]) {
        testWidgets('leaves all of the notes field in sight, ${size.width} at '
            '$scale with ${note.isEmpty ? 'no' : 'a long'} note', (
          tester,
        ) async {
          setScreen(tester, size, textScale: scale);
          await open(tester, progress: begun(firstDay: 8, notes: {8: note}));
          final notes = find.byType(DiyaField);
          await tap(tester, notes);
          await showKeyboard(tester);
          final edge = size.height - keyboard;
          expect(tester.getRect(notes).bottom, lessThanOrEqualTo(edge));
          expect(tester.getRect(notes).top, greaterThanOrEqualTo(0));

          // The message takes room too.
          journey.onSave = () async => throw Exception('disk full');
          await tester.enterText(notes, '$note.');
          await tester.pump(const Duration(milliseconds: 500));
          await tester.pumpAndSettle();
          final message = tester.getRect(find.text(_failure));
          expect(message.bottom, lessThanOrEqualTo(edge));
          expect(tester.getRect(notes).bottom, lessThanOrEqualTo(message.top));
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('does not pull the page down once it is up', (tester) async {
      setScreen(tester, const Size(360, 640));
      await open(tester);
      await tap(tester, find.byType(DiyaField));
      await showKeyboard(tester);
      journey.onSave = () async => throw Exception('disk full');
      await tap(tester, find.text(item1.text));
      await tester.pumpAndSettle();
      expect(find.text(_failure), findsOneWidget);
      expect(find.text(item1.text).hitTestable(), findsOneWidget);

      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      expect(find.text(item1.text).hitTestable(), findsOneWidget);
    });

    testWidgets('still leaves the notes in sight when a new plan has more '
        'above them', (tester) async {
      const size = Size(360, 640);
      setScreen(tester, size);
      await open(tester);
      await tap(tester, find.byType(DiyaField));
      await showKeyboard(tester);
      final before = tester.getRect(find.byType(DiyaField));
      plan.deliver(
        planWith(
          planDay(
            8,
            changes: {
              'questions': ['Something new to answer?', ...day8.questions],
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Something new to answer?'), findsOneWidget);
      expect(tester.getRect(find.byType(DiyaField)), before);
      expect(before.bottom, lessThanOrEqualTo(size.height - keyboard));
    });

    testWidgets('leaves the line being typed in sight in landscape', (
      tester,
    ) async {
      setScreen(tester, const Size(640, 360), textScale: 1.3);
      await open(tester, progress: begun(firstDay: 8, notes: {8: _long}));
      await tap(tester, find.byType(DiyaField));
      tester.view.viewInsets = const FakeViewPadding(bottom: 200);
      await tester.pumpAndSettle();
      final render = tester.state<EditableTextState>(field).renderEditable;
      final caret = render
          .getLocalRectForCaret(render.selection!.extent)
          .shift(render.localToGlobal(Offset.zero));
      expect(caret.top, greaterThanOrEqualTo(0));
      expect(caret.bottom, lessThanOrEqualTo(160));
      expect(tester.takeException(), isNull);
    });
  });

  group('progress that cannot be read', () {
    testWidgets('says so and can be tried again', (tester) async {
      journey.fail();
      await open(tester);
      expect(find.text(_unreadable), findsOneWidget);
      journey.deliverToNext(begun(firstDay: 8));
      await tap(tester, find.text('Try again'));
      expect(find.text('SyncKit'), findsOneWidget);
    });

    testWidgets('keeps what is shown once something is', (tester) async {
      await open(tester);
      journey.fail();
      await tester.pumpAndSettle();
      expect(find.text('SyncKit'), findsOneWidget);
    });
  });

  testWidgets('a screen reader goes from top to bottom', (tester) async {
    setScreen(tester, const Size(360, 1600));
    await open(tester);
    final nodes = tester.semantics.simulatedAccessibilityTraversal().toList();
    const headings = [
      'SyncKit',
      'Read first',
      'Practise',
      'Make',
      'By your own hand',
      'Be ready to answer',
      'Notes',
    ];
    expect([
      for (final node in nodes)
        if (node.flagsCollection.isHeader) node.label,
    ], headings);
    expect(nodes.first, isSemantics(label: 'Back', isButton: true));
    expect(
      nodes.last,
      isSemantics(label: 'Notes\nAnything worth keeping', isTextField: true),
    );
  });

  testWidgets('every day fits every screen', (tester) async {
    journey.onSave = () async => throw Exception('disk full');
    for (final (size, scale) in screens) {
      setScreen(tester, size, textScale: scale);
      for (var day = 1; day <= 23; day++) {
        await tester.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            theme: AppTheme.of(Prahar.todi),
            home: BlocProvider(
              create: (_) => DayCubit(plan, journey, ReopenDay(journey), day),
              child: const DayPage(onBack: _nothing, onReopened: _nothing),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();
        expect(find.text(planDayTitles[day - 1]), findsOneWidget);
        await expectReadable(
          tester,
          size,
          reason: 'day $day at $size, $scale times',
        );
      }
    }
  });

  testWidgets('content is 480 wide and centred on a wide screen', (
    tester,
  ) async {
    setScreen(tester, const Size(1200, 800));
    await open(tester);
    final notes = tester.getRect(find.byType(DiyaField));
    expect(notes.width, 480 - 64);
    expect(notes.center.dx, 600);
  });
}

final List<String> planDayTitles = [
  for (final day in FakePlanRepository.bundled.days) day.title,
];

void _nothing() {}
