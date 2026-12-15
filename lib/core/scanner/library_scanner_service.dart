import 'dart:io';

import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../database/app_database.dart';
import '../database/daos/music_folders_dao.dart';
import '../database/daos/tracks_dao.dart';
import 'android_media_store_bridge.dart';
import 'scanner_isolate.dart';
import 'scanner_models.dart';

/// Servicio coordinador que une el escaneo en Isolate con la base de datos SQLite.
///
/// Responsabilidades:
/// 1. Preparar la carpeta de caché de carátulas en disco.
/// 2. Enviar una fotografía ligera de las pistas existentes al Isolate.
/// 3. Revincular automáticamente pistas movidas si coincide su `partialHash`.
/// 4. Guardar pistas nuevas/actualizadas en un solo `batch` SQLite.
/// 5. Marcar como `isMissing = true` los archivos eliminados del disco sin
///    perder playlists ni historial del Wrapped.
class LibraryScannerService {
  LibraryScannerService({
    required MusicFoldersDao foldersDao,
    required TracksDao tracksDao,
    AndroidMediaStoreBridge? androidMediaStoreBridge,
    Future<String> Function()? coverCacheDirResolver,
  }) : _foldersDao = foldersDao,
       _tracksDao = tracksDao,
       _androidMediaStoreBridge =
           androidMediaStoreBridge ?? const AndroidMediaStoreBridge(),
       _coverCacheDirResolver =
           coverCacheDirResolver ?? _defaultCoverCacheDirResolver;

  final MusicFoldersDao _foldersDao;
  final TracksDao _tracksDao;
  final AndroidMediaStoreBridge _androidMediaStoreBridge;
  final Future<String> Function() _coverCacheDirResolver;

  static const _uuid = Uuid();

