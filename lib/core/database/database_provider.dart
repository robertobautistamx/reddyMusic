import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_database.dart';
import 'daos/custom_themes_dao.dart';
import 'daos/lyrics_dao.dart';
import 'daos/music_folders_dao.dart';
import 'daos/playback_events_dao.dart';
import 'daos/playlists_dao.dart';
import 'daos/search_history_dao.dart';
import 'daos/settings_dao.dart';
import 'daos/tracks_dao.dart';

/// Provider global que mantiene una única instancia de [AppDatabase]
/// durante todo el ciclo de vida de la aplicación.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase();
  ref.onDispose(database.close);
  return database;
});

final settingsDaoProvider = Provider<SettingsDao>(
  (ref) => ref.watch(appDatabaseProvider).settingsDao,
);

final musicFoldersDaoProvider = Provider<MusicFoldersDao>(
  (ref) => ref.watch(appDatabaseProvider).musicFoldersDao,
);

final tracksDaoProvider = Provider<TracksDao>(
  (ref) => ref.watch(appDatabaseProvider).tracksDao,
);

final playbackEventsDaoProvider = Provider<PlaybackEventsDao>(
  (ref) => ref.watch(appDatabaseProvider).playbackEventsDao,
);

final playlistsDaoProvider = Provider<PlaylistsDao>(
  (ref) => ref.watch(appDatabaseProvider).playlistsDao,
);

final searchHistoryDaoProvider = Provider<SearchHistoryDao>(
  (ref) => ref.watch(appDatabaseProvider).searchHistoryDao,
);

final lyricsDaoProvider = Provider<LyricsDao>(
  (ref) => ref.watch(appDatabaseProvider).lyricsDao,
);

final customThemesDaoProvider = Provider<CustomThemesDao>(
  (ref) => ref.watch(appDatabaseProvider).customThemesDao,
);

/// Provider asíncrono que entrega el identificador único (UUID) de este equipo.
final deviceIdProvider = FutureProvider<String>((ref) async {
  final settingsDao = ref.watch(settingsDaoProvider);
  return settingsDao.getOrCreateDeviceId();
});
