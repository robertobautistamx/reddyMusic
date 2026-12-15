// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'lyrics_dao.dart';

// ignore_for_file: type=lint
mixin _$LyricsDaoMixin on DatabaseAccessor<AppDatabase> {
  $TracksTable get tracks => attachedDatabase.tracks;
  $TrackLyricsTable get trackLyrics => attachedDatabase.trackLyrics;
  LyricsDaoManager get managers => LyricsDaoManager(this);
}

class LyricsDaoManager {
  final _$LyricsDaoMixin _db;
  LyricsDaoManager(this._db);
  $$TracksTableTableManager get tracks =>
      $$TracksTableTableManager(_db.attachedDatabase, _db.tracks);
  $$TrackLyricsTableTableManager get trackLyrics =>
      $$TrackLyricsTableTableManager(_db.attachedDatabase, _db.trackLyrics);
}
