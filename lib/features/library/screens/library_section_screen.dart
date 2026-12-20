import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/audio/player_provider.dart';
import '../../../shared/widgets/track_cover.dart';
import '../../../shared/widgets/track_info_sheet.dart';
import '../../personalization/models/personalization_models.dart';
import '../../personalization/providers/personalization_provider.dart';
import '../../playlists/providers/playlists_providers.dart';
import '../../playlists/screens/playlist_detail_screen.dart';
import '../../settings/settings_screen.dart';
import '../providers/library_providers.dart';
import '../widgets/adaptive_tracks_view.dart';
import '../widgets/albums_grid.dart';
import '../widgets/artists_list.dart';
import 'album_detail_screen.dart';
import 'artist_detail_screen.dart';
import 'genre_detail_screen.dart';

enum LibrarySectionKind { tracks, artists, albums }

enum _InlineSearchTab { tracks, artists, albums, genres, playlists }

enum _GridCardStyle {
  normal,
  card,
  coloredCard,
  circular,
  image,
  gradientImage,
}

enum _SectionSortOption {
  defaultOrder,
  asc,
  desc,
  artist,
  album,
  year,
  addedAt,
}

String _normalizeSearchText(String input) {
  return input
      .toLowerCase()
      .trim()
      .replaceAll(RegExp(r'[áàäâã]'), 'a')
      .replaceAll(RegExp(r'[éèëê]'), 'e')
      .replaceAll(RegExp(r'[íìïî]'), 'i')
      .replaceAll(RegExp(r'[óòöôõ]'), 'o')
      .replaceAll(RegExp(r'[úùüû]'), 'u')
      .replaceAll('ñ', 'n');
}

class LibrarySectionScreen extends ConsumerStatefulWidget {
  const LibrarySectionScreen({
    super.key,
    required this.kind,
    required this.onOpenSearch,
    this.scrollToTopListenable,
  });

  final LibrarySectionKind kind;
  final VoidCallback onOpenSearch;
  final Listenable? scrollToTopListenable;

  @override
  ConsumerState<LibrarySectionScreen> createState() =>
      _LibrarySectionScreenState();
}

class _LibrarySectionScreenState extends ConsumerState<LibrarySectionScreen> {
  final GlobalKey<NestedScrollViewState> _nestedKey =
      GlobalKey<NestedScrollViewState>();
  bool _searching = false;
  _InlineSearchTab? _searchTab;
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  int _gridSize = 1;
  _GridCardStyle _gridStyle = _GridCardStyle.normal;
  _SectionSortOption _sortOption = _SectionSortOption.defaultOrder;

  @override
  void initState() {
    super.initState();
    widget.scrollToTopListenable?.addListener(_scrollToTop);
  }

