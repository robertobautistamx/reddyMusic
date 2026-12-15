import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/animations/motion_effects.dart';
import '../../../core/audio/player_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/track_cover.dart';
import '../../../shared/widgets/track_info_sheet.dart';
import '../../personalization/models/personalization_models.dart';
import '../../personalization/providers/personalization_provider.dart';
import '../screens/now_playing_screen.dart';

/// Mini reproductor rediseñado con 7 estilos seleccionables y gestos completos:
/// - Tocar o deslizar hacia arriba: abre el reproductor completo con animación fluida.
/// - Deslizar horizontalmente: cambia a la canción siguiente o anterior.
/// - Mantener presionado: abre opciones rápidas e información de la pista.
/// - Barra de progreso aislada que solo reconstruye su línea de 2.5 px.
class MiniPlayer extends ConsumerWidget {
  const MiniPlayer({super.key});

  void _openFullPlayer(BuildContext context, AppPersonalization prefs) {
    Navigator.of(context).push(
      MotionEffects.buildPlayerRoute<void>(
        builder: (_) => const NowPlayingScreen(),
        prefs: prefs.motion,
        reduceMotion: prefs.reduceHeavyEffects,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final tokens = ReddyColorTokens.of(context);
    final prefs = ref.watch(activePersonalizationProvider);
    final palette = ref.watch(currentTrackPaletteProvider).asData?.value;

    final track = ref.watch(playerStateProvider.select((s) => s.currentTrack));
    final isPlaying = ref.watch(playerStateProvider.select((s) => s.isPlaying));
    final hasNext = ref.watch(playerStateProvider.select((s) => s.hasNext));
    final hasPrevious = ref.watch(
      playerStateProvider.select((s) => s.hasPrevious),
    );
    final duration = ref.watch(
      playerStateProvider.select((s) => s.effectiveDuration),
    );

    if (track == null) return const SizedBox.shrink();

    final handler = ref.read(audioHandlerProvider);
    final style = prefs.miniPlayerStyle;
    final isDynamic =
        style == MiniPlayerStyle.dynamicColor ||
        (prefs.useDynamicCoverColors && palette != null);

    final bgColor = switch (style) {
      MiniPlayerStyle.dynamicColor =>
        palette?.darkMuted ?? tokens.miniPlayerSurface,
      MiniPlayerStyle.transparent => cs.surfaceContainerHigh.withAlpha(185),
      MiniPlayerStyle.minimal => cs.surface,
      _ =>
        isDynamic && palette != null
            ? Color.alphaBlend(
                palette.dominant.withAlpha(42),
                tokens.miniPlayerSurface,
              )
            : tokens.miniPlayerSurface,
    };

    final fgColor = style == MiniPlayerStyle.dynamicColor && palette != null
        ? Colors.white
        : cs.onSurface;
    final fgSubtle = style == MiniPlayerStyle.dynamicColor && palette != null
        ? Colors.white70
        : cs.onSurfaceVariant;

    final isFloating =
        style == MiniPlayerStyle.floating ||
        style == MiniPlayerStyle.capsule ||
        style == MiniPlayerStyle.dynamicColor;
    final radius = switch (style) {
      MiniPlayerStyle.capsule => 999.0,
      MiniPlayerStyle.integrated || MiniPlayerStyle.minimal => 0.0,
      MiniPlayerStyle.compact => 10.0,
      _ => 14.0,
    };
    final isCompact = style == MiniPlayerStyle.compact;
    final coverSize = isCompact ? 38.0 : 44.0;

    final innerContent = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            style == MiniPlayerStyle.capsule ? 14 : 12,
            isCompact ? 6 : 8,
            8,
            isCompact ? 6 : 8,
          ),
          child: Row(
            children: [
              TrackCover(
                coverPath: track.coverPath,
                size: coverSize,
                borderRadius: style == MiniPlayerStyle.capsule ? 999 : 8,
                heroTag: 'now_playing_cover_${track.id}',
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: fgColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      track.artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: fgSubtle,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: isPlaying ? 'Pausar' : 'Reproducir',
                onPressed: () => handler.togglePlayPause(),
                icon: Icon(
                  isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  color: fgColor,
                  size: isCompact ? 24 : 27,
                ),
              ),
              IconButton(
                tooltip: 'Siguiente',
                onPressed: hasNext ? () => handler.skipToNext() : null,
                icon: Icon(
                  Icons.skip_next_rounded,
                  color: hasNext ? fgColor : fgSubtle.withAlpha(90),
                  size: isCompact ? 22 : 25,
                ),
              ),
            ],
          ),
        ),
        if (style != MiniPlayerStyle.capsule)
          _MiniProgressLine(
            duration: duration,
            color: tokens.progressBar,
            trackBg: fgSubtle.withAlpha(45),
          ),
      ],
    );

    Widget surface = Container(
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: cs.outlineVariant.withAlpha(isFloating ? 85 : 55),
        ),
        boxShadow: isFloating && !prefs.reduceHeavyEffects
            ? [
                BoxShadow(
                  color: Colors.black.withAlpha(45),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ]
            : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: innerContent,
    );

    if (style == MiniPlayerStyle.transparent && !prefs.reduceHeavyEffects) {
      surface = ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: surface,
        ),
      );
    }

    return Padding(
      padding: isFloating
          ? const EdgeInsets.fromLTRB(10, 4, 10, 6)
          : EdgeInsets.zero,
      child: GestureDetector(
        onTap: () => _openFullPlayer(context, prefs),
        onLongPress: () => showTrackInfoSheet(context, track),
        onVerticalDragEnd: (details) {
          if ((details.primaryVelocity ?? 0) < -220) {
            _openFullPlayer(context, prefs);
          }
        },
        onHorizontalDragEnd: (details) {
          final v = details.primaryVelocity ?? 0;
          if (v < -250 && hasNext) {
            handler.skipToNext();
          } else if (v > 250 && hasPrevious) {
            handler.skipToPrevious();
          }
        },
        child: surface,
      ),
    );
  }
}

class _MiniProgressLine extends ConsumerWidget {
  const _MiniProgressLine({
    required this.duration,
    required this.color,
    required this.trackBg,
  });

  final Duration duration;
  final Color color;
  final Color trackBg;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pos = ref
        .watch(playerPositionProvider)
        .maybeWhen(data: (d) => d, orElse: () => Duration.zero);
    final totalMs = duration.inMilliseconds;
    final fraction = totalMs > 0
        ? (pos.inMilliseconds / totalMs).clamp(0.0, 1.0)
        : 0.0;

    return LinearProgressIndicator(
      value: fraction,
      minHeight: 2.5,
      backgroundColor: trackBg,
      valueColor: AlwaysStoppedAnimation<Color>(color),
    );
  }
}
