import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import 'package:path/path.dart' as p;

import 'cover_cache.dart';
import 'partial_hash.dart';
import 'scanner_models.dart';

sealed class _WorkerMessage {
  const _WorkerMessage();
}

final class _ProgressMessage extends _WorkerMessage {
  const _ProgressMessage({
    required this.phase,
    required this.totalFiles,
    required this.processedFiles,
    this.currentFileName,
  });

  final ScanPhase phase;
  final int totalFiles;
  final int processedFiles;
  final String? currentFileName;
}

final class _ResultMessage extends _WorkerMessage {
  const _ResultMessage(this.result);
  final IsolateScanResult result;
}

final class _ErrorMessage extends _WorkerMessage {
  const _ErrorMessage(this.message);
  final String message;
}

class _WorkerArgs {
  const _WorkerArgs({
    required this.sendPort,
    required this.folderPaths,
    required this.excludedFolderPaths,
    required this.extraFilePaths,
    required this.coverCacheDir,
    required this.existingByPath,
    required this.forceFullRescan,
    required this.minDurationSeconds,
    required this.minFileSizeKb,
    required this.hideVoiceNotesAndRingtones,
  });

  final SendPort sendPort;
  final List<String> folderPaths;
  final List<String> excludedFolderPaths;
  final List<String> extraFilePaths;
  final String coverCacheDir;
  final Map<String, ExistingTrackSnapshot> existingByPath;
  final bool forceFullRescan;
  final int minDurationSeconds;
  final int minFileSizeKb;
  final bool hideVoiceNotesAndRingtones;
}

Future<IsolateScanResult> runLibraryScanInIsolate({
  required List<String> folderPaths,
  List<String> excludedFolderPaths = const [],
  List<String> extraFilePaths = const [],
  required String coverCacheDir,
  required Map<String, ExistingTrackSnapshot> existingByPath,
  required bool forceFullRescan,
  int minDurationSeconds = 0,
  int minFileSizeKb = 0,
  bool hideVoiceNotesAndRingtones = false,
  required void Function({
    required ScanPhase phase,
    required int totalFiles,
    required int processedFiles,
    String? currentFileName,
  })
  onProgress,
}) async {
  final receivePort = ReceivePort();
  final completer = Completer<IsolateScanResult>();

  final isolate = await Isolate.spawn<_WorkerArgs>(
    _scanWorkerEntryPoint,
    _WorkerArgs(
      sendPort: receivePort.sendPort,
      folderPaths: folderPaths,
      excludedFolderPaths: excludedFolderPaths,
      extraFilePaths: extraFilePaths,
      coverCacheDir: coverCacheDir,
      existingByPath: existingByPath,
      forceFullRescan: forceFullRescan,
      minDurationSeconds: minDurationSeconds,
      minFileSizeKb: minFileSizeKb,
      hideVoiceNotesAndRingtones: hideVoiceNotesAndRingtones,
    ),
    debugName: 'ReddyMusicScannerIsolate',
  );

  late final StreamSubscription<dynamic> subscription;
  subscription = receivePort.listen((dynamic rawMessage) {
    if (rawMessage is _ProgressMessage) {
      onProgress(
        phase: rawMessage.phase,
        totalFiles: rawMessage.totalFiles,
        processedFiles: rawMessage.processedFiles,
        currentFileName: rawMessage.currentFileName,
      );
    } else if (rawMessage is _ResultMessage) {
      if (!completer.isCompleted) {
        completer.complete(rawMessage.result);
      }
      subscription.cancel();
      receivePort.close();
      isolate.kill(priority: Isolate.immediate);
    } else if (rawMessage is _ErrorMessage) {
      if (!completer.isCompleted) {
        completer.completeError(Exception(rawMessage.message));
      }
      subscription.cancel();
      receivePort.close();
      isolate.kill(priority: Isolate.immediate);
    }
  });

  return completer.future;
}

