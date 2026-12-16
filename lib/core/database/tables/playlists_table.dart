import 'package:drift/drift.dart';

import 'tracks_table.dart';

class Playlists extends Table {
  TextColumn get id => text()();

  TextColumn get name => text()();

  TextColumn get description => text().withDefault(const Constant(''))();

  TextColumn get customCoverPath => text().nullable()();

  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@TableIndex(
  name: 'idx_playlist_tracks_order',
  columns: {#playlistId, #position},
)
class PlaylistTracks extends Table {
  IntColumn get id => integer().autoIncrement()();

  TextColumn get playlistId =>
      text().references(Playlists, #id, onDelete: KeyAction.cascade)();

  TextColumn get trackId =>
      text().references(Tracks, #id, onDelete: KeyAction.cascade)();

  IntColumn get position => integer()();

  DateTimeColumn get addedAt => dateTime().withDefault(currentDateAndTime)();
}
