import 'package:diya/features/record/domain/entities/backup.dart';
import 'package:flutter/widgets.dart';

/// Lets a page put a backup in place of everything, itself included.
class RestoreScope extends InheritedWidget {
  const new({
    required this.onRestore,
    required this.failure,
    required super.child,
    super.key,
  });

  final void Function(Backup backup) onRestore;

  /// Why the last backup is not there now. Null if it is, or if none was.
  final String? failure;

  static RestoreScope of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<RestoreScope>()!;

  @override
  bool updateShouldNotify(RestoreScope old) => false;
}
