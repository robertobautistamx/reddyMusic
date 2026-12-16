import 'package:drift/drift.dart';

class CustomThemes extends Table {
  TextColumn get id => text()();

  TextColumn get name => text()();

  TextColumn get configJson => text()();

  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
