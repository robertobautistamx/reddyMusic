import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../../../core/database/app_database.dart';
import '../../library/models/library_models.dart';
import '../../playlists/models/playlist_models.dart';

/// Filtros horizontales disponibles cuando el usuario escribe en Buscar.
enum SearchResultFilter {
  all('Todo'),
  songs('Canciones'),
  artists('Artistas'),
  albums('Álbumes'),
  folders('Carpetas'),
  playlists('Playlists');

  const SearchResultFilter(this.label);
  final String label;
}

/// Resultado completo y ordenado por relevancia del motor de búsqueda inteligente.
class SmartSearchResults {
  const SmartSearchResults({
    this.tracks = const [],
    this.artists = const [],
    this.albums = const [],
    this.folders = const [],
    this.playlists = const [],
  });

  final List<Track> tracks;
  final List<ArtistSummary> artists;
  final List<AlbumSummary> albums;
  final List<FolderSummary> folders;
  final List<PlaylistSummary> playlists;

  bool get isEmpty =>
      tracks.isEmpty &&
      artists.isEmpty &&
      albums.isEmpty &&
      folders.isEmpty &&
      playlists.isEmpty;

  int get totalCount =>
      tracks.length +
      artists.length +
      albums.length +
      folders.length +
      playlists.length;
}

/// Motor de búsqueda offline inteligente:
/// - Ignora mayúsculas, minúsculas y acentos (`á→a`, `ñ→n`, `ü→u`, etc.).
/// - Tolera espacios adicionales y búsquedas combinadas (`artista + canción`).
/// - Prioriza coincidencias exactas y prefijos sobre coincidencias parciales.
/// - Tolera pequeños errores ortográficos mediante distancia de Levenshtein.
/// - Usa `compute` en bibliotecas grandes (> 350 pistas) para no bloquear la UI.
abstract final class SmartSearchEngine {
  static Future<SmartSearchResults> search({
    required String rawQuery,
    required List<Track> allTracks,
    required List<ArtistSummary> allArtists,
    required List<AlbumSummary> allAlbums,
    required List<FolderSummary> allFolders,
    required List<PlaylistSummary> allPlaylists,
  }) async {
    final normalized = normalizeForSearch(rawQuery);
    if (normalized.isEmpty) return const SmartSearchResults();

    // Para bibliotecas grandes ejecutamos el scoring de pistas en un Isolate.
    final matchedTracks = allTracks.length > 350
        ? await compute(
            _rankTracksIsolate,
            _TrackSearchPayload(query: normalized, tracks: allTracks),
          )
        : _rankTracksSync(normalized, allTracks);

    final matchedArtists = _rankByFields<ArtistSummary>(
      query: normalized,
      items: allArtists,
      primaryField: (a) => a.artist,
    );
    final matchedAlbums = _rankByFields<AlbumSummary>(
      query: normalized,
      items: allAlbums,
      primaryField: (a) => a.album,
      secondaryField: (a) => a.artist,
    );
    final matchedFolders = _rankByFields<FolderSummary>(
      query: normalized,
      items: allFolders,
      primaryField: (f) => f.folderName,
      secondaryField: (f) => f.folderPath,
    );
    final matchedPlaylists = _rankByFields<PlaylistSummary>(
      query: normalized,
      items: allPlaylists,
      primaryField: (pl) => pl.playlist.name,
      secondaryField: (pl) => pl.playlist.description,
    );

    return SmartSearchResults(
      tracks: matchedTracks,
      artists: matchedArtists,
      albums: matchedAlbums,
      folders: matchedFolders,
      playlists: matchedPlaylists,
    );
  }

  /// Normaliza texto: minúsculas, sin acentos/diacríticos y sin espacios extra.
  static String normalizeForSearch(String input) {
    final lower = input.toLowerCase().trim();
    if (lower.isEmpty) return '';

    final buffer = StringBuffer();
    var lastWasSpace = false;

    for (var i = 0; i < lower.length; i++) {
      final ch = lower[i];
      final folded = _foldChar(ch);
      if (folded == ' ') {
        if (!lastWasSpace && buffer.isNotEmpty) {
          buffer.write(' ');
          lastWasSpace = true;
        }
      } else {
        buffer.write(folded);
        lastWasSpace = false;
      }
    }

    return buffer.toString().trim();
  }

  static List<Track> _rankTracksIsolate(_TrackSearchPayload payload) {
    return _rankTracksSync(payload.query, payload.tracks);
  }

  static List<Track> _rankTracksSync(String normalizedQuery, List<Track> all) {
    final tokens = normalizedQuery
        .split(' ')
        .where((t) => t.isNotEmpty)
        .toList();
    if (tokens.isEmpty) return const [];

    final scored = <(Track, int)>[];
    for (final track in all) {
      final nTitle = normalizeForSearch(track.title);
      final nArtist = normalizeForSearch(track.artist);
      final nAlbum = normalizeForSearch(track.album);
      final nFolder = track.filePath != null
          ? normalizeForSearch(p.basename(p.dirname(track.filePath!)))
          : '';
      final combined = '$nTitle $nArtist $nAlbum $nFolder';

      final score = _scoreCandidate(
        fullQuery: normalizedQuery,
        tokens: tokens,
        primary: nTitle,
        secondary: nArtist,
        combined: combined,
      );

      if (score > 0) {
        scored.add((track, score));
      }
    }

    scored.sort((a, b) {
      final cmp = b.$2.compareTo(a.$2);
      if (cmp != 0) return cmp;
      return a.$1.title.toLowerCase().compareTo(b.$1.title.toLowerCase());
    });

    return scored.map((e) => e.$1).toList();
  }

