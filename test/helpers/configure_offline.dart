import 'dart:io';

import 'package:diya/app/injection.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart';

import 'fake_network.dart';

/// Wires the app as `main` does, but with an empty database, no network and
/// nowhere to keep a downloaded plan, unless it is given them.
Future<void> configureOffline({
  QueryExecutor Function() openDatabase = NativeDatabase.memory,
  AssetBundle? assets,
  FakeNetwork? network,
  Directory? cacheFolder,
}) => configureDependencies(
  openDatabase: openDatabase,
  assets: assets,
  createDio: network?.createDio ?? () => throw const SocketException('offline'),
  cacheFolder: () async =>
      cacheFolder ?? (throw const FileSystemException('no folder')),
);
