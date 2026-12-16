import 'package:drift/drift.dart';

class MusicFolders extends Table {
  IntColumn get id => integer().autoIncrement()();

  TextColumn get path => text().unique()();

  DateTimeColumn get addedAt => dateTime().withDefault(currentDateAndTime)();

  DateTimeColumn get lastScannedAt => dateTime().nullable()();
}
