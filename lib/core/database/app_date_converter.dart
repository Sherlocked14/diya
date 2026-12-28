import 'package:diya/core/time/app_date.dart';
import 'package:drift/drift.dart';

class AppDateConverter extends TypeConverter<AppDate, String> {
  const new();

  @override
  AppDate fromSql(String fromDb) => AppDate.parse(fromDb);

  @override
  String toSql(AppDate value) => value.iso;
}
