import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _main = 'android/app/src/main';

void main() {
  test('every launch theme is the same plain dark colour', () {
    final themes = Directory('$_main/res')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('styles.xml'))
        .toList();
    expect(
      themes.map((file) => file.parent.uri.pathSegments.reversed.elementAt(1)),
      // A night folder would win over v31 and bring the white icon plate back.
      unorderedEquals(['values', 'values-v31']),
    );
    for (final theme in themes) {
      final text = theme.readAsStringSync();
      expect(text, contains('@color/launch'), reason: theme.path);
      expect(text, isNot(contains('Light')), reason: theme.path);
      expect(text, isNot(contains('colorBackground')), reason: theme.path);
    }

    final colour = RegExp('name="launch">#([0-9A-F]{6})<')
        .firstMatch(File('$_main/res/values/colors.xml').readAsStringSync());
    final rgb = int.parse(colour!.group(1)!, radix: 16);
    for (final channel in [rgb >> 16, (rgb >> 8) & 0xFF, rgb & 0xFF]) {
      expect(channel, lessThan(0x40));
    }
  });

  test('Android 12 draws the same colour, without an icon', () {
    final theme = File('$_main/res/values-v31/styles.xml').readAsStringSync();
    final items = {
      for (final item in RegExp(
        '<item name="([^"]+)">([^<]+)</item>',
      ).allMatches(theme))
        item.group(1): item.group(2),
    };
    expect(items, {
      'android:windowBackground': '@color/launch',
      'android:windowSplashScreenBackground': '@color/launch',
      'android:windowSplashScreenAnimatedIcon': '@android:color/transparent',
    });
  });

  test('Android copies nothing to its own backup', () {
    final manifest = File('$_main/AndroidManifest.xml').readAsStringSync();
    expect(manifest, contains('android:allowBackup="false"'));
  });

  test('a release is never signed with the debug key', () {
    // An install signed with it could not be updated later.
    final build = File('android/app/build.gradle.kts').readAsStringSync();
    expect(build, contains('key.properties'));
    expect(build, isNot(contains('"debug"')));
    expect(build, isNot(contains('TODO')));
  });

  test('links from outside do not open pages', () {
    final manifest = File('$_main/AndroidManifest.xml').readAsStringSync();
    expect(
      manifest,
      matches(
        RegExp(
          r'"flutter_deeplinking_enabled"\s+android:value="false"',
          multiLine: true,
        ),
      ),
    );
  });
}
