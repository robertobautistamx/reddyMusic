import 'package:drift/drift.dart';

@TableIndex(name: 'idx_tracks_title', columns: {#title})
@TableIndex(name: 'idx_tracks_artist', columns: {#artist})
@TableIndex(name: 'idx_tracks_album', columns: {#album})
@TableIndex(name: 'idx_tracks_partial_hash', columns: {#partialHash})
class Tracks extends Table {
  TextColumn get id => text()();

  TextColumn get filePath => text().nullable().unique()();

  TextColumn get fileName => text()();

  IntColumn get fileSize => integer().withDefault(const Constant(0))();

  TextColumn get partialHash => text().nullable()();

  BoolColumn get isMissing => boolean().withDefault(const Constant(false))();

  TextColumn get title => text()();

  TextColumn get artist =>
      text().withDefault(const Constant('Artista desconocido'))();

  TextColumn get album =>
      text().withDefault(const Constant('Álbum desconocido'))();

  TextColumn get albumArtist => text().nullable()();

  TextColumn get genre => text().nullable()();

  IntColumn get trackNumber => integer().nullable()();

  IntColumn get discNumber => integer().nullable()();

  IntColumn get year => integer().nullable()();

  IntColumn get durationMs => integer().withDefault(const Constant(0))();

  IntColumn get bitrate => integer().nullable()();

  IntColumn get sampleRate => integer().nullable()();

  TextColumn get embeddedLyrics => text().nullable()();

  DateTimeColumn get fileModifiedAt => dateTime().nullable()();

  TextColumn get coverPath => text().nullable()();

  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();

  IntColumn get playCount => integer().withDefault(const Constant(0))();

  DateTimeColumn get addedAt => dateTime().withDefault(currentDateAndTime)();

  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
