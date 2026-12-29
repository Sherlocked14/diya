import 'package:diya/app/injection.dart';
import 'package:diya/features/plan/domain/repositories/plan_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/no_internet.dart';

void main() {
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
