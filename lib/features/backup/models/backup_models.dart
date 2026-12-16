import 'dart:typed_data';

enum BackupImportMode {
  merge(
    'Fusionar',
    'Combina playlists, favoritos e historial de Reddy Pulse con este dispositivo sin duplicar canciones ni reproducciones.',
  ),

  replace(
    'Reemplazar',
    'Ideal para un equipo nuevo: reemplaza tus playlists e historial con el backup y revincula archivos locales coincidentes.',
  );

  const BackupImportMode(this.title, this.description);

  final String title;
  final String description;
}

class BackupExportResult {
  const BackupExportResult({
    required this.zipBytes,
    required this.suggestedFileName,
    required this.tracksCount,
    required this.playlistsCount,
    required this.eventsCount,
    required this.exportedAt,
  });

  final Uint8List zipBytes;
  final String suggestedFileName;
  final int tracksCount;
  final int playlistsCount;
  final int eventsCount;
  final DateTime exportedAt;
}

class BackupImportSummary {
  const BackupImportSummary({
    required this.mode,
    required this.relinkedCount,
    required this.pendingRelinkCount,
    required this.playlistsImportedCount,
    required this.eventsImportedCount,
    required this.eventsSkippedDuplicateCount,
    this.sourceDeviceType,
  });

  final BackupImportMode mode;

  final int relinkedCount;

  final int pendingRelinkCount;

  final int playlistsImportedCount;
  final int eventsImportedCount;
  final int eventsSkippedDuplicateCount;
  final String? sourceDeviceType;
}
