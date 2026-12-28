import 'dart:convert';

import 'package:diya/app/font_licences.dart';
import 'package:diya/core/theme/diya_text.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every font the text styles name is in the app', () async {
    final manifest = await rootBundle.loadString('FontManifest.json');
    final weights = {
      for (final font
          in (jsonDecode(manifest) as List).cast<Map<String, Object?>>())
        font['family']: [
          for (final file in font['fonts']! as List)
            (file as Map<String, Object?>)['weight'],
        ],
    };

    const text = DiyaText.standard;
    for (final style in [text.title, text.body, text.verseUrdu]) {
      expect(weights, contains(style.fontFamily));
    }
    expect(weights[text.body.fontFamily], containsAll([400, 500]));
  });

  test('every font comes with its licence', () async {
    registerFontLicences();

    final licences = {
      await for (final entry in LicenseRegistry.licenses)
        entry.packages.first: entry.paragraphs.map((p) => p.text).join(' '),
    };

    for (final font in ['Rozha One', 'Mukta', 'Noto Nastaliq Urdu']) {
      expect(licences[font], contains('SIL Open Font License'), reason: font);
    }
  });
}
