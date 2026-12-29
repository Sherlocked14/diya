import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Debug builds get their internet permission from another manifest, so only
/// this one says what a release may do.
void main() {
  final manifest = File('android/app/src/main/AndroidManifest.xml')
      .readAsStringSync();

  test('release builds may use the internet', () {
    expect(
      manifest,
      contains('<uses-permission android:name="android.permission.INTERNET"/>'),
    );
  });

  test('and ask for nothing else', () {
    expect('<uses-permission'.allMatches(manifest), hasLength(1));
    expect('android.permission.'.allMatches(manifest), hasLength(1));
  });
}
