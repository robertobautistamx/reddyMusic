/// Opciones rápidas de ordenamiento (compatibles con versiones previas).
enum TrackSortOption {
  titleAsc('Nombre (A–Z)'),
  titleDesc('Nombre (Z–A)'),
  artistAsc('Artista'),
  albumAsc('Álbum'),
  durationDesc('Duración'),
  addedAtDesc('Fecha de agregado'),
  modifiedAtDesc('Fecha de modificación'),
  fileSizeDesc('Tamaño'),
  playCountDesc('Más reproducidas');

  const TrackSortOption(this.label);

  final String label;
}

/// Resumen agrupado de un álbum calculado directamente por SQLite.
class AlbumSummary {
  const AlbumSummary({
    required this.album,
    required this.artist,
    required this.trackCount,
    required this.totalDurationMs,
    this.coverPath,
    this.year,
  });

  final String album;
  final String artist;
  final int trackCount;
  final int totalDurationMs;
  final String? coverPath;
  final int? year;
}

/// Resumen agrupado de un artista calculado directamente por SQLite.
class ArtistSummary {
  const ArtistSummary({
    required this.artist,
    required this.trackCount,
    required this.albumCount,
    this.coverPath,
  });

  final String artist;
  final int trackCount;
  final int albumCount;
  final String? coverPath;
}

/// Resumen agrupado de un género musical.
class GenreSummary {
  const GenreSummary({
    required this.genre,
    required this.trackCount,
    this.coverPath,
  });

  final String genre;
  final int trackCount;
  final String? coverPath;
}

/// Resumen agrupado de una carpeta local que contiene canciones indexadas.
class FolderSummary {
  const FolderSummary({
    required this.folderPath,
    required this.folderName,
    required this.trackCount,
    this.coverPath,
  });

  final String folderPath;
  final String folderName;
  final int trackCount;
  final String? coverPath;
}

/// Formatea una duración en milisegundos como `mm:ss` o `h:mm:ss`.
String formatDurationMs(int durationMs) {
  if (durationMs <= 0) return '0:00';
  final totalSeconds = durationMs ~/ 1000;
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  final seconds = totalSeconds % 60;

  final secStr = seconds.toString().padLeft(2, '0');
  if (hours > 0) {
    final minStr = minutes.toString().padLeft(2, '0');
    return '$hours:$minStr:$secStr';
  }
  return '$minutes:$secStr';
}

/// Formatea un tamaño de archivo en bytes de forma legible (KB / MB / GB).
String formatFileSizeBytes(int bytes) {
  if (bytes <= 0) return '—';
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  if (bytes < 1024 * 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }
  return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
}
