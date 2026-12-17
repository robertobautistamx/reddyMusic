import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/player_provider.dart';
import '../../core/database/app_database.dart';
import '../../core/scanner/scanner_provider.dart';
import '../../shared/widgets/track_cover.dart';
import '../../shared/widgets/track_info_sheet.dart';
import '../library/models/library_models.dart';
import '../library/providers/library_providers.dart';
import '../library/screens/album_detail_screen.dart';
import '../library/screens/artist_detail_screen.dart';
import '../personalization/models/personalization_models.dart';
import '../personalization/providers/personalization_provider.dart';
import '../playlists/providers/playlists_providers.dart';
import '../playlists/screens/playlist_detail_screen.dart';
import '../playlists/widgets/playlist_cover_mosaic.dart';
import '../profile/profile_screen.dart';
import '../profile/providers/user_profile_provider.dart';
import '../profile/widgets/user_avatar.dart';

final _homeDiscoverTracksProvider = Provider.autoDispose<List<Track>>((ref) {
  final allTracks =
      ref.watch(allActiveTracksProvider).asData?.value ?? const <Track>[];
  if (allTracks.isEmpty) return const <Track>[];
  final count = math.min(12, allTracks.length);
  final now = DateTime.now();
  final rng = math.Random(now.year * 1000 + now.month * 31 + now.day);
  final chosenIndices = <int>{};
  final result = <Track>[];
  while (result.length < count) {
    final idx = rng.nextInt(allTracks.length);
    if (chosenIndices.add(idx)) {
      result.add(allTracks[idx]);
    }
  }
  return result;
});

final _homeRecommendedTracksProvider = Provider.autoDispose<List<Track>>((ref) {
  final mostPlayed =
      ref.watch(libraryMostPlayedProvider).asData?.value ?? const <Track>[];
  final favorites =
      ref.watch(allFavoritesTracksProvider).asData?.value ?? const <Track>[];
  final seedArtists = <String>{
    for (final t in mostPlayed.take(5)) t.artist,
    for (final t in favorites.take(5)) t.artist,
  };
  if (seedArtists.isEmpty) return const <Track>[];
  final allTracks =
      ref.watch(allActiveTracksProvider).asData?.value ?? const <Track>[];
  final recs = <Track>[];
  for (final t in allTracks) {
    if (seedArtists.contains(t.artist)) {
      recs.add(t);
      if (recs.length >= 14) break;
    }
  }
  return recs;
});

class HomeScreen extends ConsumerWidget {
  const HomeScreen({
    super.key,
    required this.onOpenSettings,
    required this.onOpenPersonalization,
    required this.onOpenPremium,
    required this.onOpenPlaylists,
    required this.onOpenStats,
    required this.onOpenLibrary,
  });

  final VoidCallback onOpenSettings;
  final VoidCallback onOpenPersonalization;
  final VoidCallback onOpenPremium;
  final VoidCallback onOpenPlaylists;
  final VoidCallback onOpenStats;
  final VoidCallback onOpenLibrary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final strings = ref.watch(appStringsProvider);
    final prefs = ref.watch(activePersonalizationProvider);
    final profile = ref.watch(activeUserProfileProvider);
    final totalTracks = ref.watch(
      activeTrackCountProvider.select((v) => v.asData?.value ?? 0),
    );

