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

  Future<ScanProgress> scanAllFolders({
    bool forceFullRescan = false,
    int minDurationSeconds = 0,
    int minFileSizeKb = 0,
    bool hideVoiceNotesAndRingtones = false,
    required void Function(ScanProgress progress) onProgress,
  }) async {
    final folders = await _foldersDao.getAllFolders();
    final existingTracks = await _tracksDao.getAllTracks();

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

    await _tracksDao.upsertScannedTracks(companionsToUpsert);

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
    final cacheRoot = await getApplicationCacheDirectory();
    final cacheDir = Directory(p.join(cacheRoot.path, 'cover_cache'));
    if (!await cacheDir.exists()) {
      await cacheDir.create(recursive: true);
    }
    try {
      final supportDir = await getApplicationSupportDirectory();
      final legacyDir = Directory(p.join(supportDir.path, 'cover_cache'));
      if (await legacyDir.exists()) {
        await legacyDir.delete(recursive: true);
      }
    } catch (_) {}
    return cacheDir.path;
  }
}
