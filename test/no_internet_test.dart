import 'dart:io';

import 'package:diya/app/injection.dart';
import 'package:diya/features/plan/domain/repositories/plan_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/no_internet.dart';

void main() {
  // The widget test below puts in the binding's own client while this file is
  // being read, so the guard has to come back before anything runs.
  final whileReading = HttpOverrides.current;
  late HttpOverrides? beforeAll;
  setUpAll(() {
    beforeAll = HttpOverrides.current;
    HttpOverrides.global = null;
  });

  test('the guard is there from the start, and again for each test', () {
    expect(whileReading, isA<NoInternet>());
    expect(beforeAll, isA<NoInternet>());
    expect(HttpOverrides.current, isA<NoInternet>());
  });

  tearDown(getIt.reset);

  testWidgets('a test that forgets to replace the network is caught', (
    tester,
  ) async {
    await configureDependencies();
    await tester.runAsync(() async {
      final plan = getIt<PlanRepository>();
      await plan.load();
      await plan.refresh();
    });
    final [address] = takeInternetTries();
    expect(address.host, 'raw.githubusercontent.com');
  });
}
