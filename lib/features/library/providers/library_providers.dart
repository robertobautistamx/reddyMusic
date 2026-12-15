import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../models/library_models.dart';

/// Estado del texto del buscador instantáneo dentro de la Biblioteca.
class LibrarySearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  void setQuery(String value) => state = value;

  void clear() => state = '';
}

final librarySearchQueryProvider =
    NotifierProvider<LibrarySearchQueryNotifier, String>(
      LibrarySearchQueryNotifier.new,
    );

/// Estado de la opción de ordenamiento activa (9 criterios).
class LibrarySortOptionNotifier extends Notifier<TrackSortOption> {
  @override
  TrackSortOption build() => TrackSortOption.titleAsc;

  void setSort(TrackSortOption option) => state = option;
}

final librarySortOptionProvider =
    NotifierProvider<LibrarySortOptionNotifier, TrackSortOption>(
      LibrarySortOptionNotifier.new,
    );

/// Dirección de ordenamiento ascendente o descendente.
class LibrarySortAscendingNotifier extends Notifier<bool> {
  @override
  bool build() => true;

  void toggle() => state = !state;
  void setAscending(bool value) => state = value;
}

final librarySortAscendingProvider =
    NotifierProvider<LibrarySortAscendingNotifier, bool>(
      LibrarySortAscendingNotifier.new,
    );

/// Stream reactivo de todas las canciones activas (sin filtro) para búsqueda inteligente e inicio.
final allActiveTracksProvider = StreamProvider<List<Track>>((ref) {
  return ref.watch(tracksDaoProvider).watchAllActiveTracks();
});

/// Stream reactivo de todas las canciones disponibles según búsqueda, orden y dirección.
final librarySongsProvider = StreamProvider<List<Track>>((ref) {
  final dao = ref.watch(tracksDaoProvider);
  final query = ref.watch(librarySearchQueryProvider);
  final sort = ref.watch(librarySortOptionProvider);
  final ascending = ref.watch(librarySortAscendingProvider);
  return dao.watchLibraryTracks(query: query, sort: sort, ascending: ascending);
});

/// Stream reactivo de canciones marcadas como favoritas.
final libraryFavoritesProvider = StreamProvider.autoDispose<List<Track>>((ref) {
  final dao = ref.watch(tracksDaoProvider);
  final query = ref.watch(librarySearchQueryProvider);
  final sort = ref.watch(librarySortOptionProvider);
  final ascending = ref.watch(librarySortAscendingProvider);
  return dao.watchLibraryTracks(
    query: query,
    sort: sort,
    ascending: ascending,
    favoritesOnly: true,
  );
});

/// Stream reactivo de favoritos sin filtro de búsqueda (para Inicio y pestaña Favoritos).
final allFavoritesTracksProvider = StreamProvider<List<Track>>((ref) {
  final dao = ref.watch(tracksDaoProvider);
  return dao.watchLibraryTracks(
    sort: TrackSortOption.titleAsc,
    favoritesOnly: true,
  );
});

/// Stream reactivo de las canciones agregadas más recientemente.
final libraryRecentTracksProvider = StreamProvider<List<Track>>((ref) {
  final dao = ref.watch(tracksDaoProvider);
  final query = ref.watch(librarySearchQueryProvider);
  return dao.watchRecentTracks(query: query);
});

/// Stream reactivo de canciones más escuchadas.
final libraryMostPlayedProvider = StreamProvider<List<Track>>((ref) {
  return ref.watch(tracksDaoProvider).watchMostPlayedTracks(limit: 50);
});

/// Stream reactivo de canciones nunca reproducidas.
final libraryNeverPlayedProvider = StreamProvider<List<Track>>((ref) {
  return ref.watch(tracksDaoProvider).watchNeverPlayedTracks();
});

/// Stream reactivo de canciones reproducidas recientemente.
final libraryRecentlyPlayedProvider = StreamProvider.autoDispose<List<Track>>((
  ref,
) {
  return ref.watch(tracksDaoProvider).watchRecentlyPlayedTracks(limit: 30);
});

/// Stream reactivo de canciones reproducidas en los últimos 7 días.
final libraryPlayedThisWeekProvider = StreamProvider.autoDispose<List<Track>>((
  ref,
) {
  return ref.watch(tracksDaoProvider).watchPlayedInLastDays(7);
});

/// Stream reactivo de canciones que hace >30 días no se escuchan.
final libraryForgottenTracksProvider = StreamProvider.autoDispose<List<Track>>((
  ref,
) {
  return ref.watch(tracksDaoProvider).watchForgottenTracks();
});

/// Stream reactivo de álbumes agrupados por SQLite.
final libraryAlbumsProvider = StreamProvider<List<AlbumSummary>>((ref) {
  final dao = ref.watch(tracksDaoProvider);
  final query = ref.watch(librarySearchQueryProvider);
  return dao.watchAlbums(query: query);
});

/// Stream reactivo de artistas agrupados por SQLite.
final libraryArtistsProvider = StreamProvider<List<ArtistSummary>>((ref) {
  final dao = ref.watch(tracksDaoProvider);
  final query = ref.watch(librarySearchQueryProvider);
  return dao.watchArtists(query: query);
});

/// Stream reactivo de géneros agrupados por SQLite.
final libraryGenresProvider = StreamProvider.autoDispose<List<GenreSummary>>((
  ref,
) {
  final dao = ref.watch(tracksDaoProvider);
  final query = ref.watch(librarySearchQueryProvider);
  return dao.watchGenres(query: query);
});

/// Stream reactivo de carpetas físicas con música.
final libraryFoldersProvider = StreamProvider<List<FolderSummary>>((ref) {
  final dao = ref.watch(tracksDaoProvider);
  final query = ref.watch(librarySearchQueryProvider);
  return dao.watchTrackFolders(query: query);
});

/// Stream reactivo de las canciones pertenecientes a un álbum específico.
final albumTracksProvider = StreamProvider.autoDispose
    .family<List<Track>, String>((ref, albumName) {
      return ref.watch(tracksDaoProvider).watchTracksByAlbum(albumName);
    });

/// Stream reactivo de las canciones pertenecientes a un artista específico.
final artistTracksProvider = StreamProvider.autoDispose
    .family<List<Track>, String>((ref, artistName) {
      return ref.watch(tracksDaoProvider).watchTracksByArtist(artistName);
    });

/// Stream reactivo de las canciones pertenecientes a un género específico.
final genreTracksProvider = StreamProvider.autoDispose
    .family<List<Track>, String>((ref, genreName) {
      return ref.watch(tracksDaoProvider).watchTracksByGenre(genreName);
    });

/// Stream reactivo de las canciones ubicadas en una carpeta específica.
final folderTracksProvider = StreamProvider.autoDispose
    .family<List<Track>, String>((ref, folderPath) {
      return ref.watch(tracksDaoProvider).watchTracksByFolder(folderPath);
    });
