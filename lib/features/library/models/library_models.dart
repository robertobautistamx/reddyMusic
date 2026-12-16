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

String formatFileSizeBytes(int bytes) {
  if (bytes <= 0) return '—';
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  if (bytes < 1024 * 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }
  return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
}
