// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'playback_events_dao.dart';

// ignore_for_file: type=lint
mixin _$PlaybackEventsDaoMixin on DatabaseAccessor<AppDatabase> {
  $TracksTable get tracks => attachedDatabase.tracks;
  $PlaybackEventsTable get playbackEvents => attachedDatabase.playbackEvents;
  PlaybackEventsDaoManager get managers => PlaybackEventsDaoManager(this);
}

class PlaybackEventsDaoManager {
  final _$PlaybackEventsDaoMixin _db;
  PlaybackEventsDaoManager(this._db);
  $$TracksTableTableManager get tracks =>
      $$TracksTableTableManager(_db.attachedDatabase, _db.tracks);
  $$PlaybackEventsTableTableManager get playbackEvents =>
      $$PlaybackEventsTableTableManager(
        _db.attachedDatabase,
        _db.playbackEvents,
      );
}
