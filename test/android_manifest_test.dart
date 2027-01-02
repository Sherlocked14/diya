import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Debug builds get their internet permission from another manifest, so only
/// this one says what a release may do.
void main() {
  final manifest = File('android/app/src/main/AndroidManifest.xml')
      .readAsStringSync();

  test('release builds ask for these three and nothing else', () {
    const asked = ['INTERNET', 'POST_NOTIFICATIONS', 'USE_EXACT_ALARM'];
    for (final name in asked) {
      expect(
        manifest,
        contains('<uses-permission android:name="android.permission.$name"/>'),
      );
    }
    expect('<uses-permission'.allMatches(manifest), hasLength(asked.length));
    expect('android.permission.'.allMatches(manifest), hasLength(asked.length));
  });

  test('no other app can ring the bell', () {
    expect(
      manifest,
      matches(
        RegExp(
          r'<receiver\s+android:name="\.BellReceiver"\s+'
          r'android:exported="false"\s*/>',
        ),
      ),
    );
  });

  // Android adds what the plugins ask for to what the app asks for.
  test('and neither do the plugins', () {
    final found = jsonDecode(
      File('.flutter-plugins-dependencies').readAsStringSync(),
    ) as Map<String, dynamic>;
    final plugins =
        ((found['plugins'] as Map<String, dynamic>)['android'] as List<dynamic>)
            .cast<Map<String, dynamic>>();
    expect(
      plugins.map((plugin) => plugin['name']),
      containsAll(['share_plus', 'android_file_picker']),
    );
    for (final plugin in plugins) {
      final manifest = File(
        '${plugin['path']}/android/src/main/AndroidManifest.xml',
      );
      if (!manifest.existsSync()) continue;
      expect(
        manifest.readAsStringSync(),
        isNot(contains('uses-permission')),
        reason: '${plugin['name']}',
      );
    }
  });
}
