import 'package:drift/drift.dart';

import 'tracks_table.dart';

class TrackLyrics extends Table {
  TextColumn get trackId =>
      text().references(Tracks, #id, onDelete: KeyAction.cascade)();

  TextColumn get content => text()();

  BoolColumn get isSynced => boolean().withDefault(const Constant(false))();

  IntColumn get offsetMs => integer().withDefault(const Constant(0))();

  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {trackId};
}
