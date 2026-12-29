import 'dart:ui' show Tristate;

import 'package:diya/app/router/tab_pages.dart';
import 'package:diya/app/router/tab_shell.dart';
import 'package:diya/core/theme/app_theme.dart';
import 'package:diya/core/theme/diya_colors.dart';
import 'package:diya/core/time/prahar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fonts.dart';
import '../../helpers/haptics.dart';
import '../../helpers/screen.dart';

const _tabs = ['Today', 'Plan', 'Goals', 'Record'];

void main() {
  setUpAll(loadFonts);

  Future<GoRouter> open(WidgetTester tester) async {
    final router = GoRouter(
      initialLocation: '/today',
      routes: [
        StatefulShellRoute(
          builder: (_, _, shell) => TabShell(shell),
          navigatorContainerBuilder: (_, shell, tabs) => TabPages(
            current: shell.currentIndex,
            onSwiped: (i) => openTab(shell, i),
            children: tabs,
          ),
          branches: [
            for (final tab in _tabs)
              StatefulShellBranch(
                preload: true,
                routes: [
                  GoRoute(
                    path: '/${tab.toLowerCase()}',
                    builder: (_, _) => Text('First page of $tab'),
                    routes: [
                      GoRoute(
                        path: 'more',
                        builder: (_, _) => Text('More of $tab'),
                      ),
                    ],
                  ),
                ],
              ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(
        theme: AppTheme.of(Prahar.yaman),
        routerConfig: router,
      ),
    );
    await tester.pumpAndSettle();
    return router;
  }

  testWidgets('tapping the current tab returns to its first page', (
    tester,
  ) async {
    final router = await open(tester);
    router.go('/plan/more');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Goals'));
    await tester.pumpAndSettle();
    expect(find.text('First page of Goals'), findsOneWidget);

    await tester.tap(find.text('Plan'));
    await tester.pumpAndSettle();
    expect(find.text('More of Plan'), findsOneWidget);

    await tester.tap(find.text('Plan'));
    await tester.pumpAndSettle();
    expect(find.text('First page of Plan'), findsOneWidget);
    expect(find.text('More of Plan'), findsNothing);
  });

  testWidgets('changing tab ticks, staying does not', (tester) async {
    final felt = recordHaptics(tester);
    await open(tester);
    await tester.tap(find.text('Today'));
    await tester.pumpAndSettle();
    expect(felt, isEmpty);
    await tester.tap(find.text('Goals'));
    await tester.pumpAndSettle();
    expect(felt, [tick]);
  });

  testWidgets('a tab tapped while a swipe settles wins', (tester) async {
    setScreen(tester, const Size(400, 800));
    final felt = recordHaptics(tester);
    final router = await open(tester);
    // At every moment of the slide, also just before and after halfway.
    for (var wait = 0; wait <= 400; wait += 16) {
      router.go('/today');
      await tester.pumpAndSettle();
      felt.clear();
      await tester.flingFrom(
        const Offset(300, 400),
        const Offset(-100, 0),
        1500,
      );
      await tester.pump();
      await tester.pump(Duration(milliseconds: wait));
      await tester.tap(find.text('Record'));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/record', reason: '$wait ms');
      expect(
        find.text('First page of Record').hitTestable(),
        findsOneWidget,
        reason: '$wait ms',
      );
      // One for Record, and one for Plan if the swipe had got that far.
      expect(felt.length, inInclusiveRange(1, 2), reason: '$wait ms');
    }
  });

  testWidgets('each tab is announced as selected or not', (tester) async {
    final router = await open(tester);
    router.go('/goals');
    await tester.pumpAndSettle();
    for (final tab in _tabs) {
      final semantics = tester.getSemantics(find.text(tab));
      expect(semantics.label, tab);
      expect(semantics.flagsCollection.isButton, isTrue, reason: tab);
      expect(
        semantics.flagsCollection.isSelected,
        tab == 'Goals' ? Tristate.isTrue : Tristate.isFalse,
        reason: tab,
      );
    }
  });

  testWidgets('the tabs that are not open are softer', (tester) async {
    await open(tester);
    final colors = DiyaColors.of(Prahar.yaman);
    for (final tab in _tabs) {
      expect(
        tester.widget<Text>(find.text(tab)).style?.color,
        tab == 'Today' ? colors.cream : colors.soft,
        reason: tab,
      );
    }
  });

  for (final (width, scale) in [(320.0, 2.0), (320.0, 1.0), (380.0, 1.3)]) {
    testWidgets('the tabs fit in one row, $width wide at $scale', (
      tester,
    ) async {
      setScreen(tester, Size(width, 480), textScale: scale);
      await open(tester);
      expect(tester.takeException(), isNull);

      final targets = [
        for (final tab in _tabs) tester.getSemantics(find.text(tab)).rect.size,
      ];
      expect(targets, everyElement(_isLargeEnough));
      final places = [for (final tab in _tabs) tester.getRect(find.text(tab))];
      expect(places.map((place) => place.top).toSet(), hasLength(1));
      expect(places.first.left, greaterThanOrEqualTo(0));
      expect(places.last.right, lessThanOrEqualTo(width));
      for (var i = 1; i < places.length; i++) {
        expect(places[i].left, greaterThan(places[i - 1].right + 8));
      }
    });
  }

  testWidgets('the tabs stay clear of the system bar', (tester) async {
    setScreen(tester, const Size(360, 640));
    tester.view.viewPadding = const FakeViewPadding(bottom: 48);
    tester.view.padding = const FakeViewPadding(bottom: 48);
    await open(tester);
    expect(
      tester.getRect(find.text('Plan')).bottom,
      lessThanOrEqualTo(640 - 48),
    );
  });
}

final Matcher _isLargeEnough = predicate<Size>(
  (size) => size.width >= 48 && size.height >= 48,
  'is at least 48 by 48',
);
