import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

import '../../../core/database/app_database.dart';
import '../../../shared/widgets/track_cover.dart';
import '../../personalization/models/personalization_models.dart';
import 'music_visualizer.dart';

/// Renderizador de portada para los **12 estilos de reproductor**.
///
/// Todos los estilos comparten el mismo motor de audio y estado sin duplicar lógica.
/// En los estilos **Disco de vinilo** y **Disco compacto CD**, el disco gira
/// suavemente mientras la canción se reproduce y desacelera suavemente al pausar.
class PlayerArtworkStage extends StatefulWidget {
  const PlayerArtworkStage({
    super.key,
    required this.track,
    required this.designStyle,
    required this.isPlaying,
    required this.accentColor,
    required this.visualizerPrefs,
    required this.reduceMotion,
    required this.maxSize,
    this.heroTag,
    this.lyricsPreviewText,
    this.onOpenLyrics,
  });

  final Track track;
  final PlayerDesignStyle designStyle;
  final bool isPlaying;
  final Color accentColor;
  final VisualizerPreferences visualizerPrefs;
  final bool reduceMotion;
  final double maxSize;
  final Object? heroTag;
  final String? lyricsPreviewText;
  final VoidCallback? onOpenLyrics;

  @override
  State<PlayerArtworkStage> createState() => _PlayerArtworkStageState();
}