  /// Ejecuta el escaneo completo o incremental de todas las carpetas configuradas.
  Future<ScanProgress> scanAllFolders({
    bool forceFullRescan = false,
    int minDurationSeconds = 0,
    int minFileSizeKb = 0,
    bool hideVoiceNotesAndRingtones = false,
    required void Function(ScanProgress progress) onProgress,
  }) async {
    final folders = await _foldersDao.getAllFolders();
    final existingTracks = await _tracksDao.getAllTracks();

    // Si no hay carpetas configuradas, cualquier pista activa pasa a faltante.
    if (folders.isEmpty) {
      final activeIds = existingTracks
          .where((t) => !t.isMissing)
          .map((t) => t.id)
          .toList();
      await _tracksDao.markTracksAsMissing(activeIds);

      final result = ScanProgress(
        phase: ScanPhase.completed,
        totalFiles: 0,
        processedFiles: 0,
        missingCount: activeIds.length,
      );
      onProgress(result);
      return result;
    }

    final coverCacheDir = await _coverCacheDirResolver();

    // Mapa por ruta normalizada para el escaneo incremental en el Isolate.
    final existingByPath = <String, ExistingTrackSnapshot>{};
    for (final track in existingTracks) {
      final path = track.filePath;
      if (path != null && path.isNotEmpty) {
        existingByPath[p.normalize(path)] = ExistingTrackSnapshot(
          id: track.id,
          filePath: p.normalize(path),
          fileSize: track.fileSize,
          partialHash: track.partialHash,
          coverPath: track.coverPath,
          isMissing: track.isMissing,
        );
      }
    }

    final folderPaths = folders.map((f) => f.path).toList();
    final excludedFolders = await _foldersDao.getExcludedFolders();
    final excludedPaths = excludedFolders.map((f) => f.path).toList();

    // En Android consultamos además MediaStore dentro de las carpetas elegidas
    // para que Scoped Storage nunca oculte archivos de audio válidos.
    final mediaStorePaths = await _androidMediaStoreBridge.queryAudioFiles(
      folderPaths: folderPaths,
    );

    final isolateResult = await runLibraryScanInIsolate(
      folderPaths: folderPaths,
      excludedFolderPaths: excludedPaths,
      extraFilePaths: mediaStorePaths,
      coverCacheDir: coverCacheDir,
      existingByPath: existingByPath,
      forceFullRescan: forceFullRescan,
      minDurationSeconds: minDurationSeconds,
      minFileSizeKb: minFileSizeKb,
      hideVoiceNotesAndRingtones: hideVoiceNotesAndRingtones,
      onProgress:
          ({
            required ScanPhase phase,
            required int totalFiles,
            required int processedFiles,
            String? currentFileName,
          }) {
            onProgress(
              ScanProgress(
                phase: phase,
                totalFiles: totalFiles,
                processedFiles: processedFiles,
                currentFileName: currentFileName,
              ),
            );
          },
    );

    onProgress(
      ScanProgress(
        phase: ScanPhase.saving,
        totalFiles: isolateResult.totalDiscovered,
        processedFiles: isolateResult.totalDiscovered,
      ),
    );

    // Pistas candidatas a ser revinculadas por partialHash (faltantes o cuya ruta desapareció).
    final unmatchedByHash = <String, List<Track>>{};
    for (final track in existingTracks) {
      final normalizedPath = track.filePath != null
          ? p.normalize(track.filePath!)
          : null;
      final isGoneFromDisk =
          track.isMissing ||
          normalizedPath == null ||
          !isolateResult.discoveredPaths.contains(normalizedPath);

      final hash = track.partialHash;
      if (isGoneFromDisk && hash != null && hash.isNotEmpty) {
        unmatchedByHash.putIfAbsent(hash, () => []).add(track);
      }
    }

    final now = DateTime.now();
    final companionsToUpsert = <TracksCompanion>[];
    final relinkedTrackIds = <String>{};

    var addedCount = 0;
    var updatedCount = 0;
    var relinkedCount = 0;

    for (final scanned in isolateResult.parsedTracks) {
      String targetId;

      if (scanned.existingId != null) {
        targetId = scanned.existingId!;
        updatedCount++;
      } else {
        // ¿Coincide con una pista movida o faltante de un backup anterior?
        final candidates = unmatchedByHash[scanned.partialHash];
        if (candidates != null && candidates.isNotEmpty) {
          final matched = candidates.removeAt(0);
          targetId = matched.id;
          relinkedTrackIds.add(targetId);
          relinkedCount++;
        } else {
          targetId = _uuid.v4();
          addedCount++;
        }
      }

      // Dejamos `isFavorite`, `playCount` y `addedAt` como Value.absent() para
      // que en actualizaciones conserven intactos los datos del usuario.
      companionsToUpsert.add(
        TracksCompanion(
          id: Value(targetId),
          filePath: Value(scanned.filePath),
          fileName: Value(scanned.fileName),
          fileSize: Value(scanned.fileSize),
          partialHash: Value(scanned.partialHash),
          isMissing: const Value(false),
          title: Value(scanned.title),
          artist: Value(scanned.artist),
          album: Value(scanned.album),
          albumArtist: Value(scanned.albumArtist),
          genre: Value(scanned.genre),
          trackNumber: Value(scanned.trackNumber),
          discNumber: Value(scanned.discNumber),
          year: Value(scanned.year),
          durationMs: Value(scanned.durationMs),
          bitrate: Value(scanned.bitrate),
          sampleRate: Value(scanned.sampleRate),
          embeddedLyrics: Value(scanned.embeddedLyrics),
          fileModifiedAt: Value(scanned.fileModifiedAt),
          coverPath: Value(scanned.coverPath),
          updatedAt: Value(now),
        ),
      );
    }

    // Antes de insertar, limpiamos la ruta antigua de pistas revinculadas si
    // otra pista ocupara el mismo `filePath` único, y luego hacemos upsert en lote.
    await _tracksDao.upsertScannedTracks(companionsToUpsert);

    // Detectamos archivos que estaban activos pero ya no aparecen en disco.
    final missingIds = <String>[];
    for (final track in existingTracks) {
      if (track.isMissing) continue;
      if (relinkedTrackIds.contains(track.id)) continue;

      final normalizedPath = track.filePath != null
          ? p.normalize(track.filePath!)
          : null;
      if (normalizedPath == null ||
          !isolateResult.discoveredPaths.contains(normalizedPath)) {
        missingIds.add(track.id);
      }
    }

    await _tracksDao.markTracksAsMissing(missingIds);
    await _foldersDao.markFoldersScanned(folders.map((f) => f.id), now);

    final completed = ScanProgress(
      phase: ScanPhase.completed,
      totalFiles: isolateResult.totalDiscovered,
      processedFiles: isolateResult.totalDiscovered,
      addedCount: addedCount,
      updatedCount: updatedCount,
      relinkedCount: relinkedCount,
      missingCount: missingIds.length,
    );
    onProgress(completed);
    return completed;
  }

  static Future<String> _defaultCoverCacheDirResolver() async {
    final supportDir = await getApplicationSupportDirectory();
    final cacheDir = Directory(p.join(supportDir.path, 'cover_cache'));
    if (!cacheDir.existsSync()) {
      await cacheDir.create(recursive: true);
    }
    return cacheDir.path;
  }
}
