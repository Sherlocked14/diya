import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'helpers/no_internet.dart';

/// Runs around every test file. A test that forgets to replace the network
/// fails here, even though the app itself says nothing about a failed download.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  setUp(() {
    // Set for each test, because the widget test binding puts in its own.
    HttpOverrides.global = NoInternet();
    takeInternetTries();
  });
  tearDown(
    () => expect(
      takeInternetTries(),
      isEmpty,
      reason: 'The test tried to reach the internet. Use configureOffline.',
    ),
  );
  await testMain();
}
