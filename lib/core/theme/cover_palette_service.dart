import 'dart:collection';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Paleta cromática extraída de la carátula de una canción con cálculo automático
/// de contraste WCAG (>= 4.5:1 para texto normal) para legibilidad garantizada.
class CoverPalette {
  const CoverPalette({
    required this.dominant,
    required this.vibrant,
    required this.muted,
    required this.onDominant,
  });

  final Color dominant;
  final Color vibrant;
  final Color muted;
  final Color onDominant;

  Color get darkMuted => Color.lerp(muted, Colors.black, 0.45)!;

  static CoverPalette fromFallback(ColorScheme scheme) {
    return CoverPalette(
      dominant: scheme.primary,
      vibrant: scheme.primary,
      muted: scheme.surfaceContainerHigh,
      onDominant: bestOnColor(scheme.primary),
    );
  }

  /// Calcula si blanco o negro oscuro ofrece mayor relación de contraste WCAG.
  static Color bestOnColor(Color background) {
    final whiteContrast = contrastRatio(Colors.white, background);
    final darkContrast = contrastRatio(const Color(0xFF111114), background);
    return whiteContrast >= darkContrast
        ? Colors.white
        : const Color(0xFF111114);
  }

  /// Relación de contraste WCAG 2.1 entre dos colores (1.0 a 21.0).
  static double contrastRatio(Color a, Color b) {
    final l1 = a.computeLuminance();
    final l2 = b.computeLuminance();
    final lighter = math.max(l1, l2);
    final darker = math.min(l1, l2);
    return (lighter + 0.05) / (darker + 0.05);
  }

  /// Ajusta luminosidad de un acento para que tenga contraste legible sobre [surface].
  static Color ensureReadableAccent(Color accent, Color surface) {
    if (contrastRatio(accent, surface) >= 3.2) return accent;
    final hsl = HSLColor.fromColor(accent);
    final isDarkSurface = surface.computeLuminance() < 0.35;
    final targetL = isDarkSurface
        ? math.max(hsl.lightness, 0.65)
        : math.min(hsl.lightness, 0.38);
    return hsl.withLightness(targetL.clamp(0.18, 0.82)).toColor();
  }
}

/// Extractor ligero y cacheado de colores dominantes/vibrantes desde carátulas en disco.
///
/// Decodifica una miniatura de 32×32 px mediante `dart:ui` (< 2 ms) sin paquetes
/// nativos extra y mantiene una caché LRU en memoria para transiciones suaves.
class CoverPaletteService {
  static final LinkedHashMap<String, CoverPalette> _cache = LinkedHashMap();
  static const int _maxCacheEntries = 128;

  static CoverPalette? getCached(String? coverPath) {
    if (coverPath == null || coverPath.isEmpty) return null;
    final hit = _cache.remove(coverPath);
    if (hit != null) {
      _cache[coverPath] = hit;
    }
    return hit;
  }

  /// Extrae (o lee de caché) la paleta dominante de [coverPath].
  static Future<CoverPalette?> extractFromPath(String? coverPath) async {
    if (coverPath == null || coverPath.isEmpty) return null;
    final cached = getCached(coverPath);
    if (cached != null) return cached;

    try {
      final file = File(coverPath);
      if (!await file.exists()) return null;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) return null;

      final codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: 32,
        targetHeight: 32,
      );
      final frame = await codec.getNextFrame();
      final byteData = await frame.image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      frame.image.dispose();
      codec.dispose();
      if (byteData == null) return null;

      final palette = _analyzeRgbaPixels(byteData.buffer.asUint8List());
      if (palette != null) {
        if (_cache.length >= _maxCacheEntries) {
          _cache.remove(_cache.keys.first);
        }
        _cache[coverPath] = palette;
      }
      return palette;
    } catch (_) {
      return null;
    }
  }

  static CoverPalette? _analyzeRgbaPixels(List<int> rgba) {
    if (rgba.length < 4) return null;

    // Agrupamos píxeles en cubos cuantizados de 5 bits por canal (32x32x32).
    final buckets = <int, _ColorBucket>{};
    for (var i = 0; i + 3 < rgba.length; i += 4) {
      final a = rgba[i + 3];
      if (a < 180) continue;
      final r = rgba[i];
      final g = rgba[i + 1];
      final b = rgba[i + 2];

      final key = ((r >> 3) << 10) | ((g >> 3) << 5) | (b >> 3);
      final bucket = buckets.putIfAbsent(key, _ColorBucket.new);
      bucket.count++;
      bucket.rSum += r;
      bucket.gSum += g;
      bucket.bSum += b;
    }

    if (buckets.isEmpty) return null;

    Color? bestDominant;
    double bestDominantScore = -1;

    Color? bestVibrant;
    double bestVibrantScore = -1;

    Color? bestMuted;
    double bestMutedScore = -1;

    for (final bucket in buckets.values) {
      final color = Color.fromARGB(
        255,
        (bucket.rSum / bucket.count).round().clamp(0, 255),
        (bucket.gSum / bucket.count).round().clamp(0, 255),
        (bucket.bSum / bucket.count).round().clamp(0, 255),
      );
      final hsl = HSLColor.fromColor(color);
      final weight = bucket.count.toDouble();

      // Puntuación equilibrada para color dominante (evita blancos/negros puros).
      final lightnessQuality = 1.0 - (hsl.lightness - 0.42).abs() * 1.4;
      final domScore =
          weight *
          (0.45 + hsl.saturation * 0.8) *
          lightnessQuality.clamp(0.15, 1.0);
      if (domScore > bestDominantScore) {
        bestDominantScore = domScore;
        bestDominant = color;
      }

      // Color vibrante para acentos y controles.
      final vibLightness = 1.0 - (hsl.lightness - 0.52).abs() * 1.6;
      final vibScore =
          math.sqrt(weight) *
          (hsl.saturation * hsl.saturation + 0.08) *
          vibLightness.clamp(0.1, 1.0);
      if (vibScore > bestVibrantScore) {
        bestVibrantScore = vibScore;
        bestVibrant = color;
      }

      // Color suave/oscuro para fondos inmersivos.
      final mutedLightness = 1.0 - (hsl.lightness - 0.24).abs() * 1.5;
      final mutedScore =
          weight *
          (0.6 + (1.0 - hsl.saturation) * 0.4) *
          mutedLightness.clamp(0.1, 1.0);
      if (mutedScore > bestMutedScore) {
        bestMutedScore = mutedScore;
        bestMuted = color;
      }
    }

    final dominant = bestDominant ?? const Color(0xFFE03E36);
    final vibrant = bestVibrant ?? dominant;
    final muted = bestMuted ?? dominant;

    return CoverPalette(
      dominant: dominant,
      vibrant: vibrant,
      muted: muted,
      onDominant: CoverPalette.bestOnColor(dominant),
    );
  }
}

class _ColorBucket {
  int count = 0;
  int rSum = 0;
  int gSum = 0;
  int bSum = 0;
}
