const Set<String> kSupportedAudioExtensions = {
  '.mp3',
  '.flac',
  '.m4a',
  '.aac',
  '.ogg',
  '.wav',
  '.opus',
};

enum ScanPhase { idle, discovering, scanning, saving, completed, error }

class ScanProgress {
  const ScanProgress({
    this.phase = ScanPhase.idle,
    this.totalFiles = 0,
    this.processedFiles = 0,
    this.addedCount = 0,
    this.updatedCount = 0,
    this.relinkedCount = 0,
    this.missingCount = 0,
    this.currentFileName,
    this.errorMessage,
    this.permissionDenied = false,
    this.permissionPermanentlyDenied = false,
  });

  final ScanPhase phase;
  final int totalFiles;
  final int processedFiles;
  final int addedCount;
  final int updatedCount;
  final int relinkedCount;
  final int missingCount;
  final String? currentFileName;
  final String? errorMessage;
  final bool permissionDenied;
  final bool permissionPermanentlyDenied;

  bool get isScanning =>
      phase == ScanPhase.discovering ||
      phase == ScanPhase.scanning ||
      phase == ScanPhase.saving;

  double? get progressFraction {
    if (phase == ScanPhase.discovering) return null;
    if (phase == ScanPhase.saving || phase == ScanPhase.completed) return 1.0;
    if (totalFiles <= 0) return null;
    return (processedFiles / totalFiles).clamp(0.0, 1.0);
  }

  ScanProgress copyWith({
    ScanPhase? phase,
    int? totalFiles,
    int? processedFiles,
    int? addedCount,
    int? updatedCount,
    int? relinkedCount,
    int? missingCount,
    String? currentFileName,
    bool clearCurrentFileName = false,
    String? errorMessage,
    bool clearErrorMessage = false,
    bool? permissionDenied,
    bool? permissionPermanentlyDenied,
  }) {
    return ScanProgress(
      phase: phase ?? this.phase,
      totalFiles: totalFiles ?? this.totalFiles,
      processedFiles: processedFiles ?? this.processedFiles,
      addedCount: addedCount ?? this.addedCount,
      updatedCount: updatedCount ?? this.updatedCount,
      relinkedCount: relinkedCount ?? this.relinkedCount,
      missingCount: missingCount ?? this.missingCount,
      currentFileName: clearCurrentFileName
          ? null
          : (currentFileName ?? this.currentFileName),
      errorMessage: clearErrorMessage
          ? null
          : (errorMessage ?? this.errorMessage),
      permissionDenied: permissionDenied ?? this.permissionDenied,
      permissionPermanentlyDenied:
          permissionPermanentlyDenied ?? this.permissionPermanentlyDenied,
    );
  }
}

class ExistingTrackSnapshot {
  const ExistingTrackSnapshot({
    required this.id,
    required this.filePath,
    required this.fileSize,
    required this.partialHash,
    required this.coverPath,
    required this.isMissing,
  });

  final String id;
  final String filePath;
  final int fileSize;
  final String? partialHash;
  final String? coverPath;
  final bool isMissing;
}

class ScannedTrackPayload {
  const ScannedTrackPayload({
    this.existingId,
    required this.filePath,
    required this.fileName,
    required this.fileSize,
    required this.partialHash,
    required this.title,
    required this.artist,
    required this.album,
    this.albumArtist,
    this.genre,
    this.trackNumber,
    this.discNumber,
    this.year,
    required this.durationMs,
    this.bitrate,
    this.sampleRate,
    this.embeddedLyrics,
    this.fileModifiedAt,
    this.coverPath,
  });

  final String? existingId;
  final String filePath;
  final String fileName;
  final int fileSize;
  final String partialHash;
  final String title;
  final String artist;
  final String album;
  final String? albumArtist;
  final String? genre;
  final int? trackNumber;
  final int? discNumber;
  final int? year;
  final int durationMs;
  final int? bitrate;
  final int? sampleRate;
  final String? embeddedLyrics;
  final DateTime? fileModifiedAt;
  final String? coverPath;
}

class IsolateScanResult {
  const IsolateScanResult({
    required this.totalDiscovered,
    required this.discoveredPaths,
    required this.parsedTracks,
    required this.skippedUnchangedCount,
  });

  final int totalDiscovered;
  final Set<String> discoveredPaths;
  final List<ScannedTrackPayload> parsedTracks;
  final int skippedUnchangedCount;
}
