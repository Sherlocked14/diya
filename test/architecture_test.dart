import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('the app', () {
    test('domain code imports no framework', () {
      expect(domainFrameworkImports(), isEmpty);
    });

    test('features use only the domain of other features', () {
      expect(crossFeatureImports(), isEmpty);
    });

    test('vibrates only through the four feelings', () {
      final elsewhere = [
        for (final file in Directory('lib').listSync(recursive: true))
          if (file is File &&
              file.path.endsWith('.dart') &&
              file.path != 'lib/shared/haptics.dart' &&
              file.readAsStringSync().contains('HapticFeedback'))
            file.path,
      ];
      expect(elsewhere, isEmpty);
    });
  });

  group('the rules', () {
    const allowed = [
      ('goals/domain/a.dart', 'package:equatable/equatable.dart'),
      ('goals/domain/a.dart', 'dart:math'),
      ('record/domain/a.dart', 'dart:io'),
      ('goals/domain/a.dart', 'package:diya/core/time/app_date.dart'),
      ('goals/domain/a.dart', 'package:diya/features/plan/domain/b.dart'),
      ('goals/data/a.dart', 'package:drift/drift.dart'),
      ('goals/data/a.dart', 'package:diya/features/goals/domain/b.dart'),
      ('goals/presentation/a.dart', 'package:diya/features/plan/domain/b.dart'),
      ('goals/presentation/a.dart', '../domain/b.dart'),
    ];
    const forbidden = [
      ('goals/domain/a.dart', 'package:flutter/widgets.dart'),
      ('goals/domain/a.dart', 'package:drift/drift.dart'),
      ('goals/domain/a.dart', 'package:dio/dio.dart'),
      ('goals/domain/a.dart', 'dart:ui'),
      ('goals/domain/a.dart', 'dart:io'),
      ('record/domain/a.dart', 'dart:ui'),
      ('goals/domain/a.dart', 'package:diya/core/database/app_database.dart'),
      ('goals/domain/a.dart', 'package:diya/core/time/moment_cubit.dart'),
      ('goals/domain/a.dart', 'package:diya/features/goals/data/b.dart'),
      ('goals/data/a.dart', 'package:diya/features/goals/presentation/b.dart'),
      ('goals/presentation/a.dart', 'package:diya/features/goals/data/b.dart'),
      ('goals/presentation/a.dart', 'package:diya/features/plan/data/b.dart'),
      (
        'goals/presentation/a.dart',
        'package:diya/features/plan/presentation/b.dart',
      ),
      ('goals/presentation/a.dart', '../../plan/data/b.dart'),
      ('goals/presentation/a.dart', 'package:diya/app/router/routes.dart'),
    ];

    for (final (file, import) in allowed) {
      test('$file may import $import', () {
        expect(
          isForbidden(from: 'lib/features/$file', import: import),
          isFalse,
        );
      });
    }
    for (final (file, import) in forbidden) {
      test('$file may not import $import', () {
        expect(isForbidden(from: 'lib/features/$file', import: import), isTrue);
      });
    }

    test('a broken rule inside a real file is reported', () {
      final root = Directory.systemTemp.createTempSync('diya_architecture');
      addTearDown(() => root.deleteSync(recursive: true));
      File('${root.path}/lib/features/goals/domain/goal.dart')
        ..createSync(recursive: true)
        ..writeAsStringSync("import 'package:drift/drift.dart';\n");
      File('${root.path}/lib/features/goals/presentation/page.dart')
        ..createSync(recursive: true)
        ..writeAsStringSync(
          "export 'package:diya/features/plan/data/model.dart';\n",
        );

      expect(domainFrameworkImports(root: root.path), hasLength(1));
      expect(crossFeatureImports(root: root.path), hasLength(1));
    });
  });
}

/// Imports in domain code that tie it to a framework or an outer layer.
List<String> domainFrameworkImports({String root = '.'}) => [
  for (final (:from, :import) in _featureImports(root))
    if (_Location.of(from)?.layer == 'domain' &&
        isForbidden(from: from, import: import))
      '$from imports $import',
];

/// Every other import that breaks the rules between features and layers.
List<String> crossFeatureImports({String root = '.'}) => [
  for (final (:from, :import) in _featureImports(root))
    if (_Location.of(from)?.layer != 'domain' &&
        isForbidden(from: from, import: import))
      '$from imports $import',
];

bool isForbidden({required String from, required String import}) {
  final source = _Location.of(from);
  if (source == null) return false;

  final path = _pathInApp(from: from, import: import);
  if (path == null) {
    // A backup is a file, for its rules too.
    if (source.feature == 'record' && import == 'dart:io') return false;
    return source.layer == 'domain' && !_plainDart.contains(import);
  }

  // Only the app knows how its features are wired and routed.
  if (path.startsWith('lib/app/')) return true;

  final target = _Location.of(path);
  if (target == null) {
    return source.layer == 'domain' && !_isPlainCore(path);
  }
  if (source.feature != target.feature) return target.layer != 'domain';
  return switch (source.layer) {
    'domain' => target.layer != 'domain',
    'data' => target.layer == 'presentation',
    _ => target.layer == 'data',
  };
}

const _plainDart = {
  'dart:async',
  'dart:collection',
  'dart:convert',
  'dart:math',
  'package:clock/clock.dart',
  'package:equatable/equatable.dart',
  'package:meta/meta.dart',
};

bool _isPlainCore(String path) =>
    path.startsWith('lib/core/result/') ||
    (path.startsWith('lib/core/time/') && !path.endsWith('_cubit.dart'));

/// The imported file's path from the project root, or null if it is outside.
String? _pathInApp({required String from, required String import}) {
  const app = 'package:diya/';
  if (import.startsWith(app)) return 'lib/${import.substring(app.length)}';
  if (import.contains(':')) return null;
  return Uri.parse(from).resolve(import).path;
}

final _directive = RegExp(
  r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''',
  multiLine: true,
);

Iterable<({String from, String import})> _featureImports(String root) sync* {
  final features = Directory('$root/lib/features');
  if (!features.existsSync()) return;
  for (final file in features.listSync(recursive: true).whereType<File>()) {
    if (!file.path.endsWith('.dart')) continue;
    final from = file.path.substring(root.length + 1);
    for (final match in _directive.allMatches(file.readAsStringSync())) {
      yield (from: from, import: match.group(1)!);
    }
  }
}

class _Location {
  const new(this.feature, this.layer);

  static _Location? of(String path) {
    final parts = path.split('/');
    if (parts.length < 5 || parts[0] != 'lib' || parts[1] != 'features') {
      return null;
    }
    return _Location(parts[2], parts[3]);
  }

  final String feature;
  final String layer;
}