void _scanWorkerEntryPoint(_WorkerArgs args) {
  final sendPort = args.sendPort;

  try {
    sendPort.send(
      const _ProgressMessage(
        phase: ScanPhase.discovering,
        totalFiles: 0,
        processedFiles: 0,
      ),
    );

    final discoveredFiles = <File>[];
    final discoveredPaths = <String>{};
    final normalizedExcluded = args.excludedFolderPaths
        .map((e) => p.normalize(e).toLowerCase())
        .toList();

    for (final rawFolder in args.folderPaths) {
      final dir = Directory(rawFolder);
      if (!dir.existsSync()) continue;

      _collectAudioFilesRecursively(
        directory: dir,
        results: discoveredFiles,
        seenPaths: discoveredPaths,
        excludedFoldersLower: normalizedExcluded,
        hideVoiceNotesAndRingtones: args.hideVoiceNotesAndRingtones,
      );
    }

    for (final rawPath in args.extraFilePaths) {
      final ext = p.extension(rawPath).toLowerCase();
      if (!kSupportedAudioExtensions.contains(ext)) continue;

      final normalizedPath = p.normalize(rawPath);
      if (_isPathExcluded(
        normalizedPath,
        normalizedExcluded,
        args.hideVoiceNotesAndRingtones,
      )) {
        continue;
      }

      if (discoveredPaths.add(normalizedPath)) {
        final file = File(normalizedPath);
        if (file.existsSync()) {
          discoveredFiles.add(file);
        }
      }
    }

    final totalFiles = discoveredFiles.length;
    final parsedTracks = <ScannedTrackPayload>[];
    var skippedUnchanged = 0;

    sendPort.send(
      _ProgressMessage(
        phase: ScanPhase.scanning,
        totalFiles: totalFiles,
        processedFiles: 0,
      ),
    );

    for (var i = 0; i < totalFiles; i++) {
      final file = discoveredFiles[i];
      final normalizedPath = p.normalize(file.path);
      final fileName = p.basename(normalizedPath);

      try {
        final stat = file.statSync();
        final fileSize = stat.size;
        if (args.minFileSizeKb > 0 && fileSize < args.minFileSizeKb * 1024) {
          discoveredPaths.remove(normalizedPath);
          continue;
        }
        final existing = args.existingByPath[normalizedPath];

        final coverStillValid =
            existing?.coverPath == null ||
            File(existing!.coverPath!).existsSync();

        final canSkip =
            !args.forceFullRescan &&
            existing != null &&
            !existing.isMissing &&
            existing.fileSize == fileSize &&
            existing.partialHash != null &&
            existing.partialHash!.isNotEmpty &&
            coverStillValid;

        if (canSkip) {
          skippedUnchanged++;
        } else {
          final payload = _parseSingleAudioFile(
            file: file,
            normalizedPath: normalizedPath,
            fileName: fileName,
            fileSize: fileSize,
            fileModifiedAt: stat.modified,
            existingId: existing?.id,
            coverCacheDir: args.coverCacheDir,
          );
          if (args.minDurationSeconds > 0 &&
              payload.durationMs > 0 &&
              payload.durationMs < args.minDurationSeconds * 1000) {
            discoveredPaths.remove(normalizedPath);
            continue;
          }
          parsedTracks.add(payload);
        }
      } catch (_) {}

      final processed = i + 1;
      if (processed == totalFiles || processed == 1 || processed % 12 == 0) {
        sendPort.send(
          _ProgressMessage(
            phase: ScanPhase.scanning,
            totalFiles: totalFiles,
            processedFiles: processed,
            currentFileName: fileName,
          ),
        );
      }
    }

    sendPort.send(
      _ResultMessage(
        IsolateScanResult(
          totalDiscovered: totalFiles,
          discoveredPaths: discoveredPaths,
          parsedTracks: parsedTracks,
          skippedUnchangedCount: skippedUnchanged,
        ),
      ),
    );
  } catch (error) {
    sendPort.send(_ErrorMessage(error.toString()));
  }
}

void _collectAudioFilesRecursively({
  required Directory directory,
  required List<File> results,
  required Set<String> seenPaths,
  required List<String> excludedFoldersLower,
  required bool hideVoiceNotesAndRingtones,
}) {
  if (_isPathExcluded(
    p.normalize(directory.path),
    excludedFoldersLower,
    hideVoiceNotesAndRingtones,
  )) {
    return;
  }

  List<FileSystemEntity> entries;
  try {
    entries = directory.listSync(followLinks: false);
  } catch (_) {
    return;
  }

  for (final entity in entries) {
    if (entity is Directory) {
      final base = p.basename(entity.path);
      if (base.startsWith('.')) continue;
      _collectAudioFilesRecursively(
        directory: entity,
        results: results,
        seenPaths: seenPaths,
        excludedFoldersLower: excludedFoldersLower,
        hideVoiceNotesAndRingtones: hideVoiceNotesAndRingtones,
      );
    } else if (entity is File) {
      final ext = p.extension(entity.path).toLowerCase();
      if (!kSupportedAudioExtensions.contains(ext)) continue;

      final normalizedPath = p.normalize(entity.path);
      if (_isPathExcluded(
        normalizedPath,
        excludedFoldersLower,
        hideVoiceNotesAndRingtones,
      )) {
        continue;
      }

      if (seenPaths.add(normalizedPath)) {
        results.add(entity);
      }
    }
  }
}

