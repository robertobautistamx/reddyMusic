import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/player_provider.dart';
import '../../core/database/app_database.dart';
import '../../core/database/database_provider.dart';
import '../../shared/widgets/track_cover.dart';
import '../library/models/library_models.dart';
import '../library/providers/library_providers.dart';
import '../library/screens/album_detail_screen.dart';
import '../library/screens/artist_detail_screen.dart';
import '../library/screens/folder_detail_screen.dart';
import '../library/widgets/track_list_tile.dart';
import '../personalization/providers/personalization_provider.dart';
import '../playlists/models/playlist_models.dart';
import '../playlists/providers/playlists_providers.dart';
import '../playlists/screens/playlist_detail_screen.dart';
import 'services/smart_search_engine.dart';

final _recentSearchHistoryProvider =
    StreamProvider.autoDispose<List<SearchHistoryData>>((ref) {
      return ref.watch(searchHistoryDaoProvider).watchRecent(limit: 12);
    });

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({
    super.key,
    required this.onNavigateLibraryTab,
    required this.onNavigateFavorites,
    required this.onOpenSettings,
  });

  final ValueChanged<int> onNavigateLibraryTab;
  final VoidCallback onNavigateFavorites;
  final VoidCallback onOpenSettings;

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final TextEditingController _controller = TextEditingController();
  Timer? _debounce;
  String _query = '';
  SearchResultFilter _filter = SearchResultFilter.all;
  SmartSearchResults _results = const SmartSearchResults();
  bool _searching = false;
  int _searchGeneration = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    setState(() => _query = value);
    _debounce?.cancel();
    if (value.trim().isEmpty) {
      setState(() {
        _results = const SmartSearchResults();
        _searching = false;
      });
      return;
    }

    _debounce = Timer(const Duration(milliseconds: 110), () {
      _runSmartSearch(value);
    });
  }

  Future<void> _runSmartSearch(String rawQuery) async {
    final allTracks =
        ref.read(allActiveTracksProvider).asData?.value ?? const <Track>[];
    final allArtists =
        ref.read(libraryArtistsProvider).asData?.value ??
        const <ArtistSummary>[];
    final allAlbums =
        ref.read(libraryAlbumsProvider).asData?.value ?? const <AlbumSummary>[];
    final allFolders =
        ref.read(libraryFoldersProvider).asData?.value ??
        const <FolderSummary>[];
    final allPlaylists =
        ref.read(playlistsSummaryProvider).asData?.value ??
        const <PlaylistSummary>[];

    final gen = ++_searchGeneration;
    setState(() => _searching = true);

    final results = await SmartSearchEngine.search(
      rawQuery: rawQuery,
      allTracks: allTracks,
      allArtists: allArtists,
      allAlbums: allAlbums,
      allFolders: allFolders,
      allPlaylists: allPlaylists,
    );
    if (!mounted || gen != _searchGeneration) return;
    setState(() {
      _results = results;
      _searching = false;
    });
  }

  Future<void> _submitQuery(String raw) async {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return;
    await ref.read(searchHistoryDaoProvider).recordQuery(trimmed);
    await _runSmartSearch(trimmed);
  }

  void _applySuggestion(String text) {
    _controller.text = text;
    _controller.selection = TextSelection.fromPosition(
      TextPosition(offset: text.length),
    );
    setState(() => _query = text);
    _submitQuery(text);
  }

  void _clear() {
    _debounce?.cancel();
    _controller.clear();
    setState(() {
      _query = '';
      _results = const SmartSearchResults();
      _searching = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final strings = ref.watch(appStringsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(strings.navSearch),
        actions: [
          IconButton(
            tooltip: strings.settings,
            icon: const Icon(Icons.settings_outlined),
            onPressed: widget.onOpenSettings,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: TextField(
              controller: _controller,
              onChanged: _onQueryChanged,
              onSubmitted: _submitQuery,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: strings.searchHint,
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        tooltip: strings.tr('Limpiar búsqueda', 'Clear search'),
                        icon: const Icon(Icons.close_rounded),
                        onPressed: _clear,
                      )
                    : null,
                filled: true,
                fillColor: cs.surfaceContainerHigh,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: _query.trim().isEmpty
                ? _buildExploreState(context)
                : _buildResultsState(context),
          ),
        ],
      ),
    );
  }

  Widget _buildExploreState(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final strings = ref.watch(appStringsProvider);
    final historyAsync = ref.watch(_recentSearchHistoryProvider);
    final artistsAsync = ref.watch(libraryArtistsProvider);
    final recentPlayedAsync = ref.watch(libraryRecentlyPlayedProvider);

    final categories = <({String label, IconData icon, VoidCallback onTap})>[
      (
        label: strings.tr('Canciones', 'Songs'),
        icon: Icons.music_note_rounded,
        onTap: () => widget.onNavigateLibraryTab(0),
      ),
      (
        label: strings.tr('Artistas', 'Artists'),
        icon: Icons.person_rounded,
        onTap: () => widget.onNavigateLibraryTab(1),
      ),
      (
        label: strings.tr('Álbumes', 'Albums'),
        icon: Icons.album_rounded,
        onTap: () => widget.onNavigateLibraryTab(2),
      ),
      (
        label: strings.tr('Géneros', 'Genres'),
        icon: Icons.category_rounded,
        onTap: () => widget.onNavigateLibraryTab(3),
      ),
      (
        label: strings.tr('Carpetas', 'Folders'),
        icon: Icons.folder_rounded,
        onTap: () => widget.onNavigateLibraryTab(4),
      ),
      (
        label: strings.tr('Playlists', 'Playlists'),
        icon: Icons.queue_music_rounded,
        onTap: () => widget.onNavigateLibraryTab(5),
      ),
      (
        label: strings.tr('Favoritos', 'Favorites'),
        icon: Icons.favorite_rounded,
        onTap: widget.onNavigateFavorites,
      ),
    ];

    final history = historyAsync.asData?.value ?? const [];
    final artists = artistsAsync.asData?.value ?? const [];
    final recentlyPlayed = recentPlayedAsync.asData?.value ?? const [];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        if (history.isNotEmpty) ...[
          Row(
            children: [
              Text(
                strings.tr('Búsquedas recientes', 'Recent searches'),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              TextButton(
                onPressed: () => ref.read(searchHistoryDaoProvider).clearAll(),
                child: Text(strings.tr('Borrar todo', 'Clear all')),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final entry in history)
                InputChip(
                  avatar: const Icon(Icons.history_rounded, size: 16),
                  label: Text(entry.query),
                  onPressed: () => _applySuggestion(entry.query),
                  onDeleted: () =>
                      ref.read(searchHistoryDaoProvider).deleteById(entry.id),
                ),
            ],
          ),
          const SizedBox(height: 18),
        ],
        Text(
          strings.tr('Explorar por categoría', 'Browse by category'),
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: categories.length,
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 190,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 2.6,
          ),
          itemBuilder: (context, index) {
            final item = categories[index];
            return InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: item.onTap,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: cs.outlineVariant.withAlpha(75)),
                ),
                child: Row(
                  children: [
                    Icon(item.icon, size: 20, color: cs.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        if (artists.isNotEmpty) ...[
          const SizedBox(height: 22),
          Text(
            strings.tr('Artistas frecuentes', 'Frequent artists'),
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: artists.length.clamp(0, 10),
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final artist = artists[index];
                return ActionChip(
                  avatar: const Icon(Icons.person_outline_rounded, size: 16),
                  label: Text(artist.artist),
                  onPressed: () => _applySuggestion(artist.artist),
                );
              },
            ),
          ),
        ],
        if (recentlyPlayed.isNotEmpty) ...[
          const SizedBox(height: 22),
          Text(
            strings.tr('Reproducidas recientemente', 'Recently played'),
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          for (var i = 0; i < recentlyPlayed.length.clamp(0, 6); i++)
            TrackListTile(
              track: recentlyPlayed[i],
              queueContext: recentlyPlayed,
              indexInQueue: i,
              compactDensity: true,
            ),
        ],
      ],
    );
  }

  Widget _buildResultsState(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final strings = ref.watch(appStringsProvider);
    final allArtists =
        ref.watch(libraryArtistsProvider).asData?.value ?? const [];

    return Column(
      children: [
        SizedBox(
          height: 44,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: SearchResultFilter.values.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final f = SearchResultFilter.values[index];
              return ChoiceChip(
                label: Text(strings.translate(f.label)),
                selected: f == _filter,
                onSelected: (_) => setState(() => _filter = f),
              );
            },
          ),
        ),
        if (_searching)
          const LinearProgressIndicator(minHeight: 2)
        else
          const SizedBox(height: 2),
        Expanded(
          child: _results.isEmpty && !_searching
              ? _buildEmptySearchState(context, allArtists)
              : ListView(
                  padding: const EdgeInsets.only(bottom: 24),
                  children: [
                    if ((_filter == SearchResultFilter.all ||
                            _filter == SearchResultFilter.songs) &&
                        _results.tracks.isNotEmpty) ...[
                      _ResultSectionTitle(
                        '${strings.tr('Canciones', 'Songs')} (${_results.tracks.length})',
                      ),
                      for (
                        var i = 0;
                        i <
                            (_filter == SearchResultFilter.all
                                ? _results.tracks.length.clamp(0, 12)
                                : _results.tracks.length);
                        i++
                      )
                        TrackListTile(
                          track: _results.tracks[i],
                          queueContext: _results.tracks,
                          indexInQueue: i,
                          onTap: () {
                            ref
                                .read(searchHistoryDaoProvider)
                                .recordQuery(_query);
                            ref
                                .read(audioHandlerProvider)
                                .playQueue(_results.tracks, initialIndex: i);
                          },
                        ),
                    ],
                    if ((_filter == SearchResultFilter.all ||
                            _filter == SearchResultFilter.artists) &&
                        _results.artists.isNotEmpty) ...[
                      _ResultSectionTitle(
                        '${strings.tr('Artistas', 'Artists')} (${_results.artists.length})',
                      ),
                      for (final artist in _results.artists.take(
                        _filter == SearchResultFilter.all ? 5 : 40,
                      ))
                        ListTile(
                          leading: CircleAvatar(
                            backgroundColor: cs.surfaceContainerHigh,
                            child: Icon(
                              Icons.person_rounded,
                              color: cs.primary,
                            ),
                          ),
                          title: Text(artist.artist),
                          subtitle: Text(
                            '${artist.trackCount} ${strings.tr('canciones', 'songs')} · ${artist.albumCount} ${strings.tr('álbumes', 'albums')}',
                          ),
                          onTap: () {
                            ref
                                .read(searchHistoryDaoProvider)
                                .recordQuery(_query);
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    ArtistDetailScreen(artist: artist),
                              ),
                            );
                          },
                        ),
                    ],
                    if ((_filter == SearchResultFilter.all ||
                            _filter == SearchResultFilter.albums) &&
                        _results.albums.isNotEmpty) ...[
                      _ResultSectionTitle(
                        '${strings.tr('Álbumes', 'Albums')} (${_results.albums.length})',
                      ),
                      for (final album in _results.albums.take(
                        _filter == SearchResultFilter.all ? 5 : 40,
                      ))
                        ListTile(
                          leading: TrackCover(
                            coverPath: album.coverPath,
                            size: 46,
                            borderRadius: 8,
                          ),
                          title: Text(album.album),
                          subtitle: Text(
                            '${album.artist} · ${album.trackCount} ${strings.tr('pistas', 'tracks')}',
                          ),
                          onTap: () {
                            ref
                                .read(searchHistoryDaoProvider)
                                .recordQuery(_query);
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => AlbumDetailScreen(album: album),
                              ),
                            );
                          },
                        ),
                    ],
                    if ((_filter == SearchResultFilter.all ||
                            _filter == SearchResultFilter.folders) &&
                        _results.folders.isNotEmpty) ...[
                      _ResultSectionTitle(
                        '${strings.tr('Carpetas', 'Folders')} (${_results.folders.length})',
                      ),
                      for (final folder in _results.folders.take(
                        _filter == SearchResultFilter.all ? 5 : 40,
                      ))
                        ListTile(
                          leading: Icon(
                            Icons.folder_rounded,
                            color: cs.primary,
                          ),
                          title: Text(folder.folderName),
                          subtitle: Text(
                            '${folder.trackCount} ${strings.tr('pistas', 'tracks')} · ${folder.folderPath}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    FolderDetailScreen(folder: folder),
                              ),
                            );
                          },
                        ),
                    ],
                    if ((_filter == SearchResultFilter.all ||
                            _filter == SearchResultFilter.playlists) &&
                        _results.playlists.isNotEmpty) ...[
                      _ResultSectionTitle(
                        '${strings.tr('Playlists', 'Playlists')} (${_results.playlists.length})',
                      ),
                      for (final pl in _results.playlists)
                        ListTile(
                          leading: TrackCover(
                            coverPath: pl.coverPath,
                            size: 46,
                            borderRadius: 8,
                          ),
                          title: Text(pl.playlist.name),
                          subtitle: Text(
                            '${pl.trackCount} ${strings.tr('canciones', 'songs')}',
                          ),
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => PlaylistDetailScreen(
                                  playlistId: pl.playlist.id,
                                ),
                              ),
                            );
                          },
                        ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildEmptySearchState(
    BuildContext context,
    List<ArtistSummary> suggestedArtists,
  ) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final strings = ref.watch(appStringsProvider);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.search_off_rounded,
                size: 48,
                color: cs.onSurfaceVariant,
              ),
              const SizedBox(height: 12),
              Text(
                strings.tr(
                  'No encontramos esa canción.',
                  'We could not find that song.',
                ),
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                strings.tr(
                  'Intenta buscar por el nombre del artista o álbum.',
                  'Try searching by artist or album name.',
                ),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
              ),
              if (suggestedArtists.isNotEmpty) ...[
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final a in suggestedArtists.take(4))
                      ActionChip(
                        label: Text(a.artist),
                        onPressed: () => _applySuggestion(a.artist),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ResultSectionTitle extends StatelessWidget {
  const _ResultSectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.w700,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}
