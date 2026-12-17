import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../core/database/database_provider.dart';
import '../../shared/widgets/track_cover.dart';
import '../../shared/widgets/track_info_sheet.dart';
import '../personalization/models/personalization_models.dart';
import '../personalization/providers/personalization_provider.dart';
import '../playlists/playlists_screen.dart';
import 'models/library_models.dart';
import 'providers/library_providers.dart';
import 'screens/album_detail_screen.dart';
import 'screens/artist_detail_screen.dart';
import 'screens/folder_detail_screen.dart';
import 'screens/genre_detail_screen.dart';
import 'widgets/adaptive_tracks_view.dart';
import 'widgets/albums_grid.dart';
import 'widgets/artists_list.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({
    super.key,
    required this.onOpenSettings,
    this.onOpenPersonalization,
    this.initialTabIndex = 0,
  });

  final VoidCallback onOpenSettings;
  final VoidCallback? onOpenPersonalization;
  final int initialTabIndex;

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 9,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 8),
    );
    _searchController = TextEditingController();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _clearSearch() {
    _searchController.clear();
    ref.read(librarySearchQueryProvider.notifier).clear();
  }

  Future<void> _showDuplicatesDialog() async {
    final groups = await ref.read(tracksDaoProvider).findPotentialDuplicates();
    if (!mounted) return;
    final strings = ref.read(appStringsProvider);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.6,
          maxChildSize: 0.9,
          builder: (_, scrollController) {
            if (groups.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    strings.tr(
                      'No se detectaron canciones duplicadas en tu biblioteca.',
                      'No duplicate songs were detected in your library.',
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }
            return ListView.builder(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              itemCount: groups.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      strings.tr(
                        'Posibles duplicados (${groups.length} grupos)\n'
                            'Nada se elimina automáticamente; toca una pista para inspeccionar su ruta.',
                        'Potential duplicates (${groups.length} groups)\n'
                            'Nothing is deleted automatically; tap a track to inspect its path.',
                      ),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  );
                }
                final group = groups[index - 1];
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final t in group)
                        ListTile(
                          dense: true,
                          leading: TrackCover(
                            coverPath: t.coverPath,
                            size: 38,
                            borderRadius: 6,
                          ),
                          title: Text(
                            t.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            t.filePath ?? t.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          onTap: () => showTrackInfoSheet(ctx, t),
                        ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final strings = ref.watch(appStringsProvider);
    final currentQuery = ref.watch(librarySearchQueryProvider);
    final currentSort = ref.watch(librarySortOptionProvider);
    final ascending = ref.watch(librarySortAscendingProvider);
    final personalization = ref.watch(activePersonalizationProvider);
    final songsView = personalization.viewForSection(LibrarySectionKey.songs);

    return Scaffold(
      appBar: AppBar(
        title: Text(strings.navLibrary),
        actions: [
          IconButton(
            tooltip: songsView.style.isGridLike
                ? strings.tr('Cambiar a vista de lista', 'Switch to list view')
                : strings.tr('Cambiar a cuadrícula', 'Switch to grid view'),
            icon: Icon(
              songsView.style.isGridLike
                  ? Icons.view_list_rounded
                  : Icons.grid_view_rounded,
            ),
            onPressed: () => ref
                .read(personalizationProvider.notifier)
                .toggleSectionListGrid(LibrarySectionKey.songs),
          ),
          IconButton(
            tooltip: ascending
                ? strings.tr('Orden ascendente', 'Ascending order')
                : strings.tr('Orden descendente', 'Descending order'),
            icon: Icon(
              ascending
                  ? Icons.arrow_upward_rounded
                  : Icons.arrow_downward_rounded,
              size: 20,
            ),
            onPressed: () =>
                ref.read(librarySortAscendingProvider.notifier).toggle(),
          ),
          PopupMenuButton<TrackSortOption>(
            tooltip: strings.tr('Ordenar canciones', 'Sort songs'),
            initialValue: currentSort,
            icon: const Icon(Icons.sort_rounded),
            onSelected: (option) {
              ref.read(librarySortOptionProvider.notifier).setSort(option);
            },
            itemBuilder: (context) => [
              for (final option in TrackSortOption.values)
                PopupMenuItem<TrackSortOption>(
                  value: option,
                  child: Row(
                    children: [
                      Icon(
                        option == currentSort
                            ? Icons.check_rounded
                            : Icons.sort_rounded,
                        size: 18,
                        color: option == currentSort
                            ? colorScheme.primary
                            : colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 10),
                      Text(strings.translate(option.label)),
                    ],
                  ),
                ),
            ],
          ),
          IconButton(
            tooltip: strings.tr('Detectar duplicados', 'Find duplicates'),
            icon: const Icon(Icons.content_copy_outlined, size: 20),
            onPressed: _showDuplicatesDialog,
          ),
          if (widget.onOpenPersonalization != null)
            IconButton(
              tooltip: strings.personalization,
              icon: const Icon(Icons.palette_outlined, size: 21),
              onPressed: widget.onOpenPersonalization,
            ),
          IconButton(
            tooltip: strings.settings,
            icon: const Icon(Icons.settings_outlined, size: 21),
            onPressed: widget.onOpenSettings,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              controller: _searchController,
              onChanged: (value) {
                ref.read(librarySearchQueryProvider.notifier).setQuery(value);
              },
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                isDense: true,
                hintText: strings.tr(
                  'Filtrar en biblioteca...',
                  'Filter in library...',
                ),
                prefixIcon: const Icon(Icons.filter_list_rounded, size: 20),
                suffixIcon: currentQuery.isNotEmpty
                    ? IconButton(
                        tooltip: strings.tr('Limpiar filtro', 'Clear filter'),
                        onPressed: _clearSearch,
                        icon: const Icon(Icons.close_rounded, size: 20),
                      )
                    : null,
                filled: true,
                fillColor: colorScheme.surfaceContainerHigh,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          TabBar(
            controller: _tabController,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            dividerColor: colorScheme.outlineVariant.withAlpha(80),
            tabs: [
              Tab(text: strings.tr('Canciones', 'Songs')),
              Tab(text: strings.tr('Artistas', 'Artists')),
              Tab(text: strings.tr('Álbumes', 'Albums')),
              Tab(text: strings.tr('Géneros', 'Genres')),
              Tab(text: strings.tr('Carpetas', 'Folders')),
              Tab(text: strings.tr('Playlists', 'Playlists')),
              Tab(text: strings.tr('Recientes', 'Recent')),
              Tab(text: strings.tr('Más escuchadas', 'Most played')),
              Tab(text: strings.tr('Nunca reproducidas', 'Never played')),
            ],
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _TracksTabView(
                  provider: librarySongsProvider,
                  sectionKey: LibrarySectionKey.songs,
                  hasActiveQuery: currentQuery.isNotEmpty,
                  emptyIcon: Icons.library_music_outlined,
                  emptyTitle: strings.tr(
                    'Tu biblioteca está vacía',
                    'Your library is empty',
                  ),
                  emptySubtitle: strings.tr(
                    'Agrega una o varias carpetas de música local en Ajustes '
                        'para ver tus canciones aquí.',
                    'Add one or more local music folders in Settings '
                        'to see your songs here.',
                  ),
                  onOpenSettings: widget.onOpenSettings,
                  onClearSearch: _clearSearch,
                ),
                _ArtistsTabView(
                  hasActiveQuery: currentQuery.isNotEmpty,
                  onOpenSettings: widget.onOpenSettings,
                  onClearSearch: _clearSearch,
                ),
                _AlbumsTabView(
                  hasActiveQuery: currentQuery.isNotEmpty,
                  onOpenSettings: widget.onOpenSettings,
                  onClearSearch: _clearSearch,
                ),
                _GenresTabView(
                  hasActiveQuery: currentQuery.isNotEmpty,
                  onOpenSettings: widget.onOpenSettings,
                  onClearSearch: _clearSearch,
                ),
                _FoldersTabView(
                  hasActiveQuery: currentQuery.isNotEmpty,
                  onOpenSettings: widget.onOpenSettings,
                  onClearSearch: _clearSearch,
                ),
                const PlaylistsScreen(embedded: true),
                _TracksTabView(
                  provider: libraryRecentTracksProvider,
                  sectionKey: LibrarySectionKey.songs,
                  hasActiveQuery: currentQuery.isNotEmpty,
                  emptyIcon: Icons.history_rounded,
                  emptyTitle: strings.tr(
                    'Sin canciones recientes',
                    'No recent songs',
                  ),
                  emptySubtitle: strings.tr(
                    'Aquí verás primero las canciones nuevas que escanees '
                        'desde tus carpetas.',
                    'New songs scanned from your folders will appear here first.',
                  ),
                  onOpenSettings: widget.onOpenSettings,
                  onClearSearch: _clearSearch,
                ),
                _TracksTabView(
                  provider: libraryMostPlayedProvider,
                  sectionKey: LibrarySectionKey.songs,
                  hasActiveQuery: false,
                  emptyIcon: Icons.local_fire_department_outlined,
                  emptyTitle: strings.tr(
                    'Sin historial suficiente',
                    'Not enough history',
                  ),
                  emptySubtitle: strings.tr(
                    'Reproduce algunas canciones y aquí aparecerán tus temas más escuchados.',
                    'Play some songs and your most played tracks will appear here.',
                  ),
                  onOpenSettings: null,
                  onClearSearch: _clearSearch,
                ),
                _TracksTabView(
                  provider: libraryNeverPlayedProvider,
                  sectionKey: LibrarySectionKey.songs,
                  hasActiveQuery: false,
                  emptyIcon: Icons.explore_outlined,
                  emptyTitle: strings.tr(
                    '¡Has escuchado toda tu música!',
                    'You have listened to all your music!',
                  ),
                  emptySubtitle: strings.tr(
                    'Todas las canciones de tu biblioteca tienen al menos una reproducción.',
                    'Every song in your library has at least one play.',
                  ),
                  onOpenSettings: null,
                  onClearSearch: _clearSearch,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TracksTabView extends ConsumerWidget {
  const _TracksTabView({
    required this.provider,
    required this.sectionKey,
    required this.hasActiveQuery,
    required this.emptyIcon,
    required this.emptyTitle,
    required this.emptySubtitle,
    required this.onOpenSettings,
    required this.onClearSearch,
  });

  final StreamProvider<List<Track>> provider;
  final LibrarySectionKey sectionKey;
  final bool hasActiveQuery;
  final IconData emptyIcon;
  final String emptyTitle;
  final String emptySubtitle;
  final VoidCallback? onOpenSettings;
  final VoidCallback onClearSearch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(appStringsProvider);
    final tracksAsync = ref.watch(provider);

    return tracksAsync.when(
      loading: () => Center(
        child: Text(strings.tr('Cargando canciones...', 'Loading songs...')),
      ),
      error: (error, _) => Center(
        child: Text(
          strings.tr('Error al consultar: $error', 'Error loading: $error'),
        ),
      ),
      data: (tracks) {
        if (tracks.isEmpty) {
          return _LibraryEmptyState(
            icon: hasActiveQuery ? Icons.search_off_rounded : emptyIcon,
            title: hasActiveQuery
                ? strings.tr('Sin resultados', 'No results')
                : emptyTitle,
            subtitle: hasActiveQuery
                ? strings.tr(
                    'No encontramos canciones que coincidan con tu filtro.',
                    'No songs matched your filter.',
                  )
                : emptySubtitle,
            actionLabel: hasActiveQuery
                ? strings.tr('Limpiar filtro', 'Clear filter')
                : (onOpenSettings != null
                      ? strings.tr('Ir a Ajustes', 'Go to Settings')
                      : null),
            onAction: hasActiveQuery ? onClearSearch : onOpenSettings,
          );
        }

        return AdaptiveTracksView(tracks: tracks, sectionKey: sectionKey);
      },
    );
  }
}

class _AlbumsTabView extends ConsumerWidget {
  const _AlbumsTabView({
    required this.hasActiveQuery,
    required this.onOpenSettings,
    required this.onClearSearch,
  });

  final bool hasActiveQuery;
  final VoidCallback onOpenSettings;
  final VoidCallback onClearSearch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(appStringsProvider);
    final albumsAsync = ref.watch(libraryAlbumsProvider);

    return albumsAsync.when(
      loading: () => Center(
        child: Text(strings.tr('Cargando álbumes...', 'Loading albums...')),
      ),
      error: (error, _) => Center(
        child: Text(
          strings.tr('Error al consultar: $error', 'Error loading: $error'),
        ),
      ),
      data: (albums) {
        if (albums.isEmpty) {
          return _LibraryEmptyState(
            icon: hasActiveQuery
                ? Icons.search_off_rounded
                : Icons.album_outlined,
            title: hasActiveQuery
                ? strings.tr('Sin álbumes encontrados', 'No albums found')
                : strings.tr('Aún no hay álbumes', 'No albums yet'),
            subtitle: hasActiveQuery
                ? strings.tr('Prueba con otro término.', 'Try another term.')
                : strings.tr(
                    'Escanea tus carpetas locales en Ajustes para agrupar tus álbumes.',
                    'Scan your local folders in Settings to group your albums.',
                  ),
            actionLabel: hasActiveQuery
                ? strings.tr('Limpiar filtro', 'Clear filter')
                : strings.tr('Ir a Ajustes', 'Go to Settings'),
            onAction: hasActiveQuery ? onClearSearch : onOpenSettings,
          );
        }

        return AlbumsGrid(
          albums: albums,
          onAlbumSelected: (album) {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => AlbumDetailScreen(album: album),
              ),
            );
          },
        );
      },
    );
  }
}

class _ArtistsTabView extends ConsumerWidget {
  const _ArtistsTabView({
    required this.hasActiveQuery,
    required this.onOpenSettings,
    required this.onClearSearch,
  });

  final bool hasActiveQuery;
  final VoidCallback onOpenSettings;
  final VoidCallback onClearSearch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(appStringsProvider);
    final artistsAsync = ref.watch(libraryArtistsProvider);

    return artistsAsync.when(
      loading: () => Center(
        child: Text(strings.tr('Cargando artistas...', 'Loading artists...')),
      ),
      error: (error, _) => Center(
        child: Text(
          strings.tr('Error al consultar: $error', 'Error loading: $error'),
        ),
      ),
      data: (artists) {
        if (artists.isEmpty) {
          return _LibraryEmptyState(
            icon: hasActiveQuery
                ? Icons.search_off_rounded
                : Icons.person_outline_rounded,
            title: hasActiveQuery
                ? strings.tr('Sin artistas encontrados', 'No artists found')
                : strings.tr('Aún no hay artistas', 'No artists yet'),
            subtitle: hasActiveQuery
                ? strings.tr('Prueba con otro término.', 'Try another term.')
                : strings.tr(
                    'Escanea tus carpetas locales en Ajustes para organizar por artista.',
                    'Scan your local folders in Settings to organize by artist.',
                  ),
            actionLabel: hasActiveQuery
                ? strings.tr('Limpiar filtro', 'Clear filter')
                : strings.tr('Ir a Ajustes', 'Go to Settings'),
            onAction: hasActiveQuery ? onClearSearch : onOpenSettings,
          );
        }

        return ArtistsList(
          artists: artists,
          onArtistSelected: (artist) {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => ArtistDetailScreen(artist: artist),
              ),
            );
          },
        );
      },
    );
  }
}

class _GenresTabView extends ConsumerWidget {
  const _GenresTabView({
    required this.hasActiveQuery,
    required this.onOpenSettings,
    required this.onClearSearch,
  });

  final bool hasActiveQuery;
  final VoidCallback onOpenSettings;
  final VoidCallback onClearSearch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(appStringsProvider);
    final genresAsync = ref.watch(libraryGenresProvider);
    final cs = Theme.of(context).colorScheme;

    return genresAsync.when(
      loading: () => Center(
        child: Text(strings.tr('Cargando géneros...', 'Loading genres...')),
      ),
      error: (error, _) => Center(child: Text('Error: $error')),
      data: (genres) {
        if (genres.isEmpty) {
          return _LibraryEmptyState(
            icon: Icons.category_outlined,
            title: hasActiveQuery
                ? strings.tr('Sin géneros encontrados', 'No genres found')
                : strings.tr('Aún no hay géneros', 'No genres yet'),
            subtitle: hasActiveQuery
                ? strings.tr('Prueba con otro término.', 'Try another term.')
                : strings.tr(
                    'Los géneros se agrupan automáticamente a partir de los metadatos.',
                    'Genres are grouped automatically from metadata.',
                  ),
            actionLabel: hasActiveQuery
                ? strings.tr('Limpiar filtro', 'Clear filter')
                : strings.tr('Ir a Ajustes', 'Go to Settings'),
            onAction: hasActiveQuery ? onClearSearch : onOpenSettings,
          );
        }

        return GridView.builder(
          padding: const EdgeInsets.all(16),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 210,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 2.0,
          ),
          itemCount: genres.length,
          itemBuilder: (context, index) {
            final genre = genres[index];
            return InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => GenreDetailScreen(genre: genre),
                  ),
                );
              },
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: cs.outlineVariant.withAlpha(75)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      genre.genre,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${genre.trackCount} ${genre.trackCount == 1 ? strings.tr('canción', 'song') : strings.tr('canciones', 'songs')}',
                      style: Theme.of(context).textTheme.labelSmall
                          ?.copyWith(color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _FoldersTabView extends ConsumerWidget {
  const _FoldersTabView({
    required this.hasActiveQuery,
    required this.onOpenSettings,
    required this.onClearSearch,
  });

  final bool hasActiveQuery;
  final VoidCallback onOpenSettings;
  final VoidCallback onClearSearch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(appStringsProvider);
    final foldersAsync = ref.watch(libraryFoldersProvider);
    final cs = Theme.of(context).colorScheme;

    return foldersAsync.when(
      loading: () => Center(
        child: Text(strings.tr('Cargando carpetas...', 'Loading folders...')),
      ),
      error: (error, _) => Center(child: Text('Error: $error')),
      data: (folders) {
        if (folders.isEmpty) {
          return _LibraryEmptyState(
            icon: Icons.folder_outlined,
            title: hasActiveQuery
                ? strings.tr('Sin carpetas encontradas', 'No folders found')
                : strings.tr('Aún no hay carpetas', 'No folders yet'),
            subtitle: hasActiveQuery
                ? strings.tr('Prueba con otro término.', 'Try another term.')
                : strings.tr(
                    'Agrega y escanea tus carpetas musicales en Ajustes.',
                    'Add and scan your music folders in Settings.',
                  ),
            actionLabel: hasActiveQuery
                ? strings.tr('Limpiar filtro', 'Clear filter')
                : strings.tr('Ir a Ajustes', 'Go to Settings'),
            onAction: hasActiveQuery ? onClearSearch : onOpenSettings,
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.symmetric(vertical: 8),
          itemCount: folders.length,
          itemBuilder: (context, index) {
            final folder = folders[index];
            return ListTile(
              leading: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.folder_rounded, color: cs.primary),
              ),
              title: Text(
                folder.folderName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                '${folder.trackCount} ${strings.tr('pistas', 'tracks')} · ${folder.folderPath}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => FolderDetailScreen(folder: folder),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}

class _LibraryEmptyState extends StatelessWidget {
  const _LibraryEmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 48, color: colorScheme.onSurfaceVariant),
              const SizedBox(height: 14),
              Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 16),
                FilledButton.tonal(
                  onPressed: onAction,
                  child: Text(actionLabel!),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