class _PlayerArtworkStageState extends State<PlayerArtworkStage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _spinController;
  bool _inForeground = true;

  bool get _needsSpin =>
      widget.designStyle == PlayerDesignStyle.vinyl ||
      widget.designStyle == PlayerDesignStyle.compactDisc ||
      widget.designStyle == PlayerDesignStyle.retroCassette;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _spinController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    );
    _syncSpin();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _inForeground = state == AppLifecycleState.resumed;
    _syncSpin();
  }

  @override
  void didUpdateWidget(covariant PlayerArtworkStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncSpin();
  }

  void _syncSpin() {
    final shouldSpin =
        _needsSpin && widget.isPlaying && _inForeground && !widget.reduceMotion;
    if (shouldSpin) {
      if (!_spinController.isAnimating) {
        _spinController.repeat();
      }
    } else if (_spinController.isAnimating) {
      // Desaceleración suave al pausar en lugar de frenar de golpe.
      final target = (_spinController.value + 0.025).clamp(0.0, 1.0);
      _spinController.animateTo(
        target,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _spinController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.maxSize.clamp(160.0, 340.0);
    final showBehindViz =
        (widget.visualizerPrefs.enabled &&
            widget.visualizerPrefs.behindCover) ||
        widget.designStyle == PlayerDesignStyle.visualizer;

    return Stack(
      alignment: Alignment.center,
      children: [
        if (showBehindViz)
          SizedBox(
            width: size + 28,
            height: size + 28,
            child: MusicVisualizerWidget(
              prefs: widget.visualizerPrefs.copyWith(
                style: widget.designStyle == PlayerDesignStyle.visualizer
                    ? widget.visualizerPrefs.style
                    : VisualizerStyle.coverPulse,
              ),
              isPlaying: widget.isPlaying,
              accentColor: widget.accentColor,
              reduceMotion: widget.reduceMotion,
              heightOverride: size + 28,
            ),
          ),
        _buildDesign(context, size),
      ],
    );
  }

  Widget _buildDesign(BuildContext context, double size) {
    switch (widget.designStyle) {
      case PlayerDesignStyle.classic:
        return _ClassicCover(
          track: widget.track,
          size: size,
          radius: 14,
          heroTag: widget.heroTag,
        );

      case PlayerDesignStyle.minimal:
        return _ClassicCover(
          track: widget.track,
          size: size * 0.94,
          radius: 10,
          subtleShadow: true,
          heroTag: widget.heroTag,
        );

      case PlayerDesignStyle.fullscreenCover:
        return _ClassicCover(
          track: widget.track,
          size: size * 1.04,
          radius: 18,
          heroTag: widget.heroTag,
        );

      case PlayerDesignStyle.vinyl:
        return _SpinningVinyl(
          track: widget.track,
          size: size,
          spinController: _spinController,
          accentColor: widget.accentColor,
        );

      case PlayerDesignStyle.compactDisc:
        return _SpinningCompactDisc(
          track: widget.track,
          size: size,
          spinController: _spinController,
          accentColor: widget.accentColor,
        );

      case PlayerDesignStyle.retroCassette:
        return _RetroCassetteDeck(
          track: widget.track,
          width: size,
          spinController: _spinController,
          accentColor: widget.accentColor,
        );

      case PlayerDesignStyle.amoled:
        return Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: widget.accentColor.withAlpha(110),
              width: 1.5,
            ),
          ),
          child: TrackCover(
            coverPath: widget.track.coverPath,
            size: size * 0.92,
            borderRadius: 10,
            iconSize: 64,
            heroTag: widget.heroTag,
          ),
        );

      case PlayerDesignStyle.translucentGlass:
        return ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: BackdropFilter(
            filter: widget.reduceMotion
                ? ImageFilter.blur(sigmaX: 0, sigmaY: 0)
                : ImageFilter.blur(sigmaX: 14, sigmaY: 14),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white.withAlpha(24),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white.withAlpha(48)),
              ),
              child: TrackCover(
                coverPath: widget.track.coverPath,
                size: size * 0.86,
                borderRadius: 14,
                iconSize: 60,
                heroTag: widget.heroTag,
              ),
            ),
          ),
        );

      case PlayerDesignStyle.floatingCover:
        return AnimatedScale(
          scale: widget.isPlaying ? 1.0 : 0.92,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: widget.accentColor.withAlpha(90),
                  blurRadius: 34,
                  offset: const Offset(0, 18),
                ),
              ],
            ),
            child: TrackCover(
              coverPath: widget.track.coverPath,
              size: size * 0.94,
              borderRadius: 18,
              iconSize: 64,
              heroTag: widget.heroTag,
            ),
          ),
        );

      case PlayerDesignStyle.albumCarousel:
        return Stack(
          alignment: Alignment.center,
          children: [
            Transform.translate(
              offset: const Offset(-26, 8),
              child: Transform.rotate(
                angle: -0.07,
                child: Opacity(
                  opacity: 0.35,
                  child: TrackCover(
                    coverPath: widget.track.coverPath,
                    size: size * 0.78,
                    borderRadius: 12,
                  ),
                ),
              ),
            ),
            Transform.translate(
              offset: const Offset(26, 8),
              child: Transform.rotate(
                angle: 0.07,
                child: Opacity(
                  opacity: 0.35,
                  child: TrackCover(
                    coverPath: widget.track.coverPath,
                    size: size * 0.78,
                    borderRadius: 12,
                  ),
                ),
              ),
            ),
            _ClassicCover(
              track: widget.track,
              size: size * 0.88,
              radius: 14,
              heroTag: widget.heroTag,
            ),
          ],
        );

      case PlayerDesignStyle.visualizer:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _ClassicCover(
              track: widget.track,
              size: size * 0.72,
              radius: 14,
              heroTag: widget.heroTag,
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: size,
              child: MusicVisualizerWidget(
                prefs: widget.visualizerPrefs.copyWith(enabled: true),
                isPlaying: widget.isPlaying,
                accentColor: widget.accentColor,
                reduceMotion: widget.reduceMotion,
                heightOverride: 56,
              ),
            ),
          ],
        );

      case PlayerDesignStyle.lyricsFocused:
        return GestureDetector(
          onTap: widget.onOpenLyrics,
          child: Container(
            width: size,
            height: size * 0.95,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.black.withAlpha(85),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withAlpha(32)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    TrackCover(
                      coverPath: widget.track.coverPath,
                      size: 44,
                      borderRadius: 8,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.track.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            widget.track.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.lyrics_outlined,
                      color: Colors.white70,
                      size: 20,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: Center(
                    child: Text(
                      widget.lyricsPreviewText ??
                          'Toca aquí para abrir, importar o editar la letra de esta canción.',
                      maxLines: 7,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        height: 1.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
    }
  }
}

class _ClassicCover extends StatelessWidget {
  const _ClassicCover({
    required this.track,
    required this.size,
    required this.radius,
    this.subtleShadow = false,
    this.heroTag,
  });

  final Track track;
  final double size;
  final double radius;
  final bool subtleShadow;
  final Object? heroTag;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(subtleShadow ? 55 : 90),
            blurRadius: subtleShadow ? 18 : 28,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: TrackCover(
        coverPath: track.coverPath,
        size: size,
        borderRadius: radius,
        iconSize: size * 0.25,
        heroTag: heroTag,
      ),
    );
  }
}

