import 'dart:async';

import 'package:diya/app/injection.dart';
import 'package:diya/app/router/restore_scope.dart';
import 'package:diya/app/router/tab_pages.dart';
import 'package:diya/app/router/tab_shell.dart';
import 'package:diya/core/bell/bell.dart';
import 'package:diya/features/goals/presentation/cubits/goals_cubit.dart';
import 'package:diya/features/goals/presentation/pages/goals_page.dart';
import 'package:diya/features/journey/presentation/cubits/close_day_cubit.dart';
import 'package:diya/features/journey/presentation/cubits/lotus_cubit.dart';
import 'package:diya/features/journey/presentation/cubits/pond_cubit.dart';
import 'package:diya/features/journey/presentation/cubits/sitting_times_cubit.dart';
import 'package:diya/features/journey/presentation/cubits/start_cubit.dart';
import 'package:diya/features/journey/presentation/cubits/today_cubit.dart';
import 'package:diya/features/journey/presentation/pages/close_day_page.dart';
import 'package:diya/features/journey/presentation/pages/lotus_page.dart';
import 'package:diya/features/journey/presentation/pages/pond_page.dart';
import 'package:diya/features/journey/presentation/pages/start_page.dart';
import 'package:diya/features/journey/presentation/pages/today_page.dart';
import 'package:diya/features/journey/presentation/widgets/pond_strip.dart';
import 'package:diya/features/plan/presentation/cubits/day_cubit.dart';
import 'package:diya/features/plan/presentation/cubits/plan_cubit.dart';
import 'package:diya/features/plan/presentation/pages/day_page.dart';
import 'package:diya/features/plan/presentation/pages/plan_page.dart';
import 'package:diya/features/plan/presentation/pages/verse_page.dart';
import 'package:diya/features/record/presentation/cubits/backup_cubit.dart';
import 'package:diya/features/record/presentation/cubits/record_cubit.dart';
import 'package:diya/features/record/presentation/pages/record_page.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

part 'routes.g.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();

@TypedStatefulShellRoute<TabsRoute>(
  branches: [
    TypedStatefulShellBranch<TodayBranch>(
      routes: [TypedGoRoute<TodayRoute>(path: '/today')],
    ),
    TypedStatefulShellBranch<PlanBranch>(
      routes: [TypedGoRoute<PlanRoute>(path: '/plan')],
    ),
    TypedStatefulShellBranch<GoalsBranch>(
      routes: [TypedGoRoute<GoalsRoute>(path: '/goals')],
    ),
    TypedStatefulShellBranch<RecordBranch>(
      routes: [TypedGoRoute<RecordRoute>(path: '/record')],
    ),
  ],
)
class TabsRoute extends StatefulShellRouteData {
  const new();

  static Widget $navigatorContainerBuilder(
    BuildContext context,
    StatefulNavigationShell shell,
    List<Widget> tabs,
  ) => TabPages(
    current: shell.currentIndex,
    onSwiped: (i) => openTab(shell, i),
    children: tabs,
  );

  @override
  Widget builder(
    BuildContext context,
    GoRouterState state,
    StatefulNavigationShell navigationShell,
  ) => TabShell(navigationShell);
}

// Each tab has its page before it is first opened, or a swipe would bring in an
// empty one. TabPages decides when that page is built.

class TodayBranch extends StatefulShellBranchData {
  const new();

  static const $preload = true;
}

class PlanBranch extends StatefulShellBranchData {
  const new();

  static const $preload = true;
}

class GoalsBranch extends StatefulShellBranchData {
  const new();

  static const $preload = true;
}

class RecordBranch extends StatefulShellBranchData {
  const new();

  static const $preload = true;
}

class TodayRoute extends GoRouteData with $TodayRoute {
  const new();

  @override
  Widget build(BuildContext context, GoRouterState state) => MultiBlocProvider(
    providers: [
      BlocProvider(
        create: (context) =>
            TodayCubit(getIt(), getIt(), getIt(), context.read()),
      ),
      BlocProvider(create: (_) => SittingTimesCubit(getIt())),
    ],
    child: TodayPage(
      onOpenDay: (day) => _openOverTabs(context, DayRoute(day).location),
      onOpenVerse: (day) => _openOverTabs(context, VerseRoute(day).location),
      onSit: (day, targetId) =>
          _openOverTabs(context, LotusRoute(day, targetId).location),
      onCloseDay: () => _openOverTabs(context, const CloseDayRoute().location),
      onOpenRecord: () => const RecordRoute().go(context),
    ),
  );
}

class PlanRoute extends GoRouteData with $PlanRoute {
  const new();

  @override
  Widget build(BuildContext context, GoRouterState state) => BlocProvider(
    create: (context) => PlanCubit(getIt(), getIt(), context.read()),
    child: PlanPage(
      onOpenDay: (day) => _openOverTabs(context, DayRoute(day).location),
    ),
  );
}

class GoalsRoute extends GoRouteData with $GoalsRoute {
  const new();

  @override
  Widget build(BuildContext context, GoRouterState state) => BlocProvider(
    create: (context) => GoalsCubit(getIt(), context.read()),
    child: const GoalsPage(),
  );
}

