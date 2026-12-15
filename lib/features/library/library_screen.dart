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

/// Pantalla principal de la Biblioteca Musical completa.
///
/// Organiza la música local en 9 secciones:
/// Canciones, Artistas, Álbumes, Géneros, Carpetas, Playlists,
/// Agregadas recientemente, Más escuchadas y Nunca reproducidas.
/// Incluye botón rápido Lista/Cuadrícula, ordenamiento de 9 criterios + asc/desc
/// y detector de posibles duplicados (sin eliminarlos automáticamente).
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
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'No se detectaron canciones duplicadas en tu biblioteca.',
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
                      'Posibles duplicados (${groups.length} grupos)\n'
                      'Nada se elimina automáticamente; toca una pista para inspeccionar su ruta.',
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
                ? 'Cambiar a vista de lista'
                : 'Cambiar a cuadrícula',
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
            tooltip: ascending ? 'Orden ascendente' : 'Orden descendente',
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
            tooltip: 'Ordenar canciones',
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
                      Text(option.label),
                    ],
                  ),
                ),
            ],
          ),
          IconButton(
            tooltip: 'Detectar duplicados',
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
                hintText: 'Filtrar en biblioteca...',
                prefixIcon: const Icon(Icons.filter_list_rounded, size: 20),
                suffixIcon: currentQuery.isNotEmpty
                    ? IconButton(
                        tooltip: 'Limpiar filtro',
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
            tabs: const [
              Tab(text: 'Canciones'),
              Tab(text: 'Artistas'),
              Tab(text: 'Álbumes'),
              Tab(text: 'Géneros'),
              Tab(text: 'Carpetas'),
              Tab(text: 'Playlists'),
              Tab(text: 'Recientes'),
              Tab(text: 'Más escuchadas'),
              Tab(text: 'Nunca reproducidas'),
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
                  emptyTitle: 'Tu biblioteca está vacía',
                  emptySubtitle:
                      'Agrega una o varias carpetas de música local en Ajustes '
                      'para ver tus canciones aquí.',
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
                  emptyTitle: 'Sin canciones recientes',
                  emptySubtitle:
                      'Aquí verás primero las canciones nuevas que escanees '
                      'desde tus carpetas.',
                  onOpenSettings: widget.onOpenSettings,
                  onClearSearch: _clearSearch,
                ),
                _TracksTabView(
                  provider: libraryMostPlayedProvider,
                  sectionKey: LibrarySectionKey.songs,
                  hasActiveQuery: false,
                  emptyIcon: Icons.local_fire_department_outlined,
                  emptyTitle: 'Sin historial suficiente',
                  emptySubtitle:
                      'Reproduce algunas canciones y aquí aparecerán tus temas más escuchados.',
                  onOpenSettings: null,
                  onClearSearch: _clearSearch,
                ),
                _TracksTabView(
                  provider: libraryNeverPlayedProvider,
                  sectionKey: LibrarySectionKey.songs,
                  hasActiveQuery: false,
                  emptyIcon: Icons.explore_outlined,
                  emptyTitle: '¡Has escuchado toda tu música!',
                  emptySubtitle:
                      'Todas las canciones de tu biblioteca tienen al menos una reproducción.',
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
    final tracksAsync = ref.watch(provider);

    return tracksAsync.when(
      loading: () => const Center(child: Text('Cargando canciones...')),
      error: (error, _) => Center(child: Text('Error al consultar: $error')),
      data: (tracks) {
        if (tracks.isEmpty) {
          return _LibraryEmptyState(
            icon: hasActiveQuery ? Icons.search_off_rounded : emptyIcon,
            title: hasActiveQuery ? 'Sin resultados' : emptyTitle,
            subtitle: hasActiveQuery
                ? 'No encontramos canciones que coincidan con tu filtro.'
                : emptySubtitle,
            actionLabel: hasActiveQuery
                ? 'Limpiar filtro'
                : (onOpenSettings != null ? 'Ir a Ajustes' : null),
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
    final albumsAsync = ref.watch(libraryAlbumsProvider);

    return albumsAsync.when(
      loading: () => const Center(child: Text('Cargando álbumes...')),
      error: (error, _) => Center(child: Text('Error al consultar: $error')),
      data: (albums) {
        if (albums.isEmpty) {
          return _LibraryEmptyState(
            icon: hasActiveQuery
                ? Icons.search_off_rounded
                : Icons.album_outlined,
            title: hasActiveQuery
                ? 'Sin álbumes encontrados'
                : 'Aún no hay álbumes',
            subtitle: hasActiveQuery
                ? 'Prueba con otro término.'
                : 'Escanea tus carpetas locales en Ajustes para agrupar tus álbumes.',
            actionLabel: hasActiveQuery ? 'Limpiar filtro' : 'Ir a Ajustes',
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
    final artistsAsync = ref.watch(libraryArtistsProvider);

    return artistsAsync.when(
      loading: () => const Center(child: Text('Cargando artistas...')),
      error: (error, _) => Center(child: Text('Error al consultar: $error')),
      data: (artists) {
        if (artists.isEmpty) {
          return _LibraryEmptyState(
            icon: hasActiveQuery
                ? Icons.search_off_rounded
                : Icons.person_outline_rounded,
            title: hasActiveQuery
                ? 'Sin artistas encontrados'
                : 'Aún no hay artistas',
            subtitle: hasActiveQuery
                ? 'Prueba con otro término.'
                : 'Escanea tus carpetas locales en Ajustes para organizar por artista.',
            actionLabel: hasActiveQuery ? 'Limpiar filtro' : 'Ir a Ajustes',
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
    final genresAsync = ref.watch(libraryGenresProvider);
    final cs = Theme.of(context).colorScheme;

    return genresAsync.when(
      loading: () => const Center(child: Text('Cargando géneros...')),
      error: (error, _) => Center(child: Text('Error: $error')),
      data: (genres) {
        if (genres.isEmpty) {
          return _LibraryEmptyState(
            icon: Icons.category_outlined,
            title: hasActiveQuery
                ? 'Sin géneros encontrados'
                : 'Aún no hay géneros',
            subtitle: hasActiveQuery
                ? 'Prueba con otro término.'
                : 'Los géneros se agrupan automáticamente a partir de los metadatos.',
            actionLabel: hasActiveQuery ? 'Limpiar filtro' : 'Ir a Ajustes',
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
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${genre.trackCount} ${genre.trackCount == 1 ? 'canción' : 'canciones'}',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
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
    final foldersAsync = ref.watch(libraryFoldersProvider);
    final cs = Theme.of(context).colorScheme;

    return foldersAsync.when(
      loading: () => const Center(child: Text('Cargando carpetas...')),
      error: (error, _) => Center(child: Text('Error: $error')),
      data: (folders) {
        if (folders.isEmpty) {
          return _LibraryEmptyState(
            icon: Icons.folder_outlined,
            title: hasActiveQuery
                ? 'Sin carpetas encontradas'
                : 'Aún no hay carpetas',
            subtitle: hasActiveQuery
                ? 'Prueba con otro término.'
                : 'Agrega y escanea tus carpetas musicales en Ajustes.',
            actionLabel: hasActiveQuery ? 'Limpiar filtro' : 'Ir a Ajustes',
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
                '${folder.trackCount} pistas · ${folder.folderPath}',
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
