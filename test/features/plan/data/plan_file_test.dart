import 'dart:convert';

import 'package:diya/core/result/result.dart';
import 'package:diya/features/plan/data/datasources/plan_asset_source.dart';
import 'package:diya/features/plan/data/models/plan_model.dart';
import 'package:diya/features/plan/data/plan_parser.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/plan_json.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Plan plan;

  setUpAll(() async {
    final bundled = PlanAssetSource(rootBundle);
    plan = switch (parsePlan(await bundled.read())) {
      Ok(:final value) => value,
      Err(:final message) => throw StateError(message),
    };
  });

  test('the bundled plan is complete', () {
    expect(plan.formatVersion, 1);
    expect(plan.revision, 1);
    expect(plan.days.map((d) => d.number), List.generate(23, (i) => i + 1));
    expect(plan.day(8).title, 'SyncKit');
    expect(plan.days.where((d) => d.isMilestone).map((d) => d.number), [8, 13]);
    expect(plan.phases.map((p) => p.title), [
      'Visibility',
      'Foundation',
      'Side quest',
      'Nomad',
      'Mastery',
    ]);
  });

  test('questions sit on the right days', () {
    expect(plan.day(7).questions.single, contains('encrypted database'));
    expect(plan.day(9).questions, hasLength(2));
    for (var d = 13; d <= 20; d++) {
      expect(plan.day(d).questions, isNotEmpty);
    }
  });

  test('a poet is described the same way every time', () {
    final notes = <String, Set<String>>{};
    for (final d in plan.days) {
      notes.putIfAbsent(d.verse.poet.name, () => {}).add(d.verse.poet.note);
    }
    expect(notes.values.every((n) => n.length == 1), isTrue);
  });

  test('no verse line is empty', () {
    for (final d in plan.days) {
      final lines = [...d.verse.hindi, ...d.verse.urdu];
      expect(d.verse.hindi, isNotEmpty);
      expect(lines.where((line) => line.trim().isEmpty), isEmpty);
    }
  });

  test('only a target that says Read follows the reading list', () {
    for (final d in plan.days) {
      for (final target in d.targets) {
        expect(target.followsReading, target.text == 'Read');
      }
    }
  });

  test('every ID is a slug naming its day, and unique within it', () {
    for (final d in plan.days) {
      final day = 'd${'${d.number}'.padLeft(2, '0')}';
      final reading = d.reading.map((item) => item.id).toList();
      final targets = d.targets.map((target) => target.id).toList();
      for (final id in reading) {
        expect(id, matches('^$day-r(-[a-z0-9]+)+\$'));
        expect(id, isNot(matches(r'-r-\d+$')));
      }
      for (final id in targets) {
        expect(id, matches('^$day(-[a-z0-9]+)+\$'));
      }
      final all = [...reading, ...targets];
      expect(all.toSet(), hasLength(all.length));
    }
  });

  // Stored progress points at these, so changing one loses what was lit.
  test('no ID has been renamed', () {
    expect(plan.days, hasLength(_ids.length));
    for (final d in plan.days) {
      expect(
        [
          ...d.reading.map((item) => item.id),
          ...d.targets.map((target) => target.id),
        ],
        unorderedEquals([
          for (final id in _ids[d.number - 1].trim().split(RegExp(r'\s+')))
            'd${'${d.number}'.padLeft(2, '0')}-$id',
        ]),
      );
    }
  });

  test('every day survives being saved and read back', () {
    for (final day in plan.days) {
      final saved = jsonEncode(PlanDayModel.fromEntity(day).toJson());
      final read = jsonDecode(saved) as Map<String, dynamic>;

      expect(PlanDayModel.fromJson(read).toEntity(), day);
    }
  });

  test('the models write the file exactly as it was read', () {
    final written = jsonEncode(PlanModel.fromJson(planJson()).toJson());

    expect(jsonDecode(written), planJson());
  });
}

const _ids = [
  '''
  r-role-descriptions r-last-year-work read-role-descriptions list-work write-resume
  send-resume
  ''',
  '''
  r-engineer-profiles r-findable-profile study-profiles
  rewrite-linkedin set-up-second-profile send-introductions
  ''',
  '''
  r-community-questions r-profile-pages join-communities answer-question
  write-profile message-people
  ''',
  '''
  r-flutter-trees r-const-rebuilds r-debug-print-rebuilds read practise
  build answer push
  ''',
  '''
  r-coroutines r-ktor-routing r-exposed read practise build answer push
  ''',
  '''
  r-ddia-replication-lag r-dio-interceptors r-repository-pattern read
  practise build answer push
  ''',
  '''
  r-rendering-pipeline r-drift-queries r-build-runner read practise
  build answer push
  ''',
  '''
  r-ddia-transactions r-ddia-leader-conflicts r-package-layout read
  practise build answer push
  ''',
  '''
  r-render-objects r-render-box-source r-canvas read practise build
  answer push
  ''',
  '''
  r-platform-channels r-pigeon r-sensors-camerax read practise build
  answer push
  ''',
  '''
  r-python-basics r-messages-api r-react-pattern read practise build
  answer push
  ''',
  '''
  r-embeddings r-chunking r-vector-store read practise build answer push
  ''',
  '''
  r-decision-record r-go-router r-internal-testing read
  write-decision-record save-entry-offline upload-test-build
  ''',
  '''
  r-jwt-tokens r-ktor-auth r-azure-limits read build-sign-in
  build-endpoints deploy push
  ''',
  '''
  r-repository-pattern r-synckit-api r-workmanager read wire-synckit
  sync-offline-entry push
  ''',
  '''
  r-version-vectors r-lww-crdts read practise-version-vectors
  detect-conflict resolve-conflict push
  ''',
  '''
  r-camerax r-fused-location r-foreground-services read take-photo
  tag-place sync-background push
  ''',
  '''
  r-ktor-websockets r-heartbeats read practise-reconnecting
  broadcast-entry show-online push
  ''',
  '''
  r-devtools-profiling r-flutter-leaks r-circuit-breaker read
  paint-route fix-leaks harden-network push
  ''',
  '''
  r-app-signing r-store-listing r-privacy-policy read sign-build
  write-listing invite-testers push
  ''',
  '''
  r-design-discussion r-ddia-diagrams read draw-nomad offline-first
  real-time-sync listen-back
  ''',
  '''
  r-own-code choose-challenges bloc-from-scratch render-object
  sync-queue platform-channel
  ''',
  '''
  r-readmes r-story-shape read finish-readmes film-nomad tell-story
  look-back
  ''',
];
