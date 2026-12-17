import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/audio/player_provider.dart';
import '../../../shared/widgets/track_cover.dart';
import '../../personalization/providers/personalization_provider.dart';

class DrivingModeScreen extends ConsumerWidget {
  const DrivingModeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(appStringsProvider);
    final (track, isPlaying, hasPrevious, hasNext) = ref.watch(
      playerStateProvider.select(
        (s) => (s.currentTrack, s.isPlaying, s.hasPrevious, s.hasNext),
      ),
    );
    final handler = ref.read(audioHandlerProvider);

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(strings.tr('Modo conducción', 'Driving mode')),
        leading: IconButton(
          icon: const Icon(Icons.close_rounded, size: 30),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: track == null
            ? Center(
                child: Text(
                  strings.tr(
                    'No hay música reproduciéndose',
                    'No music playing',
                  ),
                  style: const TextStyle(color: Colors.white70, fontSize: 20),
                ),
              )
            : Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Row(
                      children: [
                        TrackCover(
                          coverPath: track.coverPath,
                          size: 76,
                          borderRadius: 12,
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                track.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                track.artist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 18,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _DrivingButton(
                          icon: Icons.skip_previous_rounded,
                          size: 86,
                          iconSize: 48,
                          background: const Color(0xFF1F2128),
                          onTap: hasPrevious
                              ? () => handler.skipToPrevious()
                              : null,
                        ),
                        _DrivingButton(
                          icon: isPlaying
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          size: 112,
                          iconSize: 64,
                          background: Theme.of(context).colorScheme.primary,
                          onTap: () => handler.togglePlayPause(),
                        ),
                        _DrivingButton(
                          icon: Icons.skip_next_rounded,
                          size: 86,
                          iconSize: 48,
                          background: const Color(0xFF1F2128),
                          onTap: hasNext ? () => handler.skipToNext() : null,
                        ),
                      ],
                    ),
                    const Spacer(),
                    SizedBox(
                      width: double.infinity,
                      height: 60,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white30),
                        ),
                        onPressed: () => toggleTrackFavorite(ref, track),
                        icon: Icon(
                          track.isFavorite
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          size: 28,
                        ),
                        label: Text(
                          track.isFavorite
                              ? strings.tr(
                                  'Quitar de favoritos',
                                  'Remove from favorites',
                                )
                              : strings.tr(
                                  'Agregar a favoritos',
                                  'Add to favorites',
                                ),
                          style: const TextStyle(fontSize: 18),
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

class _DrivingButton extends StatelessWidget {
  const _DrivingButton({
    required this.icon,
    required this.size,
    required this.iconSize,
    required this.background,
    required this.onTap,
  });

  final IconData icon;
  final double size;
  final double iconSize;
  final Color background;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Material(
        color: onTap == null ? background.withAlpha(90) : background,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Icon(icon, size: iconSize, color: Colors.white),
        ),
      ),
    );
  }
}