  static List<T> _rankByFields<T>({
    required String query,
    required List<T> items,
    required String Function(T item) primaryField,
    String Function(T item)? secondaryField,
  }) {
    final tokens = query.split(' ').where((t) => t.isNotEmpty).toList();
    if (tokens.isEmpty) return const [];

    final scored = <(T, int)>[];
    for (final item in items) {
      final primary = normalizeForSearch(primaryField(item));
      final secondary = secondaryField != null
          ? normalizeForSearch(secondaryField(item))
          : '';
      final combined = secondary.isEmpty ? primary : '$primary $secondary';

      final score = _scoreCandidate(
        fullQuery: query,
        tokens: tokens,
        primary: primary,
        secondary: secondary,
        combined: combined,
      );
      if (score > 0) {
        scored.add((item, score));
      }
    }

    scored.sort((a, b) => b.$2.compareTo(a.$2));
    return scored.map((e) => e.$1).toList();
  }

  static int _scoreCandidate({
    required String fullQuery,
    required List<String> tokens,
    required String primary,
    required String secondary,
    required String combined,
  }) {
    if (primary == fullQuery) return 1000;
    if (secondary == fullQuery) return 900;
    if (primary.startsWith(fullQuery)) return 820;
    if (secondary.startsWith(fullQuery)) return 760;
    if (primary.contains(fullQuery)) return 680;
    if (combined.contains(fullQuery)) return 620;

    // Búsqueda combinada por tokens (ej. "luna alba" o errores ortográficos leves).
    final words = combined.split(' ').where((w) => w.isNotEmpty).toList();
    var totalScore = 0;

    for (final token in tokens) {
      if (primary.contains(token)) {
        totalScore += primary.startsWith(token) ? 180 : 140;
      } else if (secondary.contains(token)) {
        totalScore += secondary.startsWith(token) ? 150 : 120;
      } else if (combined.contains(token)) {
        totalScore += 95;
      } else if (token.length >= 4) {
        // Tolerancia a pequeños errores ortográficos (Levenshtein acotado).
        final maxEdits = token.length >= 7 ? 2 : 1;
        var matchedFuzzy = false;
        for (final word in words) {
          if ((word.length - token.length).abs() > maxEdits) continue;
          final dist = _levenshtein(token, word, maxDistance: maxEdits);
          if (dist <= maxEdits) {
            totalScore += dist == 1 ? 65 : 40;
            matchedFuzzy = true;
            break;
          }
        }
        if (!matchedFuzzy) return 0;
      } else {
        return 0;
      }
    }

    return totalScore;
  }

  /// Distancia de Levenshtein con corte temprano para alto rendimiento.
  static int _levenshtein(String a, String b, {required int maxDistance}) {
    if (a == b) return 0;
    final lenA = a.length;
    final lenB = b.length;
    if ((lenA - lenB).abs() > maxDistance) return maxDistance + 1;

    var prev = List<int>.generate(lenB + 1, (i) => i);
    var curr = List<int>.filled(lenB + 1, 0);

    for (var i = 1; i <= lenA; i++) {
      curr[0] = i;
      var rowMin = curr[0];
      final codeA = a.codeUnitAt(i - 1);

      for (var j = 1; j <= lenB; j++) {
        final cost = codeA == b.codeUnitAt(j - 1) ? 0 : 1;
        final del = prev[j] + 1;
        final ins = curr[j - 1] + 1;
        final sub = prev[j - 1] + cost;
        final val = math.min(math.min(del, ins), sub);
        curr[j] = val;
        if (val < rowMin) rowMin = val;
      }

      if (rowMin > maxDistance) return maxDistance + 1;
      final tmp = prev;
      prev = curr;
      curr = tmp;
    }

    return prev[lenB];
  }

  static String _foldChar(String ch) {
    return switch (ch) {
      'á' || 'à' || 'ä' || 'â' || 'ã' || 'å' => 'a',
      'é' || 'è' || 'ë' || 'ê' => 'e',
      'í' || 'ì' || 'ï' || 'î' => 'i',
      'ó' || 'ò' || 'ö' || 'ô' || 'õ' => 'o',
      'ú' || 'ù' || 'ü' || 'û' => 'u',
      'ñ' => 'n',
      'ç' => 'c',
      'ý' || 'ÿ' => 'y',
      '\t' || '\n' || '\r' || '-' || '_' => ' ',
      _ => ch,
    };
  }
}

class _TrackSearchPayload {
  const _TrackSearchPayload({required this.query, required this.tracks});

  final String query;
  final List<Track> tracks;
}
