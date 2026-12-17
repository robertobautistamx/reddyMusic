import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/audio/player_provider.dart';
import '../../personalization/providers/personalization_provider.dart';
import '../../player/widgets/mini_player.dart';
import '../models/library_models.dart';
import '../providers/library_providers.dart';
import '../widgets/track_list_tile.dart';

class FolderDetailScreen extends ConsumerWidget {
  const FolderDetailScreen({super.key, required this.folder});

  final FolderSummary folder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(appStringsProvider);
    final tracksAsync = ref.watch(folderTracksProvider(folder.folderPath));
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(folder.folderName)),
      bottomNavigationBar: const MiniPlayer(),
      body: tracksAsync.when(
        loading: () => Center(
          child: Text(strings.tr('Cargando carpeta...', 'Loading folder...')),
        ),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (tracks) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      folder.folderPath,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: cs.onSurfaceVariant),
                    ),
                    const SizedBox(height: 10),
                    Row(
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
                      ],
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
