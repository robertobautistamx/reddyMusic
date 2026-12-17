import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/audio/player_provider.dart';
import '../../../core/database/app_database.dart';
import '../../library/providers/library_providers.dart';
import '../../library/widgets/track_list_tile.dart';
import '../../personalization/providers/personalization_provider.dart';
import '../../player/widgets/mini_player.dart';
import '../models/playlist_models.dart';

class SmartPlaylistDetailScreen extends ConsumerWidget {
  const SmartPlaylistDetailScreen({super.key, required this.type});

  final SmartPlaylistType type;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(appStringsProvider);
    final AsyncValue<List<Track>> tracksAsync = switch (type) {
      SmartPlaylistType.favorites => ref.watch(allFavoritesTracksProvider),
      SmartPlaylistType.top50 => ref.watch(libraryMostPlayedProvider),
      SmartPlaylistType.recentlyAdded => ref.watch(libraryRecentTracksProvider),
      SmartPlaylistType.playedThisWeek => ref.watch(
        libraryPlayedThisWeekProvider,
      ),
      SmartPlaylistType.forgotten => ref.watch(libraryForgottenTracksProvider),
      SmartPlaylistType.neverPlayed => ref.watch(libraryNeverPlayedProvider),
      SmartPlaylistType.dailyMix => ref.watch(allActiveTracksProvider).whenData(
        (tracks) {
          if (tracks.isEmpty) return const <Track>[];
          final now = DateTime.now();
          final seed = now.year * 10000 + now.month * 100 + now.day;
          final rng = math.Random(seed);
          final copy = List<Track>.of(tracks)..shuffle(rng);
          return copy.take(30).toList(growable: false);
        },
      ),
      SmartPlaylistType.shortTrip =>
        ref.watch(allActiveTracksProvider).whenData((tracks) {
          if (tracks.isEmpty) return const <Track>[];
          final now = DateTime.now();
          final seed = now.year * 10000 + now.month * 100 + now.day + 30;
          final rng = math.Random(seed);
          final copy = List<Track>.of(tracks)..shuffle(rng);
          const targetMs = 30 * 60 * 1000;
          final picked = <Track>[];
          var accMs = 0;
          for (final t in copy) {
            final dur = t.durationMs > 0 ? t.durationMs : 180000;
            if (picked.isNotEmpty && accMs + dur > targetMs + 120000) {
              continue;
            }
            picked.add(t);
            accMs += dur;
            if (accMs >= targetMs) break;
          }
          return picked;
        }),
      SmartPlaylistType.addedThisMonth =>
        ref.watch(allActiveTracksProvider).whenData((tracks) {
          final cutoff = DateTime.now().subtract(const Duration(days: 30));
          final filtered = [
            for (final t in tracks)
              if (t.addedAt.isAfter(cutoff)) t,
          ]..sort((a, b) => b.addedAt.compareTo(a.addedAt));
          return filtered;
        }),
      SmartPlaylistType.forgottenFavorites =>
        ref.watch(allFavoritesTracksProvider).whenData((favorites) {
          final recentIds = {
            for (final t
                in ref.watch(libraryRecentlyPlayedProvider).asData?.value ??
                    const <Track>[])
              t.id,
          };
          final forgottenIds = {
            for (final t
                in ref.watch(libraryForgottenTracksProvider).asData?.value ??
                    const <Track>[])
              t.id,
          };
          final filtered = [
            for (final t in favorites)
              if (forgottenIds.contains(t.id) ||
                  (!recentIds.contains(t.id) && t.playCount == 0))
                t,
          ]..sort((a, b) => a.updatedAt.compareTo(b.updatedAt));
          return filtered;
        }),
    };

    return Scaffold(
      appBar: AppBar(title: Text(strings.translate(type.title))),
      bottomNavigationBar: const MiniPlayer(),
      body: tracksAsync.when(
        loading: () => Center(
          child: Text(
            strings.tr('Generando playlist...', 'Generating playlist...'),
          ),
        ),
        error: (e, _) =>
            Center(child: Text('${strings.tr('Error', 'Error')}: $e')),
        data: (tracks) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings.translate(type.subtitle),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 12),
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
                                  final shuffled = List<Track>.of(tracks)
                                    ..shuffle();
                                  ref
                                      .read(audioHandlerProvider)
                                      .playQueue(shuffled);
                                },
                          icon: const Icon(Icons.shuffle_rounded),
                          label: Text(strings.tr('Aleatorio', 'Shuffle')),
                        ),
                        const Spacer(),
                        Text(
                          tracks.length == 1
                              ? strings.tr('1 pista', '1 track')
                              : strings.tr(
                                  '${tracks.length} pistas',
                                  '${tracks.length} tracks',
                                ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: tracks.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            strings.tr(
                              'Aún no hay canciones que cumplan este criterio.',
                              'No songs match this criteria yet.',
                            ),
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                          ),
                        ),
                      )
                    : ListView.builder(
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