class _SpinningVinyl extends StatelessWidget {
  const _SpinningVinyl({
    required this.track,
    required this.size,
    required this.spinController,
    required this.accentColor,
  });

  final Track track;
  final double size;
  final AnimationController spinController;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: RotationTransition(
        turns: spinController,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const RadialGradient(
              colors: [
                Color(0xFF1F2026),
                Color(0xFF0C0D10),
                Color(0xFF1A1C22),
                Color(0xFF090A0D),
              ],
              stops: [0.35, 0.52, 0.78, 1.0],
            ),
            border: Border.all(color: Colors.white.withAlpha(24), width: 2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(120),
                blurRadius: 26,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              ClipOval(
                child: TrackCover(
                  coverPath: track.coverPath,
                  size: size * 0.52,
                  borderRadius: 999,
                  iconSize: 40,
                ),
              ),
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF0B0C0E),
                  border: Border.all(color: accentColor, width: 2),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SpinningCompactDisc extends StatelessWidget {
  const _SpinningCompactDisc({
    required this.track,
    required this.size,
    required this.spinController,
    required this.accentColor,
  });

  final Track track;
  final double size;
  final AnimationController spinController;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: RotationTransition(
        turns: spinController,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: SweepGradient(
              colors: [
                Colors.white.withAlpha(190),
                accentColor.withAlpha(130),
                Colors.white.withAlpha(210),
                Colors.blueGrey.shade200,
                Colors.white.withAlpha(190),
              ],
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(90),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              ClipOval(
                child: TrackCover(
                  coverPath: track.coverPath,
                  size: size * 0.86,
                  borderRadius: 999,
                  iconSize: 48,
                ),
              ),
              Container(
                width: size * 0.22,
                height: size * 0.22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withAlpha(185),
                  border: Border.all(color: Colors.black26, width: 1.5),
                ),
                child: Center(
                  child: Container(
                    width: size * 0.09,
                    height: size * 0.09,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: Color(0xFF14151A),
                    ),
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

class _RetroCassetteDeck extends StatelessWidget {
  const _RetroCassetteDeck({
    required this.track,
    required this.width,
    required this.spinController,
    required this.accentColor,
  });

  final Track track;
  final double width;
  final AnimationController spinController;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final height = width * 0.66;
    return Container(
      width: width,
      height: height,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1B1D24),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withAlpha(36), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(105),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: accentColor.withAlpha(210),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              '${track.artist} — ${track.title}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFF0E0F13),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.white12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _CassetteReel(controller: spinController),
                TrackCover(
                  coverPath: track.coverPath,
                  size: 46,
                  borderRadius: 6,
                ),
                _CassetteReel(controller: spinController),
              ],
            ),
          ),
          const Spacer(),
          const Text(
            'REDDY CHROME · C-90',
            style: TextStyle(
              color: Colors.white54,
              fontSize: 10,
              letterSpacing: 1.4,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _CassetteReel extends StatelessWidget {
  const _CassetteReel({required this.controller});
  final AnimationController controller;

  @override
  Widget build(BuildContext context) {
    return RotationTransition(
      turns: controller,
      child: CustomPaint(size: const Size(38, 38), painter: _ReelPainter()),
    );
  }
}

class _ReelPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2;
    canvas.drawCircle(
      center,
      r - 2,
      Paint()
        ..color = Colors.white70
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
    final toothPaint = Paint()
      ..color = Colors.white70
      ..strokeWidth = 2;
    for (var i = 0; i < 6; i++) {
      final a = i * math.pi / 3;
      canvas.drawLine(
        Offset(center.dx + math.cos(a) * 6, center.dy + math.sin(a) * 6),
        Offset(
          center.dx + math.cos(a) * (r - 5),
          center.dy + math.sin(a) * (r - 5),
        ),
        toothPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
