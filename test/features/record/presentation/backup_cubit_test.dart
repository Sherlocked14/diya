import 'dart:async';
import 'dart:io';

import 'package:diya/core/result/result.dart';
import 'package:diya/features/record/domain/entities/backup.dart';
import 'package:diya/features/record/presentation/cubits/backup_cubit.dart';
import 'package:diya/features/record/presentation/cubits/backup_state.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/backup.dart';

void main() {
  late FakeBackupRepository backups;
  late FakeBackupExchange exchange;
  late List<Backup> restored;
  final picked = File('/cache/file_picker/diya-backup.json');

  setUp(() {
    backups = FakeBackupRepository();
    exchange = FakeBackupExchange()..onPick = () async => picked;
    restored = [];
  });

  BackupCubit open({String? message}) {
    final cubit = BackupCubit(
      backups,
      exchange,
      onRestore: restored.add,
      message: message,
    );
    addTearDown(cubit.close);
    return cubit;
  }

  const idle = BackupIdle();

  group('exporting', () {
    test('shares the file that was made', () async {
      final cubit = open();
      final done = cubit.export();
      expect(cubit.state, const BackupWorking());
      await done;
      expect(cubit.state, idle);
      expect(exchange.shared.single.path, endsWith('2027-01-06.json'));
    });

    test('tells why no file was made, and shares nothing', () async {
      backups.onExport = () async => const Err('No room.');
      final cubit = open();
      await cubit.export();
      expect(cubit.state, const BackupIdle(message: 'No room.'));
      expect(exchange.shared, isEmpty);
    });

    test('tells when it cannot be shared', () async {
      exchange.onShare = () async => throw StateError('no sheet');
      final cubit = open();
      await cubit.export();
      expect(
        cubit.state,
        const BackupIdle(message: 'The backup could not be shared. Try again.'),
      );
    });

    test('forgets an old message as soon as it begins again', () async {
      final cubit = open(message: 'Old.');
      expect(cubit.state, const BackupIdle(message: 'Old.'));
      await cubit.export();
      expect(cubit.state, idle);
    });
  });

  group('choosing a backup', () {
    test('asks about what was found, and removes the copy', () async {
      final backup = backupOf();
      backups.onCheck = () async => Ok(backup);
      final cubit = open();
      final done = cubit.choose();
      expect(cubit.state, const BackupWorking());
      await done;
      expect(cubit.state, BackupAsking(backup));
      expect(backups.checks, [picked]);
      expect(exchange.cleanUps, 1);
      expect(restored, isEmpty);
    });

    test('the copy stays until it has been checked', () async {
      final answer = Completer<Result<Backup>>();
      backups.onCheck = () => answer.future;
      final done = open().choose();
      await pumpEventQueue();
      expect(exchange.cleanUps, 0);
      answer.complete(Ok(backupOf()));
      await done;
      expect(exchange.cleanUps, 1);
    });

    test('choosing none says nothing', () async {
      exchange.onPick = () async => null;
      final cubit = open();
      await cubit.choose();
      expect(cubit.state, idle);
      expect(backups.checks, isEmpty);
    });

    test('a refused file says why', () async {
      backups.onCheck = () async => const Err('Damaged.');
      final cubit = open();
      await cubit.choose();
      expect(cubit.state, const BackupIdle(message: 'Damaged.'));
      expect(exchange.cleanUps, 1);
    });

    test('a picker that does not open says so', () async {
      exchange.onPick = () async => throw StateError('no picker');
      final cubit = open();
      await cubit.choose();
      expect(
        cubit.state,
        const BackupIdle(
          message: 'That file could not be opened. Choose it again.',
        ),
      );
    });
  });

  group('the answer', () {
    test('no changes nothing', () async {
      final cubit = open();
      await cubit.choose();
      cubit
        ..cancel()
        ..restore();
      expect(cubit.state, idle);
      expect(restored, isEmpty);
    });

    test('yes restores what was checked, once', () async {
      final backup = backupOf();
      backups.onCheck = () async => Ok(backup);
      final cubit = open();
      await cubit.choose();
      cubit
        ..restore()
        ..restore();
      expect(restored, [same(backup)]);
      expect(cubit.state, const BackupWorking());
    });

    test('means nothing before the question', () {
      open()
        ..restore()
        ..cancel();
      expect(restored, isEmpty);
    });
  });

  group('one thing at a time', () {
    test('while a file is being made or shared', () async {
      final made = Completer<Result<File>>();
      final shared = Completer<void>();
      backups.onExport = () => made.future;
      exchange.onShare = () => shared.future;
      final cubit = open();
      final done = cubit.export();
      await Future.wait([cubit.export(), cubit.choose()]);
      made.complete(Ok(File('/cache/a.json')));
      await pumpEventQueue();
      expect(exchange.shared, hasLength(1));
      await Future.wait([cubit.export(), cubit.choose()]);
      shared.complete();
      await done;
      expect((backups.exports, exchange.picks), (1, 0));
    });

    test('while a file is being chosen, asked about or restored', () async {
      final choice = Completer<File?>();
      exchange.onPick = () => choice.future;
      final cubit = open();
      final done = cubit.choose();
      await Future.wait([cubit.export(), cubit.choose()]);
      choice.complete(picked);
      await done;
      await Future.wait([cubit.export(), cubit.choose()]);
      expect(cubit.state, isA<BackupAsking>());
      cubit.restore();
      await Future.wait([cubit.export(), cubit.choose()]);
      expect((backups.exports, exchange.picks), (0, 1));
    });
  });

  test('answers that come after the page has gone are dropped', () async {
    final choice = Completer<File?>();
    exchange.onPick = () => choice.future;
    final choosing = open();
    final chosen = choosing.choose();
    await choosing.close();
    choice.complete(picked);
    await chosen;
    expect(exchange.cleanUps, 1);

    final sheet = Completer<void>();
    exchange.onShare = () => sheet.future;
    final sharing = open();
    final shared = sharing.export();
    await pumpEventQueue();
    await sharing.close();
    sheet.complete();
    await shared;
  });
}
