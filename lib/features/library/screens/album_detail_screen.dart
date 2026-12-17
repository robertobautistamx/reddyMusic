import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/audio/player_provider.dart';
import '../../../shared/widgets/track_cover.dart';
import '../../personalization/providers/personalization_provider.dart';
import '../../player/widgets/mini_player.dart';
import '../models/library_models.dart';
import '../providers/library_providers.dart';
import '../widgets/track_list_tile.dart';

class AlbumDetailScreen extends ConsumerWidget {
  const AlbumDetailScreen({super.key, required this.album});

  final AlbumSummary album;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final strings = ref.watch(appStringsProvider);
    final tracksAsync = ref.watch(albumTracksProvider(album.album));

    final metaParts = <String>[
      if (album.year != null) '${album.year}',
      '${album.trackCount} ${album.trackCount == 1 ? strings.tr('canción', 'song') : strings.tr('canciones', 'songs')}',
      if (album.totalDurationMs > 0) formatDurationMs(album.totalDurationMs),
    ];

    return Scaffold(
      appBar: AppBar(title: Text(album.album)),
      bottomNavigationBar: const MiniPlayer(),
      body: tracksAsync.when(
        loading: () => Center(
          child: Text(strings.tr('Cargando álbum...', 'Loading album...')),
        ),
        error: (error, _) => Center(
          child: Text(
            strings.tr('Error al cargar: $error', 'Error loading: $error'),
          ),
        ),
        data: (tracks) {
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                  child: Wrap(
                    spacing: 20,
                    runSpacing: 16,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      TrackCover(
                        coverPath: album.coverPath,
                        size: 132,
                        borderRadius: 16,
                        iconSize: 48,
                      ),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 460),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              album.album,
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.4,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              album.artist,
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: colorScheme.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              metaParts.join(' · '),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                            if (tracks.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              FilledButton.icon(
                                onPressed: () => ref
                                    .read(audioHandlerProvider)
                                    .playQueue(tracks),
                                icon: const Icon(Icons.play_arrow_rounded),
                                label: Text(
                                  strings.tr('Reproducir álbum', 'Play album'),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SliverToBoxAdapter(child: Divider(height: 1)),
              SliverList.builder(
                itemCount: tracks.length,
                itemBuilder: (context, index) => TrackListTile(
                  track: tracks[index],
                  queueContext: tracks,
                  indexInQueue: index,
                  showTrackNumber: true,
                  showAlbumInSubtitle: false,
                ),
              ),
              const SliverPadding(padding: EdgeInsets.only(bottom: 24)),
            ],
          );
        },
      ),
    );
  }
}