    final visibleSections = [
      for (final id in prefs.homeSectionOrder)
        if (!prefs.hiddenHomeSections.contains(id)) id,
    ];

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Tooltip(
              message: strings.tr('Mi perfil', 'My profile'),
              child: InkWell(
                borderRadius: BorderRadius.circular(24),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const ProfileScreen(),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: UserAvatar(profile: profile, size: 36),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    strings.greetingForHour(
                      DateTime.now().hour,
                      name: profile.name,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                    ),
                  ),
                  if (totalTracks > 0)
                    Text(
                      strings.tr(
                        '$totalTracks canciones en tu dispositivo',
                        '$totalTracks songs on your device',
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: strings.settings,
            icon: const Icon(Icons.settings_outlined, size: 22),
            onPressed: onOpenSettings,
          ),
        ],
      ),
      body: totalTracks == 0
          ? _EmptyHomeLibrary(onOpenSettings: onOpenSettings)
          : CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                    child: Row(
                      children: [
                        _QuickHubChip(
                          icon: Icons.queue_music_rounded,
                          label: strings.playlists,
                          onTap: onOpenPlaylists,
                        ),
                        const SizedBox(width: 8),
                        _QuickHubChip(
                          icon: Icons.insights_rounded,
                          label: strings.stats,
                          onTap: onOpenStats,
                        ),
                      ],
                    ),
                  ),
                ),

                for (final sectionId in visibleSections)
                  SliverToBoxAdapter(
                    child: RepaintBoundary(
                      child: _HomeSectionBlock(
                        sectionId: sectionId,
                        compact: prefs.homeCompactCards,
                        onOpenLibrary: onOpenLibrary,
                        onOpenPlaylists: onOpenPlaylists,
                      ),
                    ),
                  ),

                const SliverToBoxAdapter(child: SizedBox(height: 28)),
              ],
            ),
    );
  }
}

class _HomeSectionBlock extends ConsumerWidget {
  const _HomeSectionBlock({
    required this.sectionId,
    required this.compact,
    required this.onOpenLibrary,
    required this.onOpenPlaylists,
  });