  @override
  void didUpdateWidget(covariant LibrarySectionScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollToTopListenable != widget.scrollToTopListenable) {
      oldWidget.scrollToTopListenable?.removeListener(_scrollToTop);
      widget.scrollToTopListenable?.addListener(_scrollToTop);
    }
  }

  @override
  void dispose() {
    widget.scrollToTopListenable?.removeListener(_scrollToTop);
    _searchController.dispose();
    super.dispose();
  }

  void _scrollToTop() {
    final state = _nestedKey.currentState;
    if (state == null) return;
    final inner = state.innerController;
    if (inner.hasClients && inner.offset > 0) {
      inner.animateTo(
        0,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
    final outer = state.outerController;
    if (outer.hasClients && outer.offset > 0) {
      outer.animateTo(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _openSearch() {
    setState(() {
      _searchTab = null;
      _searching = true;
    });
  }

  void _closeSearch() {
    setState(() {
      _searching = false;
      _searchTab = null;
      _searchController.clear();
      _query = '';
    });
    _scrollToTop();
  }

  String _gridStyleLabel(dynamic strings, _GridCardStyle style) => switch (style) {
    _GridCardStyle.normal => strings.tr('Normal', 'Normal'),
    _GridCardStyle.card => strings.tr('Tarjeta', 'Card'),
    _GridCardStyle.coloredCard => strings.tr(
      'Color de la tarjeta',
      'Colored card',
    ),
    _GridCardStyle.circular => strings.tr('Circular', 'Circular'),
    _GridCardStyle.image => strings.tr('Imagen', 'Image'),
    _GridCardStyle.gradientImage => strings.tr(
      'Imagen degradado',
      'Gradient image',
    ),
  };

  String _sortOptionLabel(dynamic strings, _SectionSortOption option) =>
      switch (option) {
        _SectionSortOption.defaultOrder => strings.tr(
          'Predeterminado',
          'Default',
        ),
        _SectionSortOption.asc => strings.tr('Ascendente', 'Ascending'),
        _SectionSortOption.desc => strings.tr('Descendente', 'Descending'),
        _SectionSortOption.artist => strings.tr('Artista', 'Artist'),
        _SectionSortOption.album => strings.tr('Álbum', 'Album'),
        _SectionSortOption.year => strings.tr('Año', 'Year'),
        _SectionSortOption.addedAt => strings.tr(
          'Fecha agregada',
          'Date added',
        ),
      };

  Future<void> _showGridSizeSheet(BuildContext context) async {
    final strings = ref.read(appStringsProvider);
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.only(bottom: 16),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(
              strings.tr('Tamaño de cuadrícula', 'Grid size'),
              style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          for (final size in const [1, 2, 3, 4])
            ListTile(
              title: Text(
                size == 1
                    ? strings.tr('1 (Lista)', '1 (List)')
                    : strings.tr('$size columnas', '$size columns'),
              ),
              trailing: _gridSize == size
                  ? Icon(
                      Icons.check_rounded,
                      color: Theme.of(ctx).colorScheme.primary,
                    )
                  : null,
              onTap: () {
                setState(() => _gridSize = size);
                Navigator.of(ctx).pop();
              },
            ),
        ],
      ),
    );
  }

  Future<void> _showGridStyleSheet(BuildContext context) async {
    final strings = ref.read(appStringsProvider);
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.only(bottom: 16),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(
              strings.tr('Estilo de cuadrícula', 'Grid style'),
              style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          for (final style in _GridCardStyle.values)
            ListTile(
              title: Text(_gridStyleLabel(strings, style)),
              trailing: _gridStyle == style
                  ? Icon(
                      Icons.check_rounded,
                      color: Theme.of(ctx).colorScheme.primary,
                    )
                  : null,
              onTap: () {
                setState(() {
                  _gridStyle = style;
                  if (_gridSize == 1) _gridSize = 2;
                });
                Navigator.of(ctx).pop();
              },
            ),
        ],
      ),
    );
  }

  Future<void> _showSortSheet(BuildContext context) async {
    final strings = ref.read(appStringsProvider);
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.only(bottom: 16),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(
              strings.tr('Ordenar por', 'Sort by'),
              style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          for (final option in _SectionSortOption.values)
            ListTile(
              title: Text(_sortOptionLabel(strings, option)),
              trailing: _sortOption == option
                  ? Icon(
                      Icons.check_rounded,
                      color: Theme.of(ctx).colorScheme.primary,
                    )
                  : null,
              onTap: () {
                setState(() => _sortOption = option);
                Navigator.of(ctx).pop();
              },
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final title = switch (widget.kind) {
      LibrarySectionKind.tracks => strings.tr('Canciones', 'Songs'),
      LibrarySectionKind.artists => strings.tr('Artistas', 'Artists'),
      LibrarySectionKind.albums => strings.tr('Álbumes', 'Albums'),
    };
    final searchHint = switch (_searchTab) {
      null => strings.tr('Buscar...', 'Search...'),
      _InlineSearchTab.tracks => strings.tr(
        'Buscar canciones...',
        'Search songs...',
      ),
      _InlineSearchTab.artists => strings.tr(
        'Buscar artistas...',
        'Search artists...',
      ),
      _InlineSearchTab.albums => strings.tr(
        'Buscar álbumes...',
        'Search albums...',
      ),
      _InlineSearchTab.genres => strings.tr(
        'Buscar géneros...',
        'Search genres...',
      ),
      _InlineSearchTab.playlists => strings.tr(
        'Buscar listas de reproducción...',
        'Search playlists...',
      ),
    };
    final searchTabs = <(_InlineSearchTab, String)>[
      (_InlineSearchTab.tracks, strings.tr('Canciones', 'Songs')),
      (_InlineSearchTab.artists, strings.tr('Artistas', 'Artists')),
      (_InlineSearchTab.albums, strings.tr('Álbumes', 'Albums')),
      (_InlineSearchTab.genres, strings.tr('Géneros', 'Genres')),
      (
        _InlineSearchTab.playlists,
        strings.tr('Listas de reproducción', 'Playlists'),
      ),
    ];

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: NestedScrollView(
        key: _nestedKey,
        floatHeaderSlivers: true,
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          SliverAppBar(
            floating: true,
            snap: true,
            pinned: _searching,
            centerTitle: !_searching,
            leading: _searching
                ? IconButton(
                    tooltip: strings.tr('Cerrar búsqueda', 'Close search'),
                    onPressed: _closeSearch,
                    icon: const Icon(LucideIcons.arrowLeft),
                  )
                : IconButton(
                    tooltip: strings.navSearch,
                    onPressed: _openSearch,
                    icon: const Icon(LucideIcons.search),
                  ),
            title: _searching
                ? TextField(
                    controller: _searchController,
                    autofocus: true,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: searchHint,
                      border: InputBorder.none,
                    ),
                    onChanged: (value) => setState(() => _query = value),
                  )
                : Text(title),
            actions: [
              if (_searching)
                if (_query.isNotEmpty)
                  IconButton(
                    tooltip: strings.tr('Limpiar', 'Clear'),
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _query = '');
                    },
                    icon: const Icon(LucideIcons.x),
                  )
                else
                  const SizedBox.shrink()
              else
                PopupMenuButton<String>(
                  tooltip: strings.tr('Opciones', 'Options'),
                  icon: const Icon(LucideIcons.ellipsisVertical),
                  onSelected: (value) {
                    switch (value) {
                      case 'grid_size':
                        _showGridSizeSheet(context);
                      case 'grid_style':
                        _showGridStyleSheet(context);
                      case 'sort':
                        _showSortSheet(context);
                      case 'settings':
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const SettingsScreen(),
                          ),
                        );
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 'grid_size',
                      child: ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(LucideIcons.layoutGrid),
                        title: Text(
                          strings.tr('Tamaño de cuadrícula', 'Grid size'),
                        ),
                      ),
                    ),
                    PopupMenuItem(
                      value: 'grid_style',
                      child: ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(LucideIcons.swatchBook),
                        title: Text(
                          strings.tr('Estilo de cuadrícula', 'Grid style'),
                        ),
                      ),
                    ),
                    PopupMenuItem(
                      value: 'sort',
                      child: ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(LucideIcons.arrowUpDown),
                        title: Text(strings.tr('Ordenar por', 'Sort by')),
                      ),
                    ),
                    const PopupMenuDivider(),
                    PopupMenuItem(
                      value: 'settings',
                      child: ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(LucideIcons.settings),
                        title: Text(strings.settings),
                      ),
                    ),
                  ],
                ),
              const SizedBox(width: 4),
            ],
            bottom: _searching
                ? PreferredSize(
                    preferredSize: const Size.fromHeight(48),
                    child: SizedBox(
                      height: 48,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 6,
                        ),
                        itemCount: searchTabs.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          final (tab, label) = searchTabs[index];
                          return ChoiceChip(
                            label: Text(label),
                            selected: _searchTab == tab,
                            onSelected: (selected) {
                              setState(
                                () => _searchTab = selected ? tab : null,
                              );
                              _scrollToTop();
                            },
                          );
                        },
                      ),
                    ),
                  )
                : null,
          ),
        ],
        body: Scrollbar(
          interactive: true,
          child: _searching
            ? switch (_searchTab) {
                null => switch (widget.kind) {
                  LibrarySectionKind.tracks => _TracksBody(
                    query: _query,
                    gridSize: _gridSize,
                    gridStyle: _gridStyle,
                    sortOption: _sortOption,
                  ),
                  LibrarySectionKind.artists => _ArtistsBody(
                    query: _query,
                    gridSize: _gridSize,
                    gridStyle: _gridStyle,
                    sortOption: _sortOption,
                  ),
                  LibrarySectionKind.albums => _AlbumsBody(
                    query: _query,
                    gridSize: _gridSize,
                    gridStyle: _gridStyle,
                    sortOption: _sortOption,
                  ),
                },
                _InlineSearchTab.tracks => _TracksBody(
                  query: _query,
                  gridSize: _gridSize,
                  gridStyle: _gridStyle,
                  sortOption: _sortOption,
                ),
                _InlineSearchTab.artists => _ArtistsBody(
                  query: _query,
                  gridSize: _gridSize,
                  gridStyle: _gridStyle,
                  sortOption: _sortOption,
                ),
                _InlineSearchTab.albums => _AlbumsBody(
                  query: _query,
                  gridSize: _gridSize,
                  gridStyle: _gridStyle,
                  sortOption: _sortOption,
                ),
                _InlineSearchTab.genres => _GenresBody(query: _query),
                _InlineSearchTab.playlists => _PlaylistsBody(query: _query),
              }
            : switch (widget.kind) {
                LibrarySectionKind.tracks => _TracksBody(
                  query: '',
                  gridSize: _gridSize,
                  gridStyle: _gridStyle,
                  sortOption: _sortOption,
                ),
                LibrarySectionKind.artists => _ArtistsBody(
                  query: '',
                  gridSize: _gridSize,
                  gridStyle: _gridStyle,
                  sortOption: _sortOption,
                ),
                LibrarySectionKind.albums => _AlbumsBody(
                  query: '',
                  gridSize: _gridSize,
                  gridStyle: _gridStyle,
                  sortOption: _sortOption,
                ),
              },
        ),
      ),
    );
  }
}

