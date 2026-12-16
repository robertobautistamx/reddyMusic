import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/database/app_database.dart';

class DuplicateTrackGroup {
  const DuplicateTrackGroup({
    required this.keyLabel,
    required this.tracks,
    required this.byHash,
  });

  final String keyLabel;
  final List<Track> tracks;
  final bool byHash;
}

class OrphanCacheFile {
  const OrphanCacheFile({required this.path, required this.sizeBytes});

  final String path;
  final int sizeBytes;
}

class LibraryMaintenanceReport {
  const LibraryMaintenanceReport({
    required this.duplicateGroups,
    required this.tracksWithoutCover,
    required this.orphanCacheFiles,
    required this.totalOrphanBytes,
  });

  final List<DuplicateTrackGroup> duplicateGroups;
  final List<Track> tracksWithoutCover;
  final List<OrphanCacheFile> orphanCacheFiles;
  final int totalOrphanBytes;

  int get duplicateExtraTracksCount =>
      duplicateGroups.fold<int>(0, (sum, g) => sum + (g.tracks.length - 1));
}

class CacheCleanupResult {
  const CacheCleanupResult({
    required this.deletedCount,
    required this.freedBytes,
  });

  final int deletedCount;
  final int freedBytes;
}

abstract final class LibraryMaintenanceService {
  static Future<Directory> _coverCacheDirectory() async {
    final supportDir = await getApplicationSupportDirectory();
    return Directory(p.join(supportDir.path, 'cover_cache'));
  }

  static String formatBytes(int bytes) {
    if (bytes <= 0) return '0 B';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  static String _normalize(String value) {
    return value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  }

  static Future<LibraryMaintenanceReport> analyzeLibrary(
    List<Track> activeTracks,
  ) async {
    final byHash = <String, List<Track>>{};
    final bySignature = <String, List<Track>>{};
    final tracksWithoutCover = <Track>[];
    final referencedCovers = <String>{};

    for (final track in activeTracks) {
      final cover = track.coverPath?.trim();
      if (cover == null || cover.isEmpty) {
        tracksWithoutCover.add(track);
      } else {
        referencedCovers.add(p.canonicalize(cover));
      }

      final hash = track.partialHash?.trim();
      if (hash != null && hash.isNotEmpty) {
        byHash.putIfAbsent(hash, () => <Track>[]).add(track);
      } else {
        final durationBucket = (track.durationMs / 3000).round();
        final sig =
            '${_normalize(track.title)}|${_normalize(track.artist)}|$durationBucket';
        bySignature.putIfAbsent(sig, () => <Track>[]).add(track);
      }
    }

    final duplicateGroups = <DuplicateTrackGroup>[];
    for (final entry in byHash.entries) {
      if (entry.value.length > 1) {
        final first = entry.value.first;
        duplicateGroups.add(
          DuplicateTrackGroup(
            keyLabel: '${first.title} · ${first.artist}',
            tracks: entry.value,
            byHash: true,
          ),
        );
      }
    }
    for (final entry in bySignature.entries) {
      if (entry.value.length > 1) {
        final first = entry.value.first;
        duplicateGroups.add(
          DuplicateTrackGroup(
            keyLabel: '${first.title} · ${first.artist}',
            tracks: entry.value,
            byHash: false,
          ),
        );
      }
    }

    final orphanCacheFiles = <OrphanCacheFile>[];
    var totalOrphanBytes = 0;

    final cacheDir = await _coverCacheDirectory();
    if (await cacheDir.exists()) {
      final normalizedRoot = p.canonicalize(cacheDir.path);
      await for (final entity in cacheDir.list(followLinks: false)) {
        if (entity is! File) continue;
        final canonical = p.canonicalize(entity.path);
        if (!p.isWithin(normalizedRoot, canonical)) continue;
        if (!referencedCovers.contains(canonical)) {
          try {
            final size = await entity.length();
            orphanCacheFiles.add(
              OrphanCacheFile(path: canonical, sizeBytes: size),
            );
            totalOrphanBytes += size;
          } catch (_) {}
        }
      }
    }

    return LibraryMaintenanceReport(
      duplicateGroups: duplicateGroups,
      tracksWithoutCover: tracksWithoutCover,
      orphanCacheFiles: orphanCacheFiles,
      totalOrphanBytes: totalOrphanBytes,
    );
  }

  static Future<CacheCleanupResult> cleanOrphanCoverCache(
    List<OrphanCacheFile> orphans,
  ) async {
    if (orphans.isEmpty) {
      return const CacheCleanupResult(deletedCount: 0, freedBytes: 0);
    }

    final cacheDir = await _coverCacheDirectory();
    final normalizedRoot = p.canonicalize(cacheDir.path);
    var deletedCount = 0;
    var freedBytes = 0;

    for (final orphan in orphans) {
      try {
        final canonical = p.canonicalize(orphan.path);
        if (!p.isWithin(normalizedRoot, canonical)) continue;
        final file = File(canonical);
        if (await file.exists()) {
          await file.delete();
          deletedCount++;
          freedBytes += orphan.sizeBytes;
        }
      } catch (_) {}
    }

    return CacheCleanupResult(
      deletedCount: deletedCount,
      freedBytes: freedBytes,
    );
  }
}
