import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/audio/player_provider.dart';
import '../../../shared/widgets/track_cover.dart';
import '../../player/widgets/mini_player.dart';
import '../models/library_models.dart';
import '../providers/library_providers.dart';
import '../widgets/track_list_tile.dart';

/// Vista de detalle de un artista con todas sus canciones disponibles.
class ArtistDetailScreen extends ConsumerWidget {
  const ArtistDetailScreen({super.key, required this.artist});

  final ArtistSummary artist;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tracksAsync = ref.watch(artistTracksProvider(artist.artist));

    final summary =
        '${artist.albumCount} ${artist.albumCount == 1 ? 'álbum' : 'álbumes'} · '
        '${artist.trackCount} ${artist.trackCount == 1 ? 'canción' : 'canciones'}';

    return Scaffold(
      appBar: AppBar(title: Text(artist.artist)),
      bottomNavigationBar: const MiniPlayer(),
      body: tracksAsync.when(
        loading: () => const Center(child: Text('Cargando artista...')),
        error: (error, _) => Center(child: Text('Error al cargar: $error')),
        data: (tracks) {
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                  child: Row(
                    children: [
                      TrackCover(
                        coverPath: artist.coverPath,
                        size: 84,
                        borderRadius: 42,
                        iconSize: 36,
                      ),
                      const SizedBox(width: 18),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              artist.artist,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.4,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              summary,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                            if (tracks.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              FilledButton.icon(
                                onPressed: () => ref
                                    .read(audioHandlerProvider)
                                    .playQueue(tracks),
                                icon: const Icon(Icons.play_arrow_rounded),
                                label: const Text('Reproducir todo'),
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
