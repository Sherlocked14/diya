import 'dart:io';

import 'package:diya/app/injection.dart';
import 'package:diya/features/record/domain/repositories/backup_exchange.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart';

import 'backup.dart';
import 'fake_network.dart';

/// Wires the app as `main` does, but with an empty database, no network, no
/// other apps, and nowhere to keep a downloaded plan or a backup, unless it is
/// given them.
Future<void> configureOffline({
  QueryExecutor Function() openDatabase = NativeDatabase.memory,
  AssetBundle? assets,
  FakeNetwork? network,
  Directory? cacheFolder,
  Directory? temporaryFolder,
  BackupExchange? exchange,
}) => configureDependencies(
  openDatabase: openDatabase,
  assets: assets,
  createDio: network?.createDio ?? () => throw const SocketException('offline'),
  cacheFolder: () async =>
      cacheFolder ?? (throw const FileSystemException('no folder')),
  temporaryFolder: () async =>
      temporaryFolder ?? (throw const FileSystemException('no folder')),
  createExchange: () => exchange ?? FakeBackupExchange(),
);
