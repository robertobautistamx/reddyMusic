import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/audio/player_provider.dart';
import '../../personalization/providers/personalization_provider.dart';
import '../../player/widgets/mini_player.dart';
import '../models/library_models.dart';
import '../providers/library_providers.dart';
import '../widgets/track_list_tile.dart';

class GenreDetailScreen extends ConsumerWidget {
  const GenreDetailScreen({super.key, required this.genre});

  final GenreSummary genre;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(appStringsProvider);
    final tracksAsync = ref.watch(genreTracksProvider(genre.genre));

    return Scaffold(
      appBar: AppBar(title: Text(genre.genre)),
      bottomNavigationBar: const MiniPlayer(),
      body: tracksAsync.when(
        loading: () => Center(
          child: Text(strings.tr('Cargando canciones...', 'Loading songs...')),
        ),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (tracks) {
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Row(
                  children: [
                    FilledButton.icon(
                      onPressed: tracks.isEmpty
                          ? null
                          : () => ref
                                .read(audioHandlerProvider)
                                .playQueue(tracks),
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: Text(strings.tr('Reproducir', 'Play')),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton.icon(
                      onPressed: tracks.isEmpty
                          ? null
                          : () {
                              final shuffled = List.of(tracks)..shuffle();
                              ref
                                  .read(audioHandlerProvider)
                                  .playQueue(shuffled);
                            },
                      icon: const Icon(Icons.shuffle_rounded),
                      label: Text(strings.tr('Aleatorio', 'Shuffle')),
                    ),
                    const Spacer(),
                    Text(
                      strings.tr(
                        '${tracks.length} pistas',
                        '${tracks.length} tracks',
                      ),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView.builder(
                  itemCount: tracks.length,
                  itemBuilder: (context, index) => TrackListTile(
                    track: tracks[index],
                    queueContext: tracks,
                    indexInQueue: index,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
