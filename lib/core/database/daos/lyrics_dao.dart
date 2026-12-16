import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables/track_lyrics_table.dart';

part 'lyrics_dao.g.dart';

@DriftAccessor(tables: [TrackLyrics])
class LyricsDao extends DatabaseAccessor<AppDatabase> with _$LyricsDaoMixin {
  LyricsDao(super.db);

  Stream<TrackLyric?> watchForTrack(String trackId) {
    return (select(
      trackLyrics,
    )..where((t) => t.trackId.equals(trackId))).watchSingleOrNull();
  }

  Future<TrackLyric?> getForTrack(String trackId) {
    return (select(
      trackLyrics,
    )..where((t) => t.trackId.equals(trackId))).getSingleOrNull();
  }

  Future<void> saveLyrics({
    required String trackId,
    required String content,
    required bool isSynced,
    int offsetMs = 0,
  }) async {
    await into(trackLyrics).insertOnConflictUpdate(
      TrackLyricsCompanion(
        trackId: Value(trackId),
        content: Value(content),
        isSynced: Value(isSynced),
        offsetMs: Value(offsetMs),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> updateOffset(String trackId, int offsetMs) async {
    await (update(trackLyrics)..where((t) => t.trackId.equals(trackId))).write(
      TrackLyricsCompanion(
        offsetMs: Value(offsetMs),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> deleteForTrack(String trackId) async {
    await (delete(trackLyrics)..where((t) => t.trackId.equals(trackId))).go();
  }
}
