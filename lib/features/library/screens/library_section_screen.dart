import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/audio/player_provider.dart';
import '../../personalization/providers/personalization_provider.dart';
import '../providers/library_providers.dart';
import '../widgets/adaptive_tracks_view.dart';
import '../widgets/albums_grid.dart';
import '../widgets/artists_list.dart';

enum LibrarySectionKind { tracks, artists, albums }

class LibrarySectionScreen extends ConsumerWidget {
  const LibrarySectionScreen({
    super.key,
    required this.kind,
    required this.onOpenSearch,
  });

  final LibrarySectionKind kind;
  final VoidCallback onOpenSearch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(appStringsProvider);
    final title = switch (kind) {
      LibrarySectionKind.tracks => strings.tr('Canciones', 'Songs'),
      LibrarySectionKind.artists => strings.tr('Artistas', 'Artists'),
      LibrarySectionKind.albums => strings.tr('Álbumes', 'Albums'),
    };

    return Scaffold(
      body: NestedScrollView(
        floatHeaderSlivers: true,
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          SliverAppBar(
            floating: true,
            snap: true,
            title: Text(title),
            actions: [
              IconButton(
                tooltip: strings.navSearch,
                onPressed: onOpenSearch,
                icon: const Icon(Icons.search_rounded),
              ),
              const SizedBox(width: 4),
            ],
          ),
        ],
        body: switch (kind) {
          LibrarySectionKind.tracks => const _TracksBody(),
          LibrarySectionKind.artists => const _ArtistsBody(),
          LibrarySectionKind.albums => const _AlbumsBody(),
        },
      ),
    );
  }
}

class _TracksBody extends ConsumerWidget {
  const _TracksBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tracksAsync = ref.watch(filteredTracksProvider);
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
        return AdaptiveTracksView(
          tracks: tracks,
          onTrackTap: (index) => ref
              .read(audioHandlerProvider)
              .playQueue(tracks, initialIndex: index),
        );
      },
    );
  }
}

class _ArtistsBody extends ConsumerWidget {
  const _ArtistsBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final artistsAsync = ref.watch(artistsProvider);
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
        return ArtistsList(artists: artists);
      },
    );
  }
}

class _AlbumsBody extends ConsumerWidget {
  const _AlbumsBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final albumsAsync = ref.watch(albumsProvider);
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
        return AlbumsGrid(albums: albums);
      },
    );
  }
}
