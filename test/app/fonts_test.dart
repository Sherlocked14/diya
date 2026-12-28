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

  test('each weight of Mukta is the file of that weight', () async {
    final manifest = await rootBundle.loadString('FontManifest.json');
    final mukta = (jsonDecode(manifest) as List)
        .cast<Map<String, Object?>>()
        .singleWhere((font) => font['family'] == 'Mukta');

    for (final file in (mukta['fonts']! as List).cast<Map<String, Object?>>()) {
      final font = await rootBundle.load(file['asset']! as String);
      expect(_weightInside(font), file['weight']);
    }
  });

  test('every font comes with its licence', () async {
    registerFontLicences();

    final licences = {
      await for (final entry in LicenseRegistry.licenses)
        entry.packages.first: entry.paragraphs.map((p) => p.text).join(' '),
    };

    for (final (font, maker) in [
      ('Rozha One', 'Indian Type Foundry'),
      ('Mukta', 'Girish Dalvi, Ek Type'),
      ('Noto Nastaliq Urdu', 'The Noto Project Authors'),
    ]) {
      expect(licences[font], contains('SIL Open Font License'), reason: font);
      expect(licences[font], contains(maker), reason: font);
    }
  });
}

/// The weight a font file gives itself, from its OS/2 table.
int _weightInside(ByteData font) {
  final tables = font.getUint16(4);
  for (var entry = 12; entry < 12 + tables * 16; entry += 16) {
    final name = String.fromCharCodes(
      Uint8List.sublistView(font, entry, entry + 4),
    );
    if (name == 'OS/2') return font.getUint16(font.getUint32(entry + 8) + 4);
  }
  throw StateError('No OS/2 table');
}
