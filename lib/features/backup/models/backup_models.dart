import 'dart:typed_data';

/// Estrategias disponibles al importar un backup portable `.zip`.
enum BackupImportMode {
  /// Combina lo escuchado y guardado entre PC y Celular sin duplicar pistas ni eventos.
  merge(
    'Fusionar',
    'Combina playlists, favoritos e historial del Wrapped con este dispositivo sin duplicar canciones ni reproducciones.',
  ),

  /// Pensado para un equipo nuevo: reemplaza playlists e historial usando el backup
  /// y revincula automáticamente cualquier archivo local que coincida.
  replace(
    'Reemplazar',
    'Ideal para un equipo nuevo: reemplaza tus playlists e historial con el backup y revincula archivos locales coincidentes.',
  );

  const BackupImportMode(this.title, this.description);

  final String title;
  final String description;
}

/// Resultado generado al exportar un backup `.zip` ligero.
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

/// Resumen post-importación mostrado al usuario tras cargar un backup `.zip`.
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

  /// Pistas del backup vinculadas automáticamente a archivos reales de este equipo.
  final int relinkedCount;

  /// Pistas del backup que no existen todavía en este equipo (pendientes de revincular).
  final int pendingRelinkCount;

  final int playlistsImportedCount;
  final int eventsImportedCount;
  final int eventsSkippedDuplicateCount;
  final String? sourceDeviceType;
}
