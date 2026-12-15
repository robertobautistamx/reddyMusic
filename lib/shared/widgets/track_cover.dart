import 'dart:collection';
import 'dart:io';

import 'package:flutter/material.dart';

/// Muestra la carátula en caché de una pista o un placeholder limpio cuando
/// la canción no tiene portada incrustada o la imagen ya no está en disco.
///
/// Optimizado para scroll a 60/120 fps:
/// - Evita llamadas síncronas `File.existsSync()` en cada `build()`.
/// - Usa `cacheWidth` / `cacheHeight` limitados y `gaplessPlayback: true`
///   para evitar parpadeos al cambiar de canción o reciclar filas.
class TrackCover extends StatelessWidget {
  const TrackCover({
    super.key,
    this.coverPath,
    this.size = 48,
    this.borderRadius = 10,
    this.iconSize,
    this.heroTag,
  });

  final String? coverPath;
  final double size;
  final double borderRadius;
  final double? iconSize;
  final Object? heroTag;

  /// Caché en memoria acotada de rutas fallidas para no reintentar lectura I/O
  /// en cada rebuild cuando un archivo en caché ya no existe.
  static final LinkedHashSet<String> _knownMissingPaths = LinkedHashSet();

  static void invalidatePath(String path) => _knownMissingPaths.remove(path);

  static void _markMissing(String path) {
    if (_knownMissingPaths.length > 512) {
      _knownMissingPaths.remove(_knownMissingPaths.first);
    }
    _knownMissingPaths.add(path);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final path = coverPath;
    final shouldTryFile =
        path != null && path.isNotEmpty && !_knownMissingPaths.contains(path);

    final dpr = MediaQuery.devicePixelRatioOf(context);
    final decodePx = (size * dpr).round().clamp(48, 720);

    Widget artwork = ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: SizedBox(
        width: size,
        height: size,
        child: shouldTryFile
            ? Image.file(
                File(path),
                fit: BoxFit.cover,
                gaplessPlayback: true,
                filterQuality: FilterQuality.medium,
                cacheWidth: decodePx,
                errorBuilder: (_, _, _) {
                  _markMissing(path);
                  return _PlaceholderArt(
                    colorScheme: colorScheme,
                    iconSize: iconSize ?? size * 0.44,
                  );
                },
              )
            : _PlaceholderArt(
                colorScheme: colorScheme,
                iconSize: iconSize ?? size * 0.44,
              ),
      ),
    );

    if (heroTag != null) {
      artwork = Hero(tag: heroTag!, child: artwork);
    }

    return artwork;
  }
}

class _PlaceholderArt extends StatelessWidget {
  const _PlaceholderArt({required this.colorScheme, required this.iconSize});

  final ColorScheme colorScheme;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            colorScheme.surfaceContainerHighest,
            colorScheme.primaryContainer.withAlpha(175),
          ],
        ),
      ),
      child: Center(
        child: Icon(
          Icons.music_note_rounded,
          size: iconSize,
          color: colorScheme.onPrimaryContainer.withAlpha(220),
        ),
      ),
    );
  }
}
