import 'dart:io';

import 'package:path/path.dart' as p;

import '../../../core/database/app_database.dart';
import '../../../core/database/daos/lyrics_dao.dart';

/// Una línea individual de letra (con timestamp opcional cuando proviene de LRC).
class LyricLine {
  const LyricLine({required this.text, this.timestamp});

  final String text;
  final Duration? timestamp;
}

/// Resultado real cargado desde SQLite, sidecar `.lrc`/`.txt` o metadatos embebidos.
class LoadedLyrics {
  const LoadedLyrics({
    required this.rawText,
    required this.lines,
    required this.isSynced,
    required this.source,
    this.offsetMs = 0,
  });

  final String rawText;
  final List<LyricLine> lines;
  final bool isSynced;
  final String source;
  final int offsetMs;

  bool get isEmpty => rawText.trim().isEmpty;

  /// Devuelve el índice de la línea activa para [position], aplicando [offsetMs].
  int activeLineIndex(Duration position) {
    if (!isSynced || lines.isEmpty) return -1;
    final adjustedMs = position.inMilliseconds + offsetMs;
    var active = -1;
    for (var i = 0; i < lines.length; i++) {
      final ts = lines[i].timestamp;
      if (ts != null && ts.inMilliseconds <= adjustedMs) {
        active = i;
      } else if (ts != null && ts.inMilliseconds > adjustedMs) {
        break;
      }
    }
    return active;
  }
}

/// Servicio local de letras: lee SQLite, archivos `.lrc`, `.txt` y tags embebidos.
/// Nunca inventa ni muestra letras falsas cuando no existen.
abstract final class LyricsService {
  static final RegExp _lrcTagRegex = RegExp(
    r'\[(\d{1,2}):(\d{2})(?:[.:](\d{1,3}))?\]',
  );

  static Future<LoadedLyrics?> loadForTrack({
    required Track track,
    required LyricsDao lyricsDao,
  }) async {
    // 1. Letra guardada / editada / importada por el usuario en SQLite.
    final stored = await lyricsDao.getForTrack(track.id);
    if (stored != null && stored.content.trim().isNotEmpty) {
      return parse(stored.content, source: 'saved', offsetMs: stored.offsetMs);
    }

    // 2. Archivo local junto al audio (.lrc primero, luego .txt).
    final audioPath = track.filePath;
    if (audioPath != null && audioPath.isNotEmpty) {
      final base = p.withoutExtension(audioPath);
      for (final ext in const ['.lrc', '.LRC', '.txt', '.TXT']) {
        final candidate = File('$base$ext');
        try {
          if (await candidate.exists()) {
            final text = await candidate.readAsString();
            if (text.trim().isNotEmpty) {
              return parse(text, source: ext.toLowerCase().substring(1));
            }
          }
        } catch (_) {}
      }
    }

    // 3. Letras embebidas en los metadatos del archivo (USLT / LYRICS).
    final embedded = track.embeddedLyrics;
    if (embedded != null && embedded.trim().isNotEmpty) {
      return parse(embedded, source: 'embedded');
    }

    return null;
  }

  /// Parsea texto LRC sincronizado o texto plano TXT.
  static LoadedLyrics parse(
    String rawText, {
    String source = 'manual',
    int offsetMs = 0,
  }) {
    final normalized = rawText.replaceAll('\r\n', '\n').trim();
    if (normalized.isEmpty) {
      return LoadedLyrics(
        rawText: '',
        lines: const [],
        isSynced: false,
        source: source,
        offsetMs: offsetMs,
      );
    }

    final rawLines = normalized.split('\n');
    final syncedLines = <LyricLine>[];
    final plainLines = <LyricLine>[];
    var parsedOffset = offsetMs;

    for (final rawLine in rawLines) {
      final trimmed = rawLine.trim();
      if (trimmed.isEmpty) continue;

      // Metadato LRC [offset:+/-ms]
      final offsetMatch = RegExp(
        r'^\[offset:\s*([+-]?\d+)\s*\]$',
        caseSensitive: false,
      ).firstMatch(trimmed);
      if (offsetMatch != null && offsetMs == 0) {
        parsedOffset = int.tryParse(offsetMatch.group(1) ?? '') ?? 0;
        continue;
      }

      // Otros metadatos LRC como [ar:], [ti:], [al:], [by:]
      if (RegExp(
        r'^\[(ar|ti|al|by|au|re|ve):.*\]$',
        caseSensitive: false,
      ).hasMatch(trimmed)) {
        continue;
      }

      final matches = _lrcTagRegex.allMatches(trimmed).toList();
      if (matches.isNotEmpty) {
        final lyricText = trimmed.replaceAll(_lrcTagRegex, '').trim();
        for (final m in matches) {
          final minutes = int.parse(m.group(1)!);
          final seconds = int.parse(m.group(2)!);
          final fracRaw = m.group(3) ?? '0';
          final millis = fracRaw.length == 3
              ? int.parse(fracRaw)
              : (fracRaw.length == 2
                    ? int.parse(fracRaw) * 10
                    : int.parse(fracRaw) * 100);
          syncedLines.add(
            LyricLine(
              text: lyricText.isEmpty ? '♪' : lyricText,
              timestamp: Duration(
                minutes: minutes,
                seconds: seconds,
                milliseconds: millis,
              ),
            ),
          );
        }
      } else {
        plainLines.add(LyricLine(text: trimmed));
      }
    }

    if (syncedLines.isNotEmpty) {
      syncedLines.sort((a, b) => a.timestamp!.compareTo(b.timestamp!));
      return LoadedLyrics(
        rawText: normalized,
        lines: syncedLines,
        isSynced: true,
        source: source,
        offsetMs: parsedOffset,
      );
    }

    return LoadedLyrics(
      rawText: normalized,
      lines: plainLines,
      isSynced: false,
      source: source,
      offsetMs: offsetMs,
    );
  }
}
