import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/daos/settings_dao.dart';
import '../../../core/platform/device_platform.dart';
import '../../../core/scanner/cover_cache.dart';
import '../../../core/scanner/partial_hash.dart';
import '../models/backup_models.dart';

/// Servicio de Backup Portable `.zip` (PC <-> Celular) y revinculación manual.
///
/// Genera un archivo `.zip` ligero (sin copiar MP3/FLAC) con:
/// - `manifest.json`
/// - `library_state.json`
/// - `history.json`
/// - `settings.json`
/// - `playlists_m3u8/*.m3u8`
class BackupService {
  BackupService({
    required AppDatabase database,
    Future<String> Function()? coverCacheDirResolver,
  }) : _db = database,
       _coverCacheDirResolver =
           coverCacheDirResolver ?? _defaultCoverCacheDirResolver;

  final AppDatabase _db;
  final Future<String> Function() _coverCacheDirResolver;

  static const int currentFormatVersion = 1;
  static const String appVersion = '1.0.0';
  static const int maxZipBytes = 50 * 1024 * 1024;
  static const int maxArchiveEntries = 500;
  static const int maxEntryBytes = 25 * 1024 * 1024;
  static const int maxTracksPerBackup = 100000;
  static const int maxPlaylistsPerBackup = 5000;
  static const int maxEventsPerBackup = 500000;

  // --- EXPORTAR ---

  /// Construye en memoria el archivo `.zip` ligero con todo el estado portable.
  Future<BackupExportResult> buildBackupZip() async {
    final now = DateTime.now();
    final deviceId = await _db.settingsDao.getOrCreateDeviceId();
    final deviceType = DevicePlatform.deviceTypeKey;

    final allTracks = await _db.select(_db.tracks).get();
    final allPlaylists = await _db.select(_db.playlists).get();
    final allPlaylistEntries =
        await (_db.select(_db.playlistTracks)..orderBy([
              (pt) => OrderingTerm.asc(pt.playlistId),
              (pt) => OrderingTerm.asc(pt.position),
            ]))
            .get();
    final allEvents = await _db.playbackEventsDao.getAllEvents();
    final themeMode = await _db.settingsDao.getValue(SettingKeys.themeMode);

    final tracksById = {for (final t in allTracks) t.id: t};
    final entriesByPlaylist = <String, List<PlaylistTrack>>{};
    for (final entry in allPlaylistEntries) {
      entriesByPlaylist.putIfAbsent(entry.playlistId, () => []).add(entry);
    }

    final archive = Archive();

    // 1. manifest.json
    final manifestJson = {
      'formatVersion': currentFormatVersion,
      'appName': 'Reddy Music',
      'appVersion': appVersion,
      'exportedAt': now.toUtc().toIso8601String(),
      'deviceId': deviceId,
      'deviceType': deviceType,
      'counts': {
        'tracks': allTracks.length,
        'playlists': allPlaylists.length,
        'playbackEvents': allEvents.length,
      },
    };
    _addJsonFile(archive, 'manifest.json', manifestJson);

    // 2. library_state.json (pistas + playlists con orden exacto)
    final libraryStateJson = {
      'tracks': [
        for (final t in allTracks)
          {
            'id': t.id,
            'fileName': t.fileName,
            'fileSize': t.fileSize,
            'partialHash': t.partialHash,
            'title': t.title,
            'artist': t.artist,
            'album': t.album,
            'albumArtist': t.albumArtist,
            'genre': t.genre,
            'trackNumber': t.trackNumber,
            'discNumber': t.discNumber,
            'year': t.year,
            'durationMs': t.durationMs,
            'isFavorite': t.isFavorite,
            'playCount': t.playCount,
            'addedAt': t.addedAt.toUtc().toIso8601String(),
          },
      ],
      'playlists': [
        for (final pl in allPlaylists)
          {
            'id': pl.id,
            'name': pl.name,
            'description': pl.description,
            'createdAt': pl.createdAt.toUtc().toIso8601String(),
            'updatedAt': pl.updatedAt.toUtc().toIso8601String(),
            'trackIds': [
              for (final e
                  in entriesByPlaylist[pl.id] ?? const <PlaylistTrack>[])
                e.trackId,
            ],
          },
      ],
    };
    _addJsonFile(archive, 'library_state.json', libraryStateJson);

    // 3. history.json (eventos del Wrapped con eventId único)
    final historyJson = {
      'events': [
        for (final ev in allEvents)
          {
            'eventId': ev.eventId,
            'trackId': ev.trackId,
            'playedAt': ev.playedAt.toUtc().toIso8601String(),
            'localHour': ev.localHour,
            'durationPlayedMs': ev.durationPlayedMs,
            'completed': ev.completed,
            'deviceId': ev.deviceId,
            'deviceType': ev.deviceType,
          },
      ],
    };
    _addJsonFile(archive, 'history.json', historyJson);

    // 4. settings.json (solo ajustes portables; nunca exportamos device_id como ajuste destino)
    final settingsJson = {'theme_mode': themeMode ?? 'system'};
    _addJsonFile(archive, 'settings.json', settingsJson);

    // 5. playlists_m3u8/*.m3u8 (respaldo estándar interoperable)
    final usedNames = <String>{};
    for (final pl in allPlaylists) {
      final safeBase = _sanitizeFileName(pl.name);
      var candidate = safeBase;
      var suffix = 2;
      while (!usedNames.add(candidate.toLowerCase())) {
        candidate = '${safeBase}_$suffix';
        suffix++;
      }

      final buffer = StringBuffer('#EXTM3U\n');
      final entries = entriesByPlaylist[pl.id] ?? const <PlaylistTrack>[];
      for (final entry in entries) {
        final track = tracksById[entry.trackId];
        if (track == null) continue;
        final seconds = (track.durationMs / 1000).round();
        buffer.writeln('#EXTINF:$seconds,${track.artist} - ${track.title}');
        buffer.writeln(track.fileName);
      }

      final m3uBytes = utf8.encode(buffer.toString());
      archive.addFile(
        ArchiveFile(
          'playlists_m3u8/$candidate.m3u8',
          m3uBytes.length,
          m3uBytes,
        ),
      );
    }

    final encoded = ZipEncoder().encode(archive);
    final zipBytes = Uint8List.fromList(encoded);

    String two(int n) => n.toString().padLeft(2, '0');
    final stamp =
        '${now.year}${two(now.month)}${two(now.day)}_${two(now.hour)}${two(now.minute)}';

    return BackupExportResult(
      zipBytes: zipBytes,
      suggestedFileName: 'reddy_music_backup_$stamp.zip',
      tracksCount: allTracks.length,
      playlistsCount: allPlaylists.length,
      eventsCount: allEvents.length,
      exportedAt: now,
    );
  }