class _TracksBody extends ConsumerWidget {
  const _TracksBody({
    required this.query,
    required this.gridSize,
    required this.gridStyle,
    required this.sortOption,
  });

  final String query;
  final int gridSize;
  final _GridCardStyle gridStyle;
  final _SectionSortOption sortOption;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tracksAsync = ref.watch(librarySongsProvider);
    final strings = ref.watch(appStringsProvider);

    return tracksAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(
        child: Text(
          strings.tr(
            'Error al cargar canciones: $err',
            'Error loading songs: $err',
          ),
        ),
      ),
      data: (tracks) {
        if (tracks.isEmpty) {
          return Center(
            child: Text(
              strings.tr(
                'No hay canciones en tu biblioteca.',
                'No songs in your library.',
              ),
            ),
          );
        }
        final q = _normalizeSearchText(query);
        final filtered = (q.isEmpty
            ? List.of(tracks)
            : tracks.where((t) {
                return _normalizeSearchText(t.title).contains(q) ||
                    _normalizeSearchText(t.artist).contains(q) ||
                    _normalizeSearchText(t.album).contains(q);
              }).toList());
        if (filtered.isEmpty) {
          return Center(
            child: Text(
              strings.tr(
                'No se encontraron canciones para “${query.trim()}”.',
                'No songs found for “${query.trim()}”.',
              ),
            ),
          );
        }
        switch (sortOption) {
          case _SectionSortOption.defaultOrder:
            break;
          case _SectionSortOption.asc:
            filtered.sort(
              (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
            );
          case _SectionSortOption.desc:
            filtered.sort(
              (a, b) => b.title.toLowerCase().compareTo(a.title.toLowerCase()),
            );
          case _SectionSortOption.artist:
            filtered.sort(
              (a, b) =>
                  a.artist.toLowerCase().compareTo(b.artist.toLowerCase()),
            );
          case _SectionSortOption.album:
            filtered.sort(
              (a, b) => a.album.toLowerCase().compareTo(b.album.toLowerCase()),
            );
          case _SectionSortOption.year:
            filtered.sort((a, b) => (b.year ?? -1).compareTo(a.year ?? -1));
          case _SectionSortOption.addedAt:
            filtered.sort((a, b) => b.addedAt.compareTo(a.addedAt));
        }
        if (gridSize <= 1) {
          return AdaptiveTracksView(
            tracks: filtered,
            sectionKey: LibrarySectionKey.songs,
          );
        }
        return GridView.builder(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: gridSize,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: (gridStyle == _GridCardStyle.image ||
                    gridStyle == _GridCardStyle.gradientImage)
                ? 1.0
                : 0.78,
          ),
          itemCount: filtered.length,
          itemBuilder: (context, index) {
            final track = filtered[index];
            return _StyledGridTile(
              coverPath: track.coverPath,
              title: track.title,
              subtitle: track.artist,
              style: gridStyle,
              onTap: () => ref
                  .read(audioHandlerProvider)
                  .playQueue(filtered, initialIndex: index),
              onLongPress: () => showTrackInfoSheet(context, track),
            );
          },
        );
      },
    );
  }
}

