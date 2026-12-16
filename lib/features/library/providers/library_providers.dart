import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../models/library_models.dart';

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

class LibrarySortOptionNotifier extends Notifier<TrackSortOption> {
  @override
  TrackSortOption build() => TrackSortOption.titleAsc;

  void setSort(TrackSortOption option) => state = option;
}

final librarySortOptionProvider =
    NotifierProvider<LibrarySortOptionNotifier, TrackSortOption>(
      LibrarySortOptionNotifier.new,
    );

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

final allActiveTracksProvider = StreamProvider<List<Track>>((ref) {
  return ref.watch(tracksDaoProvider).watchAllActiveTracks();
});

final librarySongsProvider = StreamProvider<List<Track>>((ref) {
  final dao = ref.watch(tracksDaoProvider);
  final query = ref.watch(librarySearchQueryProvider);
  final sort = ref.watch(librarySortOptionProvider);
  final ascending = ref.watch(librarySortAscendingProvider);
  return dao.watchLibraryTracks(query: query, sort: sort, ascending: ascending);
});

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

final allFavoritesTracksProvider = StreamProvider<List<Track>>((ref) {
  final dao = ref.watch(tracksDaoProvider);
  return dao.watchLibraryTracks(
    sort: TrackSortOption.titleAsc,
    favoritesOnly: true,
  );
});

final libraryRecentTracksProvider = StreamProvider<List<Track>>((ref) {
  final dao = ref.watch(tracksDaoProvider);
  final query = ref.watch(librarySearchQueryProvider);
  return dao.watchRecentTracks(query: query);
});

final libraryMostPlayedProvider = StreamProvider<List<Track>>((ref) {
  return ref.watch(tracksDaoProvider).watchMostPlayedTracks(limit: 50);
});

final libraryNeverPlayedProvider = StreamProvider<List<Track>>((ref) {
  return ref.watch(tracksDaoProvider).watchNeverPlayedTracks();
});

final libraryRecentlyPlayedProvider = StreamProvider.autoDispose<List<Track>>((
  ref,
) {
  return ref.watch(tracksDaoProvider).watchRecentlyPlayedTracks(limit: 30);
});

final libraryPlayedThisWeekProvider = StreamProvider.autoDispose<List<Track>>((
  ref,
) {
  return ref.watch(tracksDaoProvider).watchPlayedInLastDays(7);
});

final libraryForgottenTracksProvider = StreamProvider.autoDispose<List<Track>>((
  ref,
) {
  return ref.watch(tracksDaoProvider).watchForgottenTracks();
});

final libraryAlbumsProvider = StreamProvider<List<AlbumSummary>>((ref) {
  final dao = ref.watch(tracksDaoProvider);
  final query = ref.watch(librarySearchQueryProvider);
  return dao.watchAlbums(query: query);
});

final libraryArtistsProvider = StreamProvider<List<ArtistSummary>>((ref) {
  final dao = ref.watch(tracksDaoProvider);
  final query = ref.watch(librarySearchQueryProvider);
  return dao.watchArtists(query: query);
});

final libraryGenresProvider = StreamProvider.autoDispose<List<GenreSummary>>((
  ref,
) {
  final dao = ref.watch(tracksDaoProvider);
  final query = ref.watch(librarySearchQueryProvider);
  return dao.watchGenres(query: query);
});

final libraryFoldersProvider = StreamProvider<List<FolderSummary>>((ref) {
  final dao = ref.watch(tracksDaoProvider);
  final query = ref.watch(librarySearchQueryProvider);
  return dao.watchTrackFolders(query: query);
});

final albumTracksProvider = StreamProvider.autoDispose
    .family<List<Track>, String>((ref, albumName) {
      return ref.watch(tracksDaoProvider).watchTracksByAlbum(albumName);
    });

final artistTracksProvider = StreamProvider.autoDispose
    .family<List<Track>, String>((ref, artistName) {
      return ref.watch(tracksDaoProvider).watchTracksByArtist(artistName);
    });

final genreTracksProvider = StreamProvider.autoDispose
    .family<List<Track>, String>((ref, genreName) {
      return ref.watch(tracksDaoProvider).watchTracksByGenre(genreName);
    });

final folderTracksProvider = StreamProvider.autoDispose
    .family<List<Track>, String>((ref, folderPath) {
      return ref.watch(tracksDaoProvider).watchTracksByFolder(folderPath);
    });
