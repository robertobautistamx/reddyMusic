import 'package:drift/drift.dart';

import 'tracks_table.dart';

@TableIndex(name: 'idx_playback_events_played_at', columns: {#playedAt})
@TableIndex(name: 'idx_playback_events_track', columns: {#trackId})
class PlaybackEvents extends Table {
  TextColumn get eventId => text()();

  TextColumn get trackId =>
      text().references(Tracks, #id, onDelete: KeyAction.cascade)();

  DateTimeColumn get playedAt => dateTime()();

  IntColumn get localHour => integer()();

  IntColumn get durationPlayedMs => integer()();

  BoolColumn get completed => boolean().withDefault(const Constant(true))();

  TextColumn get deviceId => text()();

  TextColumn get deviceType => text()();

  @override
  Set<Column<Object>> get primaryKey => {eventId};
}
