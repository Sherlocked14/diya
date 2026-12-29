import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'helpers/no_internet.dart';

/// Runs around every test file. A test that forgets to replace the network
/// fails here, even though the app itself says nothing about a failed download.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  void guard() => HttpOverrides.global = NoInternet();

  // Set again before anything runs, because the widget test binding puts in its
  // own client. Tries from before a test are told by that test.
  guard();
  setUpAll(guard);
  setUp(guard);
  tearDown(
    () => expect(
      takeInternetTries(),
      isEmpty,
      reason: 'The test tried to reach the internet. Use configureOffline.',
    ),
  );
  await testMain();
}
