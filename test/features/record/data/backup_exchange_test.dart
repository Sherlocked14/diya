import 'dart:io';

// Flutter registers this by itself on a phone, but not in a test.
// ignore: depend_on_referenced_packages
import 'package:android_file_picker/android_file_picker.dart';
import 'package:diya/features/record/data/backup_exchange_impl.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Only what is asked of Android. No share sheet or picker opens in a test.
void main() {
  const sharing = MethodChannel('dev.fluttercommunity.plus/share');
  const picking = MethodChannel('miguelruivo.flutter.plugins.filepicker');
  const exchange = BackupExchangeImpl();
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  late List<MethodCall> calls;

  setUpAll(FilePickerAndroid.registerWith);

  void answer(MethodChannel channel, Object? Function() answer) {
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return answer();
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  }

  setUp(() => calls = []);

  test('shares the file as JSON under its own name', () async {
    answer(sharing, () => '');
    final file = File('/cache/backup/diya-backup-2027-01-06.json');
    await exchange.share(file);
    final arguments = calls.single.arguments as Map<Object?, Object?>;
    expect(arguments['paths'], [file.path]);
    expect(arguments['mimeTypes'], ['application/json']);
  });

  test('a share sheet that does not open throws', () async {
    answer(sharing, () => throw PlatformException(code: 'Share failed'));
    await expectLater(
      exchange.share(File('/cache/a.json')),
      throwsA(isA<PlatformException>()),
    );
  });

  test('picks one file of any type', () async {
    const path = '/cache/file_picker/1/diya-backup.json';
    answer(
      picking,
      () => [
        {'path': path, 'name': 'diya-backup.json', 'size': 3},
      ],
    );
    expect((await exchange.pick())?.path, path);
    final call = calls.single;
    expect(call.method, 'any');
    final arguments = call.arguments as Map<Object?, Object?>;
    expect(arguments['allowMultipleSelection'], isFalse);
    expect(arguments['allowedExtensions'], isNull);
  });

  test('picking nothing gives nothing', () async {
    answer(picking, () => null);
    expect(await exchange.pick(), isNull);
  });

  test('asks for the copies to be removed, and lives with a refusal', () async {
    answer(picking, () => true);
    await exchange.removePicked();
    expect(calls.single.method, 'clear');
    answer(picking, () => throw PlatformException(code: 'busy'));
    await exchange.removePicked();
  });
}
