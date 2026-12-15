import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';

import 'daos/custom_themes_dao.dart';
import 'daos/lyrics_dao.dart';
import 'daos/music_folders_dao.dart';
import 'daos/playback_events_dao.dart';
import 'daos/playlists_dao.dart';
import 'daos/search_history_dao.dart';
import 'daos/settings_dao.dart';
import 'daos/tracks_dao.dart';
import 'tables/app_settings_table.dart';
import 'tables/custom_themes_table.dart';
import 'tables/excluded_folders_table.dart';
import 'tables/music_folders_table.dart';
import 'tables/playback_events_table.dart';
import 'tables/playlists_table.dart';
import 'tables/search_history_table.dart';
import 'tables/track_lyrics_table.dart';
import 'tables/tracks_table.dart';

part 'app_database.g.dart';

/// Base de datos SQLite principal de Reddy Music gestionada con Drift.
///
/// En ejecución normal utiliza `drift_flutter` (SQLite en Isolate).
/// En pruebas unitarias permite inyectar un [QueryExecutor] en memoria.
@DriftDatabase(
  tables: [
    MusicFolders,
    ExcludedFolders,
    Tracks,
    Playlists,
    PlaylistTracks,
    PlaybackEvents,
    AppSettings,
    SearchHistory,
    TrackLyrics,
    CustomThemes,
  ],
  daos: [
    SettingsDao,
    MusicFoldersDao,
    TracksDao,
    PlaybackEventsDao,
    PlaylistsDao,
    SearchHistoryDao,
    LyricsDao,
    CustomThemesDao,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? _openDefaultConnection());

  /// Versión del esquema SQLite.
  /// v1 -> v2 agrega columnas técnicas en Tracks/Playlists y tablas de
  /// historial de búsqueda, carpetas excluidas, letras y temas personalizados
  /// preservando todos los datos existentes del usuario.
  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) async {
      await m.createAll();
    },
    onUpgrade: (Migrator m, int from, int to) async {
      if (from < 2) {
        await m.addColumn(tracks, tracks.bitrate);
        await m.addColumn(tracks, tracks.sampleRate);
        await m.addColumn(tracks, tracks.embeddedLyrics);
        await m.addColumn(tracks, tracks.fileModifiedAt);
        await m.addColumn(playlists, playlists.customCoverPath);
        await m.createTable(excludedFolders);
        await m.createTable(searchHistory);
        await m.createTable(trackLyrics);
        await m.createTable(customThemes);
      }
    },
    beforeOpen: (OpeningDetails details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  static QueryExecutor _openDefaultConnection() {
    return driftDatabase(
      name: 'reddy_music',
      native: const DriftNativeOptions(
        databaseDirectory: getApplicationSupportDirectory,
      ),
    );
  }
}
