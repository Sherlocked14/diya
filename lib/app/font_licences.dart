import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const _licences = {
  'Rozha One': 'assets/fonts/OFL-RozhaOne.txt',
  'Mukta': 'assets/fonts/OFL-Mukta.txt',
  'Noto Nastaliq Urdu': 'assets/fonts/OFL-NotoNastaliqUrdu.txt',
};

/// Adds each font's licence to the app's licence page, as the licences ask.
void registerFontLicences() => LicenseRegistry.addLicense(() async* {
  for (final MapEntry(key: font, value: file) in _licences.entries) {
    yield LicenseEntryWithLineBreaks([font], await rootBundle.loadString(file));
  }
});