  final HomeSectionId sectionId;
  final bool compact;
  final VoidCallback onOpenLibrary;
  final VoidCallback onOpenPlaylists;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(appStringsProvider);
    switch (sectionId) {
      case HomeSectionId.continueListening:
        final currentTrack = ref.watch(
          playerStateProvider.select((s) => s.currentTrack),
        );
        final isPlaying = ref.watch(
          playerStateProvider.select((s) => s.isPlaying),
        );
        final recentlyPlayed =
            ref.watch(libraryRecentlyPlayedProvider).asData?.value ?? const [];
        final resumeTrack = currentTrack ?? recentlyPlayed.firstOrNull;
        if (resumeTrack == null) return const SizedBox.shrink();
        return _ContinueListeningBanner(
          track: resumeTrack,
          isPlaying: currentTrack?.id == resumeTrack.id && isPlaying,
          onPlay: () {
            final handler = ref.read(audioHandlerProvider);
            if (currentTrack?.id == resumeTrack.id) {
              handler.togglePlayPause();
            } else {
              final allTracks =
                  ref.read(allActiveTracksProvider).asData?.value ?? const [];
              handler.playQueue(
                recentlyPlayed.isNotEmpty ? recentlyPlayed : allTracks,
                initialIndex: 0,
              );
            }
          },
        );

      case HomeSectionId.quickShuffle:
        final totalTracks = ref.watch(
          allActiveTracksProvider.select((v) => v.asData?.value.length ?? 0),
        );
        if (totalTracks < 2) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
          child: Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: () {
                    final allTracks =
                        ref.read(allActiveTracksProvider).asData?.value ??
                        const <Track>[];
                    if (allTracks.isEmpty) return;
                    final copy = List<Track>.of(allTracks)..shuffle();
                    ref.read(audioHandlerProvider).playQueue(copy);
                  },
                  icon: const Icon(Icons.shuffle_rounded, size: 19),
                  label: Text(strings.tr('Mezcla aleatoria', 'Shuffle mix')),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onOpenLibrary,
                  icon: const Icon(Icons.library_music_outlined, size: 19),
                  label: Text(strings.tr('Ver biblioteca', 'View library')),
                ),
              ),
            ],
          ),
        );

      case HomeSectionId.recentlyPlayed:
        final recentlyPlayed =
            ref.watch(libraryRecentlyPlayedProvider).asData?.value ?? const [];
        if (recentlyPlayed.isEmpty) return const SizedBox.shrink();
        return _TrackCarouselSection(
          title: strings.translate(sectionId.label),
          tracks: recentlyPlayed.take(15).toList(),
          compact: compact,
        );

      case HomeSectionId.favorites:
        final favorites =
            ref.watch(allFavoritesTracksProvider).asData?.value ?? const [];
        if (favorites.isEmpty) return const SizedBox.shrink();
        return _TrackCarouselSection(
          title: strings.translate(sectionId.label),
          tracks: favorites.take(15).toList(),
          compact: compact,
        );

      case HomeSectionId.recentlyAdded:
        final recentlyAdded =
            ref.watch(libraryRecentTracksProvider).asData?.value ?? const [];
        if (recentlyAdded.isEmpty) return const SizedBox.shrink();
        return _TrackCarouselSection(
          title: strings.translate(sectionId.label),
          tracks: recentlyAdded.take(15).toList(),
          compact: compact,
        );

      case HomeSectionId.topArtists:
        final artists =
            ref.watch(libraryArtistsProvider).asData?.value ?? const [];
        if (artists.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SectionHeader(title: strings.translate(sectionId.label)),
            SizedBox(
              height: compact ? 106 : 124,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: artists.length.clamp(0, 12),
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final artist = artists[index];
                  return _ArtistPillCard(
                    artist: artist,
                    compact: compact,
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => ArtistDetailScreen(artist: artist),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        );

      case HomeSectionId.recentAlbums:
        final albums =
            ref.watch(libraryAlbumsProvider).asData?.value ?? const [];
        if (albums.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SectionHeader(title: strings.translate(sectionId.label)),
            SizedBox(
              height: compact ? 174 : 204,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: albums.length.clamp(0, 12),
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final album = albums[index];
                  final size = compact ? 120.0 : 146.0;
                  return SizedBox(
                    width: size,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => AlbumDetailScreen(album: album),
                          ),
                        );
                      },
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TrackCover(
                            coverPath: album.coverPath,
                            size: size,
                            borderRadius: 10,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            album.album,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            album.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );

      case HomeSectionId.playlists:
        final playlists =
            ref.watch(playlistsSummaryProvider).asData?.value ?? const [];
        if (playlists.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SectionHeader(
              title: strings.translate(sectionId.label),
              actionLabel: strings.tr('Ver todas', 'See all'),
              onAction: onOpenPlaylists,
            ),
            SizedBox(
              height: compact ? 166 : 194,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: playlists.length.clamp(0, 10),
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final pl = playlists[index];
                  final size = compact ? 116.0 : 140.0;
                  return SizedBox(
                    width: size,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => PlaylistDetailScreen(
                              playlistId: pl.playlist.id,
                            ),
                          ),
                        );
                      },
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          PlaylistCoverMosaic(
                            customCoverPath: pl.playlist.customCoverPath,
                            mosaicCovers: pl.mosaicCovers,
                            size: size,
                            borderRadius: 10,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            pl.playlist.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            strings.tr(
                              '${pl.trackCount} pistas',
                              '${pl.trackCount} tracks',
                            ),
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );

      case HomeSectionId.mostPlayed:
        final mostPlayed =
            ref.watch(libraryMostPlayedProvider).asData?.value ?? const [];
        if (mostPlayed.isEmpty) return const SizedBox.shrink();
        return _TrackCarouselSection(
          title: strings.translate(sectionId.label),
          tracks: mostPlayed.take(15).toList(),
          compact: compact,
        );

      case HomeSectionId.discoverLibrary:
        final pick = ref.watch(_homeDiscoverTracksProvider);
        if (pick.isEmpty) return const SizedBox.shrink();
        return _TrackCarouselSection(
          title: strings.translate(sectionId.label),
          tracks: pick,
          compact: compact,
        );

      case HomeSectionId.forgottenTracks:
        final forgotten =
            ref.watch(libraryForgottenTracksProvider).asData?.value ?? const [];
        if (forgotten.isEmpty) return const SizedBox.shrink();
        return _TrackCarouselSection(
          title: strings.translate(sectionId.label),
          tracks: forgotten.take(12).toList(),
          compact: compact,
        );

      case HomeSectionId.localRecommendations:
        final recs = ref.watch(_homeRecommendedTracksProvider);
        if (recs.isEmpty) return const SizedBox.shrink();
        return _TrackCarouselSection(
          title: strings.translate(sectionId.label),
          tracks: recs,
          compact: compact,
        );
    }
  }
}