class _ArtistsBody extends ConsumerWidget {
  const _ArtistsBody({
    required this.query,
    required this.gridSize,
    required this.gridStyle,
    required this.sortOption,
  });

  final String query;
  final int gridSize;
  final _GridCardStyle gridStyle;
  final _SectionSortOption sortOption;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final artistsAsync = ref.watch(libraryArtistsProvider);
    final strings = ref.watch(appStringsProvider);

    return artistsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(
        child: Text(
          strings.tr(
            'Error al cargar artistas: $err',
            'Error loading artists: $err',
          ),
        ),
      ),
      data: (artists) {
        if (artists.isEmpty) {
          return Center(
            child: Text(
              strings.tr(
                'No hay artistas en tu biblioteca.',
                'No artists in your library.',
              ),
            ),
          );
        }
        final q = _normalizeSearchText(query);
        final filtered = q.isEmpty
            ? List.of(artists)
            : artists
                  .where((a) => _normalizeSearchText(a.artist).contains(q))
                  .toList();
        if (filtered.isEmpty) {
          return Center(
            child: Text(
              strings.tr(
                'No se encontraron artistas para “${query.trim()}”.',
                'No artists found for “${query.trim()}”.',
              ),
            ),
          );
        }
        if (sortOption == _SectionSortOption.asc ||
            sortOption == _SectionSortOption.artist) {
          filtered.sort(
            (a, b) => a.artist.toLowerCase().compareTo(b.artist.toLowerCase()),
          );
        } else if (sortOption == _SectionSortOption.desc) {
          filtered.sort(
            (a, b) => b.artist.toLowerCase().compareTo(a.artist.toLowerCase()),
          );
        }
        if (gridSize <= 1) {
          return ArtistsList(
            artists: filtered,
            onArtistSelected: (artist) {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ArtistDetailScreen(artist: artist),
                ),
              );
            },
          );
        }
        return GridView.builder(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: gridSize,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: (gridStyle == _GridCardStyle.image ||
                    gridStyle == _GridCardStyle.gradientImage)
                ? 1.0
                : 0.78,
          ),
          itemCount: filtered.length,
          itemBuilder: (context, index) {
            final artist = filtered[index];
            return _StyledGridTile(
              coverPath: artist.coverPath,
              title: artist.artist,
              subtitle: artist.trackCount == 1
                  ? strings.tr('1 canción', '1 song')
                  : strings.tr(
                      '${artist.trackCount} canciones',
                      '${artist.trackCount} songs',
                    ),
              style: gridStyle,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ArtistDetailScreen(artist: artist),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _AlbumsBody extends ConsumerWidget {
  const _AlbumsBody({
    required this.query,
    required this.gridSize,
    required this.gridStyle,
    required this.sortOption,
  });

  final String query;
  final int gridSize;
  final _GridCardStyle gridStyle;
  final _SectionSortOption sortOption;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final albumsAsync = ref.watch(libraryAlbumsProvider);
    final strings = ref.watch(appStringsProvider);

    return albumsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(
        child: Text(
          strings.tr(
            'Error al cargar álbumes: $err',
            'Error loading albums: $err',
          ),
        ),
      ),
      data: (albums) {
        if (albums.isEmpty) {
          return Center(
            child: Text(
              strings.tr(
                'No hay álbumes en tu biblioteca.',
                'No albums in your library.',
              ),
            ),
          );
        }
        final q = _normalizeSearchText(query);
        final filtered = q.isEmpty
            ? List.of(albums)
            : albums.where((a) {
                return _normalizeSearchText(a.album).contains(q) ||
                    _normalizeSearchText(a.artist).contains(q);
              }).toList();
        if (filtered.isEmpty) {
          return Center(
            child: Text(
              strings.tr(
                'No se encontraron álbumes para “${query.trim()}”.',
                'No albums found for “${query.trim()}”.',
              ),
            ),
          );
        }
        switch (sortOption) {
          case _SectionSortOption.asc:
          case _SectionSortOption.album:
            filtered.sort(
              (a, b) => a.album.toLowerCase().compareTo(b.album.toLowerCase()),
            );
          case _SectionSortOption.desc:
            filtered.sort(
              (a, b) => b.album.toLowerCase().compareTo(a.album.toLowerCase()),
            );
          case _SectionSortOption.artist:
            filtered.sort(
              (a, b) =>
                  a.artist.toLowerCase().compareTo(b.artist.toLowerCase()),
            );
          case _SectionSortOption.year:
            filtered.sort((a, b) => (b.year ?? -1).compareTo(a.year ?? -1));
          case _SectionSortOption.defaultOrder:
          case _SectionSortOption.addedAt:
            break;
        }
        if (gridSize <= 1) {
          return AlbumsGrid(
            albums: filtered,
            onAlbumSelected: (album) {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => AlbumDetailScreen(album: album),
                ),
              );
            },
          );
        }
        return GridView.builder(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: gridSize,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: (gridStyle == _GridCardStyle.image ||
                    gridStyle == _GridCardStyle.gradientImage)
                ? 1.0
                : 0.78,
          ),
          itemCount: filtered.length,
          itemBuilder: (context, index) {
            final album = filtered[index];
            return _StyledGridTile(
              coverPath: album.coverPath,
              title: album.album,
              subtitle: album.artist,
              style: gridStyle,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => AlbumDetailScreen(album: album),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _StyledGridTile extends StatelessWidget {
  const _StyledGridTile({
    required this.coverPath,
    required this.title,
    required this.subtitle,
    required this.style,
    required this.onTap,
    this.onLongPress,
  });

  final String? coverPath;
  final String title;
  final String subtitle;
  final _GridCardStyle style;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    if (style == _GridCardStyle.image || style == _GridCardStyle.gradientImage) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          child: Stack(
            fit: StackFit.expand,
            children: [
              LayoutBuilder(
                builder: (_, c) => TrackCover(
                  coverPath: coverPath,
                  size: c.maxWidth,
                  borderRadius: 0,
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: style == _GridCardStyle.gradientImage
                        ? [
                            Colors.transparent,
                            cs.primary.withAlpha(160),
                            Colors.black.withAlpha(220),
                          ]
                        : [
                            Colors.transparent,
                            Colors.black.withAlpha(190),
                          ],
                  ),
                ),
              ),
              Positioned(
                left: 10,
                right: 10,
                bottom: 10,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    final isColored = style == _GridCardStyle.coloredCard;
    final isCircular = style == _GridCardStyle.circular;
    final isCard = style == _GridCardStyle.card || isColored;

    final content = InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: EdgeInsets.all(isCard ? 8 : 2),
        child: Column(
          crossAxisAlignment:
              isCircular ? CrossAxisAlignment.center : CrossAxisAlignment.start,
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (_, c) {
                  final side = c.maxWidth < c.maxHeight
                      ? c.maxWidth
                      : c.maxHeight;
                  final art = TrackCover(
                    coverPath: coverPath,
                    size: side,
                    borderRadius: isCircular ? side / 2 : 10,
                  );
                  return Center(
                    child: isCircular ? ClipOval(child: art) : art,
                  );
                },
              ),
            ),
            const SizedBox(height: 6),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: isCircular ? TextAlign.center : TextAlign.start,
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: isColored ? cs.onPrimaryContainer : null,
              ),
            ),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: isCircular ? TextAlign.center : TextAlign.start,
              style: theme.textTheme.labelSmall?.copyWith(
                color: isColored
                    ? cs.onPrimaryContainer.withAlpha(200)
                    : cs.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );

    if (isCard) {
      return Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        color: isColored ? cs.primaryContainer : null,
        child: content,
      );
    }
    return content;
  }
}

class _GenresBody extends ConsumerWidget {
  const _GenresBody({required this.query});

  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final genresAsync = ref.watch(libraryGenresProvider);
    final strings = ref.watch(appStringsProvider);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return genresAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(
        child: Text(
          strings.tr(
            'Error al cargar géneros: $err',
            'Error loading genres: $err',
          ),
        ),
      ),
      data: (genres) {
        if (genres.isEmpty) {
          return Center(
            child: Text(
              strings.tr(
                'No hay géneros en tu biblioteca.',
                'No genres in your library.',
              ),
            ),
          );
        }
        final q = _normalizeSearchText(query);
        final filtered = q.isEmpty
            ? genres
            : genres
                  .where((g) => _normalizeSearchText(g.genre).contains(q))
                  .toList();
        if (filtered.isEmpty) {
          return Center(
            child: Text(
              strings.tr(
                'No se encontraron géneros para “${query.trim()}”.',
                'No genres found for “${query.trim()}”.',
              ),
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
          itemCount: filtered.length,
          separatorBuilder: (_, _) => const SizedBox(height: 2),
          itemBuilder: (context, index) {
            final genre = filtered[index];
            return ListTile(
              leading: genre.coverPath != null && genre.coverPath!.isNotEmpty
                  ? TrackCover(
                      coverPath: genre.coverPath,
                      size: 44,
                      borderRadius: 10,
                    )
                  : Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: cs.primaryContainer,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.music_note_rounded,
                        color: cs.primary,
                      ),
                    ),
              title: Text(
                genre.genre,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                genre.trackCount == 1
                    ? strings.tr('1 canción', '1 song')
                    : strings.tr(
                        '${genre.trackCount} canciones',
                        '${genre.trackCount} songs',
                      ),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => GenreDetailScreen(genre: genre),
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

class _PlaylistsBody extends ConsumerWidget {
  const _PlaylistsBody({required this.query});

  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playlistsAsync = ref.watch(playlistsSummaryProvider);
    final strings = ref.watch(appStringsProvider);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return playlistsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(
        child: Text(
          strings.tr(
            'Error al cargar listas de reproducción: $err',
            'Error loading playlists: $err',
          ),
        ),
      ),
      data: (playlists) {
        if (playlists.isEmpty) {
          return Center(
            child: Text(
              strings.tr(
                'No tienes listas de reproducción.',
                'You have no playlists.',
              ),
            ),
          );
        }
        final q = _normalizeSearchText(query);
        final filtered = q.isEmpty
            ? playlists
            : playlists
                  .where(
                    (p) => _normalizeSearchText(p.playlist.name).contains(q),
                  )
                  .toList();
        if (filtered.isEmpty) {
          return Center(
            child: Text(
              strings.tr(
                'No se encontraron listas para “${query.trim()}”.',
                'No playlists found for “${query.trim()}”.',
              ),
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
          itemCount: filtered.length,
          separatorBuilder: (_, _) => const SizedBox(height: 2),
          itemBuilder: (context, index) {
            final summary = filtered[index];
            return ListTile(
              leading: TrackCover(
                coverPath: summary.coverPath,
                size: 44,
                borderRadius: 10,
              ),
              title: Text(
                summary.playlist.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                summary.trackCount == 1
                    ? strings.tr('1 canción', '1 song')
                    : strings.tr(
                        '${summary.trackCount} canciones',
                        '${summary.trackCount} songs',
                      ),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        PlaylistDetailScreen(playlistId: summary.playlist.id),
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