bool _isPathExcluded(
  String normalizedPath,
  List<String> excludedFoldersLower,
  bool hideVoiceNotesAndRingtones,
) {
  final lower = normalizedPath.toLowerCase();
  for (final excluded in excludedFoldersLower) {
    if (lower == excluded ||
        lower.startsWith('$excluded${p.separator}') ||
        lower.startsWith('$excluded/')) {
      return true;
    }
  }

  if (hideVoiceNotesAndRingtones) {
    const ignoredHints = [
      'ringtones',
      'notifications',
      'alarms',
      'whatsapp voice notes',
      'voice recorder',
      'call recordings',
      'recordings',
      'grabaciones',
    ];
    for (final hint in ignoredHints) {
      if (lower.contains(hint)) return true;
    }
  }

  return false;
}

ScannedTrackPayload _parseSingleAudioFile({
  required File file,
  required String normalizedPath,
  required String fileName,
  required int fileSize,
  required DateTime fileModifiedAt,
  required String? existingId,
  required String coverCacheDir,
}) {
  final partialHash = computePartialHashSync(file);

  AudioMetadata? metadata;
  try {
    metadata = readMetadata(file, getImage: true);
  } catch (_) {
    try {
      metadata = readMetadata(file, getImage: false);
    } catch (_) {
      metadata = null;
    }
  }

  final fallbackTitle = _cleanTitleFromFileName(fileName);
  final rawTitle = metadata?.title?.trim();
  final rawArtist = metadata?.artist?.trim();
  final rawAlbum = metadata?.album?.trim();
  final rawAlbumArtist = metadata?.albumArtist?.trim();
  final rawGenre = metadata?.genres.firstOrNull?.trim();
  final rawLyrics = metadata?.lyrics?.trim();

  final parsedYear = metadata?.year?.year;
  final validYear = (parsedYear != null && parsedYear > 0) ? parsedYear : null;

  String? coverPath;
  if (metadata != null && metadata.pictures.isNotEmpty) {
    try {
      coverPath = CoverCache.saveBestPictureSync(
        pictures: metadata.pictures,
        cacheDirPath: coverCacheDir,
      );
    } catch (_) {
      coverPath = null;
    }
  }

  return ScannedTrackPayload(
    existingId: existingId,
    filePath: normalizedPath,
    fileName: fileName,
    fileSize: fileSize,
    partialHash: partialHash,
    title: (rawTitle != null && rawTitle.isNotEmpty) ? rawTitle : fallbackTitle,
    artist: (rawArtist != null && rawArtist.isNotEmpty)
        ? rawArtist
        : 'Artista desconocido',
    album: (rawAlbum != null && rawAlbum.isNotEmpty)
        ? rawAlbum
        : 'Álbum desconocido',
    albumArtist: (rawAlbumArtist != null && rawAlbumArtist.isNotEmpty)
        ? rawAlbumArtist
        : null,
    genre: (rawGenre != null && rawGenre.isNotEmpty) ? rawGenre : null,
    trackNumber: metadata?.trackNumber,
    discNumber: metadata?.discNumber,
    year: validYear,
    durationMs: metadata?.duration?.inMilliseconds ?? 0,
    bitrate: metadata?.bitrate,
    sampleRate: metadata?.sampleRate,
    embeddedLyrics: (rawLyrics != null && rawLyrics.isNotEmpty)
        ? rawLyrics
        : null,
    fileModifiedAt: fileModifiedAt,
    coverPath: coverPath,
  );
}

String _cleanTitleFromFileName(String fileName) {
  final withoutExt = p.basenameWithoutExtension(fileName).trim();
  return withoutExt.isEmpty ? fileName : withoutExt;
}