class _TrackCarouselSection extends ConsumerWidget {
  const _TrackCarouselSection({
    required this.title,
    required this.tracks,
    required this.compact,
  });

  final String title;
  final List<Track> tracks;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cardSize = compact ? 118.0 : 144.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(title: title),
        SizedBox(
          height: cardSize + 54,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: tracks.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final track = tracks[index];
              return SizedBox(
                width: cardSize,
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => ref
                      .read(audioHandlerProvider)
                      .playQueue(tracks, initialIndex: index),
                  onLongPress: () => showTrackInfoSheet(context, track),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TrackCover(
                        coverPath: track.coverPath,
                        size: cardSize,
                        borderRadius: 10,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        track.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        track.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.actionLabel, this.onAction});

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 12, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.2),
            ),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
        ],
      ),
    );
  }
}

class _QuickHubChip extends StatelessWidget {
  const _QuickHubChip({
    required this.icon,
    required this.label,
    required this.onTap,
    this.highlight = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: highlight ? cs.primaryContainer : cs.surfaceContainerLow,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: highlight
                ? cs.primary.withAlpha(110)
                : cs.outlineVariant.withAlpha(75),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 17,
              color: highlight ? cs.onPrimaryContainer : cs.primary,
            ),
            const SizedBox(width: 7),
            Text(
              label,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w600,
                color: highlight ? cs.onPrimaryContainer : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ContinueListeningBanner extends ConsumerWidget {
  const _ContinueListeningBanner({
    required this.track,
    required this.isPlaying,
    required this.onPlay,
  });

  final Track track;
  final bool isPlaying;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final strings = ref.watch(appStringsProvider);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onPlay,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: cs.surfaceContainerLow,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: cs.outlineVariant.withAlpha(80)),
          ),
          child: Row(
            children: [
              TrackCover(
                coverPath: track.coverPath,
                size: 58,
                borderRadius: 10,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings.tr('Continuar escuchando', 'Continue listening'),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: cs.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${track.artist} · ${track.album}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton.filled(
                onPressed: onPlay,
                icon: Icon(
                  isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ArtistPillCard extends StatelessWidget {
  const _ArtistPillCard({
    required this.artist,
    required this.compact,
    required this.onTap,
  });

  final ArtistSummary artist;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final avatarSize = compact ? 64.0 : 76.0;
    return SizedBox(
      width: compact ? 86 : 96,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Column(
          children: [
            ClipOval(
              child: TrackCover(
                coverPath: artist.coverPath,
                size: avatarSize,
                borderRadius: 999,
                iconSize: 28,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              artist.artist,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelMedium
                  ?.copyWith(fontWeight: FontWeight.w600, color: cs.onSurface),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyHomeLibrary extends ConsumerWidget {
  const _EmptyHomeLibrary({required this.onOpenSettings});

  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: cs.primaryContainer,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  Icons.graphic_eq_rounded,
                  size: 36,
                  color: cs.onPrimaryContainer,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                strings.tr(
                  'Tu música local te espera',
                  'Your local music awaits',
                ),
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                strings.tr(
                  'Agrega tus carpetas de música o busca canciones en tu dispositivo desde Ajustes para poblar tu pantalla de Inicio.',
                  'Add your music folders or scan songs on your device from Settings to populate your Home screen.',
                ),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: onOpenSettings,
                icon: const Icon(Icons.folder_open_rounded),
                label: Text(
                  strings.tr(
                    'Configurar carpetas de música',
                    'Configure music folders',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
