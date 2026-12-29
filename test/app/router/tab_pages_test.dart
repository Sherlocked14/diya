import 'package:diya/app/router/tab_pages.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/screen.dart';

/// A screen 400 wide, so that halfway is 200.
const _screen = Size(400, 800);

void main() {
  late List<int> told;
  late ValueNotifier<int> current;

  setUp(() {
    told = [];
    current = ValueNotifier(0);
    addTearDown(current.dispose);
  });

  Widget page(int i) => Scaffold(
    body: ListView(
      children: [
        Text('Page $i'),
        if (i == 1) const TextField(),
        for (var line = 1; line <= 60; line++) Text('Line $line of $i'),
      ],
    ),
  );

  /// Opens whichever tab it is told of, as the router does.
  Future<void> open(WidgetTester tester, {bool reduceMotion = false}) {
    setScreen(tester, _screen, reduceMotion: reduceMotion);
    return tester.pumpWidget(
      MaterialApp(
        home: ValueListenableBuilder(
          valueListenable: current,
          builder: (_, tab, _) => TabPages(
            current: tab,
            onSwiped: (i) {
              told.add(i);
              current.value = i;
            },
            children: [for (var i = 0; i < 4; i++) page(i)],
          ),
        ),
      ),
    );
  }

  Finder pageAt(int i) => find.text('Page $i');

  void expectFills(WidgetTester tester, int i) {
    expect(pageAt(i).hitTestable(), findsOneWidget);
    expect(tester.getTopLeft(pageAt(i)).dx, 0);
  }

  Future<void> flick(WidgetTester tester, {required bool left}) async {
    await tester.flingFrom(
      const Offset(200, 600),
      Offset(left ? -100 : 100, 0),
      1500,
    );
  }

  /// Puts a finger down and moves it [dx], in steps as a finger does.
  Future<TestGesture> drag(WidgetTester tester, double dx) async {
    final finger = await tester.startGesture(const Offset(300, 600));
    // The first bit only tells that it is a drag.
    await finger.moveBy(Offset(kDragSlopDefault * dx.sign, 0));
    await finger.moveBy(Offset(dx, 0));
    await tester.pumpAndSettle();
    return finger;
  }

  testWidgets('follows the finger, and tells of the next tab past halfway', (
    tester,
  ) async {
    await open(tester);
    await tester.pumpAndSettle();
    final finger = await drag(tester, -130);
    expect(tester.getTopLeft(pageAt(0)).dx, -130);
    expect(tester.getTopLeft(pageAt(1)).dx, 270);
    expect(told, isEmpty);

    await finger.moveBy(const Offset(-120, 0));
    await tester.pumpAndSettle();
    expect(told, [1]);
    await finger.up();
    await tester.pumpAndSettle();
    expect(told, [1]);
    expectFills(tester, 1);
  });

  testWidgets('passing halfway and coming back tells both', (tester) async {
    await open(tester);
    await tester.pumpAndSettle();
    final finger = await drag(tester, -250);
    await finger.moveBy(const Offset(230, 0));
    await tester.pumpAndSettle();
    await finger.up();
    await tester.pumpAndSettle();
    expect(told, [1, 0]);
    expectFills(tester, 0);
  });

  testWidgets('a finger that wavers at halfway keeps its hold', (tester) async {
    await open(tester);
    await tester.pumpAndSettle();
    final finger = await drag(tester, -190);
    // Over halfway and back again before the new tab has been opened.
    await finger.moveBy(const Offset(-20, 0));
    await tester.pump();
    await finger.moveBy(const Offset(20, 0));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(pageAt(0)).dx, -190);
    expect(told, [1, 0]);
    expect(current.value, 0);

    await finger.moveBy(const Offset(90, 0));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(pageAt(0)).dx, -100);
    await finger.up();
    await tester.pumpAndSettle();
    expectFills(tester, 0);
  });

  testWidgets('letting go early goes back', (tester) async {
    await open(tester);
    await tester.pumpAndSettle();
    final finger = await drag(tester, -130);
    await finger.up();
    await tester.pumpAndSettle();
    expect(told, isEmpty);
    expectFills(tester, 0);
  });

  testWidgets('a flick moves one tab, and the ends stay', (tester) async {
    await open(tester);
    await tester.pumpAndSettle();
    await flick(tester, left: false);
    await tester.pumpAndSettle();
    expect(told, isEmpty);
    for (var i = 0; i < 4; i++) {
      await flick(tester, left: true);
      await tester.pumpAndSettle();
    }
    expect(told, [1, 2, 3]);
    expectFills(tester, 3);
  });

  testWidgets('another tab opened from outside is shown at once', (
    tester,
  ) async {
    await open(tester);
    await tester.pumpAndSettle();
    current.value = 3;
    await tester.pump();
    await tester.pump();
    expectFills(tester, 3);
    expect(told, isEmpty);
  });

  testWidgets('a tab opened while a swipe settles wins', (tester) async {
    await open(tester);
    await tester.pumpAndSettle();
    // At every moment of the slide, also just before and after halfway.
    for (var wait = 0; wait <= 400; wait += 16) {
      current.value = 0;
      await tester.pumpAndSettle();
      await flick(tester, left: true);
      await tester.pump();
      await tester.pump(Duration(milliseconds: wait));
      current.value = 3;
      await tester.pumpAndSettle();
      expect(current.value, 3, reason: '$wait ms');
      expectFills(tester, 3);
    }
  });

  testWidgets('the tab beside is ready, once the open one is drawn', (
    tester,
  ) async {
    await open(tester);
    expect(find.byType(ListView, skipOffstage: false), findsOneWidget);
    // The app may hold the first frame back, so this can be the first drawn.
    await tester.pump();
    expect(find.byType(ListView, skipOffstage: false), findsOneWidget);
    await tester.pump();
    expect(pageAt(1), findsNothing);
    expect(find.text('Page 1', skipOffstage: false), findsOneWidget);
  });

  testWidgets('each tab keeps its place', (tester) async {
    await open(tester);
    await tester.pumpAndSettle();
    await tester.dragFrom(const Offset(200, 600), const Offset(0, -200));
    await tester.pumpAndSettle();
    final top = tester.getTopLeft(find.text('Line 30 of 0'));

    current.value = 3;
    await tester.pumpAndSettle();
    current.value = 0;
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Line 30 of 0')), top);
  });

  testWidgets('scrolling down at a slant is not a swipe', (tester) async {
    await open(tester);
    await tester.pumpAndSettle();
    await tester.dragFrom(const Offset(200, 600), const Offset(-60, -300));
    await tester.pumpAndSettle();
    expect(told, isEmpty);
    expect(pageAt(0), findsNothing);
    expect(tester.getTopLeft(find.text('Line 30 of 0')).dx, 0);
  });

  testWidgets('with reduced motion it does not slide', (tester) async {
    await open(tester, reduceMotion: true);
    await tester.pumpAndSettle();
    for (final (dx, tab) in [(-250.0, 1), (-130.0, 1)]) {
      final finger = await drag(tester, dx);
      await finger.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expectFills(tester, tab);
      await tester.pumpAndSettle();
    }
    expect(told, [1]);
  });

  testWidgets('only the open tab is read out', (tester) async {
    await open(tester);
    await tester.pumpAndSettle();
    final finger = await drag(tester, -130);
    expect(pageAt(1), findsOneWidget);
    expect(find.bySemanticsLabel('Page 0'), findsOneWidget);
    expect(find.bySemanticsLabel('Page 1'), findsNothing);
    await finger.up();
    await tester.pumpAndSettle();
  });

  testWidgets('only the open tab moves', (tester) async {
    await open(tester);
    await tester.pumpAndSettle();
    bool moves(int i) => TickerMode.valuesOf(
      tester.element(find.text('Page $i', skipOffstage: false)),
    ).enabled;
    expect((moves(0), moves(1)), (true, false));
    current.value = 1;
    await tester.pumpAndSettle();
    expect((moves(0), moves(1)), (false, true));
  });

  testWidgets('a field loses the focus when its tab is left', (tester) async {
    current.value = 1;
    await open(tester);
    await tester.pumpAndSettle();
    await tester.showKeyboard(find.byType(TextField));
    // The field first brings itself into sight.
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isTrue);
    await flick(tester, left: false);
    await tester.pumpAndSettle();
    expect(told, [0]);
    expect(tester.testTextInput.isVisible, isFalse);
  });
}
