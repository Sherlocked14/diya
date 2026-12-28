import 'package:diya/app/router/journey_start.dart';
import 'package:diya/app/router/routes.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:go_router/go_router.dart';

GoRouter createRouter({
  required JourneyRepository journey,
  required int totalDays,
}) {
  final start = JourneyStart(journey);
  return GoRouter(
    routes: $appRoutes,
    navigatorKey: rootNavigatorKey,
    initialLocation: const TodayRoute().location,
    // Another app may start this one with a path of its own.
    overridePlatformDefaultLocation: true,
    refreshListenable: start,
    redirect: (_, state) => switch (start.hasBegun) {
      final bool hasBegun => _redirect(state, totalDays, hasBegun: hasBegun),
      final Future<bool> answer => answer.then(
        (hasBegun) => _redirect(state, totalDays, hasBegun: hasBegun),
      ),
    },
  );
}

String? _redirect(
  GoRouterState state,
  int totalDays, {
  required bool hasBegun,
}) {
  final start = const StartRoute().location;
  if (!hasBegun) return start;

  final number = state.pathParameters['number'];
  final isUnknown = state.error != null;
  final isOutsidePlan = number != null && !_isDay(number, totalDays);
  return isUnknown || isOutsidePlan || state.matchedLocation == start
      ? const TodayRoute().location
      : null;
}

bool _isDay(String text, int totalDays) {
  final number = int.tryParse(text);
  return number != null && number >= 1 && number <= totalDays;
}