class RecordRoute extends GoRouteData with $RecordRoute {
  const new();

  @override
  Widget build(BuildContext context, GoRouterState state) => MultiBlocProvider(
    providers: [
      BlocProvider(
        create: (context) => RecordCubit(getIt(), getIt(), context.read()),
      ),
      BlocProvider(create: (_) => PondCubit(getIt(), getIt(), getIt())),
      BlocProvider(
        create: (context) {
          final RestoreScope(:onRestore, :failure) = RestoreScope.of(context);
          return BackupCubit(
            getIt(),
            getIt(),
            onRestore: onRestore,
            message: failure,
          );
        },
      ),
    ],
    child: RecordPage(
      pond: PondStrip(
        onOpen: () => _openOverTabs(context, const PondRoute().location),
      ),
      onOpenVerse: (day) => _openOverTabs(context, VerseRoute(day).location),
    ),
  );
}

// The routes below cover the tabs. Open them with _openOverTabs, so that the
// system back button returns to the tab underneath.

@TypedGoRoute<DayRoute>(path: '/days/:number')
class DayRoute extends GoRouteData with $DayRoute {
  const new(this.number);

  static final GlobalKey<NavigatorState> $parentNavigatorKey = rootNavigatorKey;

  final int number;

  @override
  Widget build(BuildContext context, GoRouterState state) => _dayProvider(
    number,
    child: DayPage(
      onBack: () => _goBack(context),
      onReopened: () => const TodayRoute().go(context),
    ),
  );
}

@TypedGoRoute<VerseRoute>(path: '/days/:number/verse')
class VerseRoute extends GoRouteData with $VerseRoute {
  const new(this.number);

  static final GlobalKey<NavigatorState> $parentNavigatorKey = rootNavigatorKey;

  final int number;

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      _dayProvider(number, child: VersePage(onBack: () => _goBack(context)));
}

@TypedGoRoute<LotusRoute>(path: '/days/:number/sit/:targetId')
class LotusRoute extends GoRouteData with $LotusRoute {
  const new(this.number, this.targetId);

  static final GlobalKey<NavigatorState> $parentNavigatorKey = rootNavigatorKey;

  final int number;
  final String targetId;

  @override
  Widget build(BuildContext context, GoRouterState state) => BlocProvider(
    key: ValueKey((number, targetId)),
    create: (_) =>
        LotusCubit(getIt(), getIt(), getIt(), day: number, targetId: targetId),
    child: LotusPage(
      screen: getIt(),
      bell: getIt(),
      onBack: () => _goBack(context),
    ),
  );
}

@TypedGoRoute<PondRoute>(path: '/pond')
class PondRoute extends GoRouteData with $PondRoute {
  const new();

  static final GlobalKey<NavigatorState> $parentNavigatorKey = rootNavigatorKey;

  @override
  Widget build(BuildContext context, GoRouterState state) => BlocProvider(
    create: (_) => PondCubit(getIt(), getIt(), getIt()),
    child: PondPage(onBack: () => _goBack(context)),
  );
}

@TypedGoRoute<CloseDayRoute>(path: '/close')
class CloseDayRoute extends GoRouteData with $CloseDayRoute {
  const new();

  static final GlobalKey<NavigatorState> $parentNavigatorKey = rootNavigatorKey;

  @override
  Widget build(BuildContext context, GoRouterState state) => BlocProvider(
    create: (_) => CloseDayCubit(getIt(), getIt(), getIt(), getIt(), getIt()),
    child: CloseDayPage(onBack: () => _goBack(context)),
  );
}

@TypedGoRoute<StartRoute>(path: '/start')
class StartRoute extends GoRouteData with $StartRoute {
  const new();

  static final GlobalKey<NavigatorState> $parentNavigatorKey = rootNavigatorKey;

  @override
  Widget build(BuildContext context, GoRouterState state) => BlocProvider(
    create: (_) => StartCubit(getIt(), getIt()),
    child: const StartPage(),
  );
}

/// The key gives each day its own cubit when one is opened in place of another.
Widget _dayProvider(int number, {required Widget child}) => BlocProvider(
  key: ValueKey(number),
  create: (_) => DayCubit(getIt(), getIt(), getIt(), number),
  child: child,
);

/// Opens the page at [location] from a tab, unless one is open already.
///
/// The router knows of a new page at once, but a second tap can still land on
/// the tab before the page is drawn. It would open the same page twice.
void _openOverTabs(BuildContext context, String location) {
  final router = GoRouter.of(context);
  final pages = router.routerDelegate.currentConfiguration;
  if (pages.last is ImperativeRouteMatch) return;
  unawaited(router.push<void>(location));
}

/// Opens the lotus at [place] over Today, whatever was open before.
void openLotus(GoRouter router, BellPlace place) {
  final location = LotusRoute(place.day, place.targetId).location;
  final pages = router.routerDelegate.currentConfiguration;
  if (pages.last.matchedLocation == location) return;
  router.go(const TodayRoute().location);
  unawaited(router.push<void>(location));
}

void _goBack(BuildContext context) =>
    context.canPop() ? context.pop() : const TodayRoute().go(context);