  // --- IMPORTAR ---

  Future<BackupImportSummary> importBackupZip(
    Uint8List zipBytes, {
    required BackupImportMode mode,
  }) async {
    if (zipBytes.isEmpty || zipBytes.length > maxZipBytes) {
      throw const FormatException(
        'Backup inválido: el archivo está vacío o excede el tamaño máximo permitido (50 MB).',
      );
    }

    final archive = ZipDecoder().decodeBytes(zipBytes);
    _validateArchiveSafety(archive);

    final manifestMap = _readJsonEntry(archive, 'manifest.json');
    final formatVersion = (manifestMap['formatVersion'] as num?)?.toInt();
    if (formatVersion != null &&
        (formatVersion < 1 || formatVersion > currentFormatVersion)) {
      throw FormatException(
        'Backup inválido: versión de formato no compatible ($formatVersion).',
      );
    }

    final libraryStateMap = _readJsonEntry(archive, 'library_state.json');
    final historyMap = _readJsonEntry(archive, 'history.json');
    final settingsMap = _tryReadJsonEntry(archive, 'settings.json');

    final sourceDeviceType = manifestMap['deviceType'] as String?;
    final rawTracks = (libraryStateMap['tracks'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .take(maxTracksPerBackup)
        .toList(growable: false);
    final rawPlaylists =
        (libraryStateMap['playlists'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .take(maxPlaylistsPerBackup)
            .toList(growable: false);
    final rawEvents = (historyMap['events'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .take(maxEventsPerBackup)
        .toList(growable: false);

    var relinkedCount = 0;
    var pendingRelinkCount = 0;
    var playlistsImportedCount = 0;
    var eventsImportedCount = 0;
    var eventsSkippedDuplicateCount = 0;

    await _db.transaction(() async {
      final existingTracks = await _db.select(_db.tracks).get();

      // Construimos índices de coincidencia con los archivos locales ya escaneados.
      final byHash = <String, Track>{};
      final byNameAndSize = <String, Track>{};
      final byMetadataKey = <String, Track>{};
      final byId = <String, Track>{};

      for (final track in existingTracks) {
        byId[track.id] = track;
        final isActiveLocal =
            !track.isMissing &&
            track.filePath != null &&
            track.filePath!.isNotEmpty;

        // Priorizamos siempre pistas con archivo local activo en los índices.
        final hash = track.partialHash;
        if (hash != null && hash.isNotEmpty) {
          if (isActiveLocal || !byHash.containsKey(hash)) {
            byHash[hash] = track;
          }
        }
        if (track.fileSize > 0) {
          final key = '${track.fileName.toLowerCase()}|${track.fileSize}';
          if (isActiveLocal || !byNameAndSize.containsKey(key)) {
            byNameAndSize[key] = track;
          }
        }
        final metaKey = _metadataKey(track.title, track.artist, track.album);
        if (isActiveLocal || !byMetadataKey.containsKey(metaKey)) {
          byMetadataKey[metaKey] = track;
        }
      }

      if (mode == BackupImportMode.replace) {
        // Limpiamos historial, playlists y pistas sin archivo local anterior.
        await _db.delete(_db.playbackEvents).go();
        await _db.delete(_db.playlistTracks).go();
        await _db.delete(_db.playlists).go();
        await (_db.delete(
          _db.tracks,
        )..where((t) => t.isMissing.equals(true) | t.filePath.isNull())).go();

        // Reseteamos favoritos/playCount de pistas locales antes de aplicar el backup.
        await _db
            .update(_db.tracks)
            .write(
              const TracksCompanion(
                isFavorite: Value(false),
                playCount: Value(0),
              ),
            );
      }

      // Mapa: ID de pista en el backup -> ID real en la SQLite local.
      final trackIdMap = <String, String>{};
      final now = DateTime.now();

      for (final raw in rawTracks) {
        final backupId = raw['id'] as String?;
        if (backupId == null || backupId.isEmpty) continue;

        final fileName = (raw['fileName'] as String?) ?? 'archivo_desconocido';
        final rawFileSize = (raw['fileSize'] as num?)?.toInt() ?? 0;
        final fileSize = rawFileSize < 0 ? 0 : rawFileSize;
        final partialHash = raw['partialHash'] as String?;
        final title = (raw['title'] as String?) ?? fileName;
        final artist = (raw['artist'] as String?) ?? 'Artista desconocido';
        final album = (raw['album'] as String?) ?? 'Álbum desconocido';
        final albumArtist = raw['albumArtist'] as String?;
        final genre = raw['genre'] as String?;
        final trackNumber = (raw['trackNumber'] as num?)?.toInt();
        final discNumber = (raw['discNumber'] as num?)?.toInt();
        final year = (raw['year'] as num?)?.toInt();
        final rawDurationMs = (raw['durationMs'] as num?)?.toInt() ?? 0;
        final durationMs = rawDurationMs < 0 ? 0 : rawDurationMs;
        final backupFavorite = (raw['isFavorite'] as bool?) ?? false;
        final rawPlayCount = (raw['playCount'] as num?)?.toInt() ?? 0;
        final backupPlayCount = rawPlayCount < 0 ? 0 : rawPlayCount;
        final addedAt =
            DateTime.tryParse((raw['addedAt'] as String?) ?? '') ?? now;

        Track? matched;
        if (partialHash != null && partialHash.isNotEmpty) {
          matched = byHash[partialHash];
        }
        if (matched == null && fileSize > 0) {
          matched = byNameAndSize['${fileName.toLowerCase()}|$fileSize'];
        }
        matched ??= byMetadataKey[_metadataKey(title, artist, album)];
        if (matched == null && mode == BackupImportMode.merge) {
          matched = byId[backupId];
        }

        final matchedHasLocalFile =
            matched != null &&
            !matched.isMissing &&
            matched.filePath != null &&
            matched.filePath!.isNotEmpty;

        if (matched != null &&
            (matchedHasLocalFile || mode == BackupImportMode.merge)) {
          trackIdMap[backupId] = matched.id;

          final mergedFavorite = mode == BackupImportMode.merge
              ? (matched.isFavorite || backupFavorite)
              : backupFavorite;
          final mergedPlayCount = mode == BackupImportMode.merge
              ? (matched.playCount > backupPlayCount
                    ? matched.playCount
                    : backupPlayCount)
              : backupPlayCount;

          await (_db.update(
            _db.tracks,
          )..where((t) => t.id.equals(matched!.id))).write(
            TracksCompanion(
              isFavorite: Value(mergedFavorite),
              playCount: Value(mergedPlayCount),
              updatedAt: Value(now),
            ),
          );

          if (matchedHasLocalFile) {
            relinkedCount++;
          } else {
            pendingRelinkCount++;
          }
        } else {
          final newTrackId =
              byId.containsKey(backupId) && mode == BackupImportMode.merge
              ? backupId
              : backupId;
          trackIdMap[backupId] = newTrackId;

          await _db
              .into(_db.tracks)
              .insertOnConflictUpdate(
                TracksCompanion(
                  id: Value(newTrackId),
                  filePath: const Value(null),
                  fileName: Value(fileName),
                  fileSize: Value(fileSize),
                  partialHash: Value(partialHash),
                  isMissing: const Value(true),
                  title: Value(title),
                  artist: Value(artist),
                  album: Value(album),
                  albumArtist: Value(albumArtist),
                  genre: Value(genre),
                  trackNumber: Value(trackNumber),
                  discNumber: Value(discNumber),
                  year: Value(year),
                  durationMs: Value(durationMs),
                  coverPath: const Value(null),
                  isFavorite: Value(backupFavorite),
                  playCount: Value(backupPlayCount),
                  addedAt: Value(addedAt),
                  updatedAt: Value(now),
                ),
              );
          pendingRelinkCount++;
        }
      }

      for (final rawPl in rawPlaylists) {
        final playlistId = rawPl['id'] as String?;
        final name = (rawPl['name'] as String?)?.trim();
        if (playlistId == null ||
            playlistId.isEmpty ||
            name == null ||
            name.isEmpty) {
          continue;
        }

        final description = (rawPl['description'] as String?) ?? '';
        final createdAt =
            DateTime.tryParse((rawPl['createdAt'] as String?) ?? '') ?? now;
        final updatedAt =
            DateTime.tryParse((rawPl['updatedAt'] as String?) ?? '') ?? now;
        final rawTrackIds = (rawPl['trackIds'] as List<dynamic>? ?? const [])
            .whereType<String>()
            .toList(growable: false);

        final existingPlaylist = await (_db.select(
          _db.playlists,
        )..where((p) => p.id.equals(playlistId))).getSingleOrNull();

        if (existingPlaylist == null) {
          await _db
              .into(_db.playlists)
              .insert(
                PlaylistsCompanion.insert(
                  id: playlistId,
                  name: name,
                  description: Value(description),
                  createdAt: Value(createdAt),
                  updatedAt: Value(updatedAt),
                ),
              );
        } else if (updatedAt.isAfter(existingPlaylist.updatedAt)) {
          await (_db.update(
            _db.playlists,
          )..where((p) => p.id.equals(playlistId))).write(
            PlaylistsCompanion(
              name: Value(name),
              description: Value(description),
              updatedAt: Value(updatedAt),
            ),
          );
        }

        final existingEntries =
            await (_db.select(_db.playlistTracks)
                  ..where((pt) => pt.playlistId.equals(playlistId))
                  ..orderBy([(pt) => OrderingTerm.asc(pt.position)]))
                .get();
        final existingTrackIdsInPl = existingEntries
            .map((e) => e.trackId)
            .toSet();
        var nextPos = existingEntries.isEmpty
            ? 0
            : existingEntries.last.position + 1;

        for (final backupTrackId in rawTrackIds) {
          final mappedTrackId = trackIdMap[backupTrackId];
          if (mappedTrackId == null) continue;

          if (mode == BackupImportMode.merge &&
              existingTrackIdsInPl.contains(mappedTrackId)) {
            continue;
          }

          await _db
              .into(_db.playlistTracks)
              .insert(
                PlaylistTracksCompanion.insert(
                  playlistId: playlistId,
                  trackId: mappedTrackId,
                  position: nextPos++,
                ),
              );
          existingTrackIdsInPl.add(mappedTrackId);
        }

        playlistsImportedCount++;
      }

      final existingEventIds = (await _db.select(_db.playbackEvents).get())
          .map((e) => e.eventId)
          .toSet();

      for (final rawEv in rawEvents) {
        final eventId = rawEv['eventId'] as String?;
        final backupTrackId = rawEv['trackId'] as String?;
        if (eventId == null || eventId.isEmpty || backupTrackId == null) {
          continue;
        }

        if (existingEventIds.contains(eventId)) {
          eventsSkippedDuplicateCount++;
          continue;
        }

        final mappedTrackId = trackIdMap[backupTrackId];
        if (mappedTrackId == null) continue;

        final playedAt =
            DateTime.tryParse((rawEv['playedAt'] as String?) ?? '') ?? now;
        final rawLocalHour =
            (rawEv['localHour'] as num?)?.toInt() ?? playedAt.toLocal().hour;
        final localHour = rawLocalHour.clamp(0, 23);
        final rawDurationPlayedMs =
            (rawEv['durationPlayedMs'] as num?)?.toInt() ?? 0;
        final durationPlayedMs = rawDurationPlayedMs < 0
            ? 0
            : rawDurationPlayedMs;
        final completed = (rawEv['completed'] as bool?) ?? true;
        final deviceId = (rawEv['deviceId'] as String?) ?? 'imported';
        final deviceType = (rawEv['deviceType'] as String?) ?? 'other';

        await _db
            .into(_db.playbackEvents)
            .insert(
              PlaybackEventsCompanion.insert(
                eventId: eventId,
                trackId: mappedTrackId,
                playedAt: playedAt,
                localHour: localHour,
                durationPlayedMs: durationPlayedMs,
                completed: Value(completed),
                deviceId: deviceId,
                deviceType: deviceType,
              ),
              mode: InsertMode.insertOrIgnore,
            );
        existingEventIds.add(eventId);
        eventsImportedCount++;
      }

      // --- Ajustes portables (ej. tema) ---
      if (settingsMap != null && mode == BackupImportMode.replace) {
        final importedTheme = settingsMap['theme_mode'] as String?;
        if (importedTheme == 'system' ||
            importedTheme == 'light' ||
            importedTheme == 'dark') {
          await _db.settingsDao.setValue(SettingKeys.themeMode, importedTheme!);
        }
      }
    });

    return BackupImportSummary(
      mode: mode,
      relinkedCount: relinkedCount,
      pendingRelinkCount: pendingRelinkCount,
      playlistsImportedCount: playlistsImportedCount,
      eventsImportedCount: eventsImportedCount,
      eventsSkippedDuplicateCount: eventsSkippedDuplicateCount,
      sourceDeviceType: sourceDeviceType,
    );
  }

  // --- REVINCULACIÓN MANUAL ---

  /// Vincula manualmente una pista pendiente (`isMissing = true`) con un archivo local.
  ///
  /// Si ese archivo ya estaba escaneado bajo otro UUID en la biblioteca local,
  /// fusiona limpiamente sus playlists, historial del Wrapped y favorito sin errores.
  Future<void> relinkTrackManually({
    required String missingTrackId,
    required String localFilePath,
  }) async {
    final normalizedPath = p.normalize(localFilePath);
    final file = File(normalizedPath);
    if (!await file.exists()) {
      throw Exception('El archivo seleccionado no existe en disco.');
    }

    final fileSize = await file.length();
    final fileName = p.basename(normalizedPath);
    final partialHash = computePartialHashSync(file);
    final coverCacheDir = await _coverCacheDirResolver();

    String? extractedCoverPath;
    int? extractedDurationMs;
    try {
      final meta = readMetadata(file, getImage: true);
      extractedDurationMs = meta.duration?.inMilliseconds;
      if (meta.pictures.isNotEmpty) {
        extractedCoverPath = CoverCache.saveBestPictureSync(
          pictures: meta.pictures,
          cacheDirPath: coverCacheDir,
        );
      }
    } catch (_) {}

    await _db.transaction(() async {
      final missingTrack = await (_db.select(
        _db.tracks,
      )..where((t) => t.id.equals(missingTrackId))).getSingleOrNull();
      if (missingTrack == null) return;

      final existingAtPath = await (_db.select(
        _db.tracks,
      )..where((t) => t.filePath.equals(normalizedPath))).getSingleOrNull();

      final now = DateTime.now();

      if (existingAtPath != null && existingAtPath.id != missingTrackId) {
        await (_db.update(_db.playlistTracks)
              ..where((pt) => pt.trackId.equals(missingTrackId)))
            .write(PlaylistTracksCompanion(trackId: Value(existingAtPath.id)));

        await (_db.update(_db.playbackEvents)
              ..where((ev) => ev.trackId.equals(missingTrackId)))
            .write(PlaybackEventsCompanion(trackId: Value(existingAtPath.id)));

        await (_db.update(
          _db.tracks,
        )..where((t) => t.id.equals(existingAtPath.id))).write(
          TracksCompanion(
            isFavorite: Value(
              existingAtPath.isFavorite || missingTrack.isFavorite,
            ),
            playCount: Value(existingAtPath.playCount + missingTrack.playCount),
            isMissing: const Value(false),
            updatedAt: Value(now),
          ),
        );

        await (_db.delete(
          _db.tracks,
        )..where((t) => t.id.equals(missingTrackId))).go();
      } else {
        await (_db.update(
          _db.tracks,
        )..where((t) => t.id.equals(missingTrackId))).write(
          TracksCompanion(
            filePath: Value(normalizedPath),
            fileName: Value(fileName),
            fileSize: Value(fileSize),
            partialHash: Value(partialHash),
            isMissing: const Value(false),
            coverPath: extractedCoverPath != null
                ? Value(extractedCoverPath)
                : const Value.absent(),
            durationMs:
                (extractedDurationMs != null &&
                    extractedDurationMs > 0 &&
                    missingTrack.durationMs == 0)
                ? Value(extractedDurationMs)
                : const Value.absent(),
            updatedAt: Value(now),
          ),
        );
      }
    });
  }

  void _validateArchiveSafety(Archive archive) {
    if (archive.files.length > maxArchiveEntries) {
      throw const FormatException(
        'Backup inválido: contiene demasiados archivos internos.',
      );
    }
    var totalSize = 0;
    for (final file in archive.files) {
      if (!_isSafeArchiveEntryName(file.name)) {
        throw FormatException(
          'Backup inválido: ruta interna insegura "${file.name}".',
        );
      }
      if (file.isFile) {
        if (file.size < 0 || file.size > maxEntryBytes) {
          throw FormatException(
            'Backup inválido: el archivo interno "${file.name}" excede el tamaño permitido.',
          );
        }
        totalSize += file.size;
        if (totalSize > maxZipBytes * 2) {
          throw const FormatException(
            'Backup inválido: tamaño descomprimido total excedido.',
          );
        }
      }
    }
  }

  static bool _isSafeArchiveEntryName(String name) {
    if (name.isEmpty || name.contains('\u0000')) return false;
    if (name.startsWith('/') || name.startsWith('\\') || name.contains(':')) {
      return false;
    }
    final segments = name.split(RegExp(r'[/\\]'));
    for (final seg in segments) {
      if (seg == '..') return false;
    }
    return true;
  }

  void _addJsonFile(Archive archive, String path, Map<String, dynamic> data) {
    final jsonString = const JsonEncoder.withIndent('  ').convert(data);
    final bytes = utf8.encode(jsonString);
    archive.addFile(ArchiveFile(path, bytes.length, bytes));
  }

  Map<String, dynamic> _readJsonEntry(Archive archive, String name) {
    final map = _tryReadJsonEntry(archive, name);
    if (map == null) {
      throw FormatException(
        'Backup inválido: falta el archivo obligatorio "$name".',
      );
    }
    return map;
  }

  Map<String, dynamic>? _tryReadJsonEntry(Archive archive, String name) {
    for (final file in archive.files) {
      if (file.isFile && file.name == name) {
        final rawBytes = file.content as List<int>;
        if (rawBytes.length > maxEntryBytes) {
          throw FormatException(
            'Backup inválido: "$name" excede el tamaño máximo permitido.',
          );
        }
        final content = utf8.decode(rawBytes);
        final decoded = jsonDecode(content);
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
      }
    }
    return null;
  }

  static String _metadataKey(String title, String artist, String album) {
    return '${title.trim().toLowerCase()}|'
        '${artist.trim().toLowerCase()}|'
        '${album.trim().toLowerCase()}';
  }

  static String _sanitizeFileName(String raw) {
    final cleaned = raw
        .trim()
        .replaceAll(RegExp(r'[<>:"/\\|?*]'), '_')
        .replaceAll(RegExp(r'\s+'), '_');
    return cleaned.isEmpty ? 'playlist' : cleaned;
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
