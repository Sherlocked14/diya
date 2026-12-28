import 'package:diya/app/router/routes.dart';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';

GoRouter createRouter({
  required ValueListenable<bool> hasBegun,
  required int totalDays,
}) => GoRouter(
  routes: $appRoutes,
  navigatorKey: rootNavigatorKey,
  initialLocation: const TodayRoute().location,
  // Another app may start this one with a path of its own.
  overridePlatformDefaultLocation: true,
  refreshListenable: hasBegun,
  redirect: (_, state) {
    final start = const StartRoute().location;
    if (!hasBegun.value) return start;

    final number = state.pathParameters['number'];
    final isUnknown = state.error != null;
    final isOutsidePlan = number != null && !_isDay(number, totalDays);
    return isUnknown || isOutsidePlan || state.matchedLocation == start
        ? const TodayRoute().location
        : null;
  },
);

bool _isDay(String text, int totalDays) {
  final number = int.tryParse(text);
  return number != null && number >= 1 && number <= totalDays;
}
