import 'package:diya/app/app.dart';
import 'package:diya/app/injection.dart';
import 'package:diya/core/database/app_database.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:diya/features/journey/presentation/pages/start_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/configure_offline.dart';
import '../helpers/database.dart';

void main() {
  /// Lets the real database and plan file answer.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pumpAndSettle();
    }
  }

  testWidgets('from a new install to Today, then a restart on Today', (
    tester,
  ) async {
    // Outlives the app around it, as the file on a phone would.
    final storage = memoryDatabase();
    addTearDown(getIt.reset);

    Future<void> launch() async {
      await getIt.reset();
      await configureOffline();
      await getIt.unregister<AppDatabase>();
      getIt.registerSingleton(storage);
      await tester.pumpWidget(const DiyaApp());
      await settle(tester);
    }

    await launch();
    expect(find.byType(StartPage), findsOneWidget);

    for (var i = 0; i < 3; i++) {
      await tester.tap(find.bySemanticsLabel('Later day'));
      await tester.pump();
    }
    await tester.tap(find.text('Begin'));
    await settle(tester);
    expect(find.byType(StartPage), findsNothing);
    expect(find.text('Record'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await launch();
    expect(find.byType(StartPage), findsNothing);
    expect(find.text('Record'), findsOneWidget);
    final progress = await tester.runAsync(
      () => getIt<JourneyRepository>().watch().first,
    );
    expect(progress!.firstDay, 4);
  });
}
