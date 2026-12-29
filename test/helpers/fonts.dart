import 'dart:io';

import 'package:flutter/services.dart';

/// Loads the app's real fonts, for tests that ask whether text fits.
Future<void> loadFonts() async {
  for (final (family, files) in [
    ('RozhaOne', ['RozhaOne-Regular']),
    ('Mukta', ['Mukta-Regular', 'Mukta-Medium']),
    ('NotoNastaliqUrdu', ['NotoNastaliqUrdu']),
  ]) {
    final loader = FontLoader(family);
    for (final file in files) {
      final bytes = File('assets/fonts/$file.ttf').readAsBytesSync();
      loader.addFont(Future.syncValue(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }
}
