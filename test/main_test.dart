import 'package:diya/app/app.dart';
import 'package:diya/app/injection.dart';
import 'package:diya/core/database/app_database.dart';
import 'package:diya/main.dart' as app;
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('starting the app shows it and registers the font licences', (
    tester,
  ) async {
    addTearDown(() async {
      // Without a phone the real database never opens, so it cannot be closed.
      await getIt.unregister<AppDatabase>(disposingFunction: (_) {});
      await getIt.reset();
    });
    await app.main();
    // The database puts off opening with a timer of no length.
    await tester.pump(Duration.zero);
    expect(find.byType(DiyaApp), findsOneWidget);

    final licensed = await tester.runAsync(
      () async => {
        await for (final entry in LicenseRegistry.licenses) ...entry.packages,
      },
    );
    expect(licensed, containsAll(['Rozha One', 'Mukta', 'Noto Nastaliq Urdu']));
  });
}
