import 'dart:io';

import 'package:archive/archive.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:reddy_music/core/database/app_database.dart';
import 'package:reddy_music/core/database/daos/settings_dao.dart';
import 'package:reddy_music/features/backup/models/backup_models.dart';
import 'package:reddy_music/features/backup/services/backup_service.dart';

void main() {
  setUpAll(() {
    // En estas pruebas simulamos 2 dispositivos simultáneos (PC y Celular) en memoria.
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('reddy_backup_test_');
  });

  tearDown(() async {
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('Exporta .zip ligero con manifest, library_state, history, settings y playlists_m3u8', () async {
    final pcDb = AppDatabase(NativeDatabase.memory());
    addTearDown(pcDb.close);

    await pcDb.settingsDao.setValue(SettingKeys.themeMode, 'dark');
    await pcDb.tracksDao.upsertScannedTracks([
      TracksCompanion.insert(
        id: 'pc-t1',
        filePath: const Value(r'C:\Music\01 - Alba.flac'),
        fileName: '01 - Alba.flac',
        fileSize: const Value(50000),
        partialHash: const Value('hash_alba_001'),
        title: 'Alba',
        artist: const Value('Luna Roja'),
        album: const Value('Ecos'),
        durationMs: const Value(180000),
        isFavorite: const Value(true),
      ),
    ]);

    final plId = await pcDb.playlistsDao.createPlaylist(
      name: 'Viaje Nocturno',
      description: 'Para manejar',
    );
    await pcDb.playlistsDao.addTracksToPlaylist(plId, ['pc-t1']);
    await pcDb.playbackEventsDao.recordPlaybackEvent(
      eventId: 'evt-pc-1',
      trackId: 'pc-t1',
      playedAt: DateTime(2026, 8, 1, 22, 0),
      durationPlayedMs: 180000,
      completed: true,
      deviceId: 'device-pc',
      deviceType: 'windows',
    );

    final backupService = BackupService(
      database: pcDb,
      coverCacheDirResolver: () async => tempDir.path,
    );
    final export = await backupService.buildBackupZip();

    expect(export.tracksCount, 1);
    expect(export.playlistsCount, 1);
    expect(export.eventsCount, 1);

    final decoded = ZipDecoder().decodeBytes(export.zipBytes);
    final fileNames = decoded.files.map((f) => f.name).toSet();
    expect(fileNames, contains('manifest.json'));
    expect(fileNames, contains('library_state.json'));
    expect(fileNames, contains('history.json'));
    expect(fileNames, contains('settings.json'));
    expect(fileNames, contains('playlists_m3u8/Viaje_Nocturno.m3u8'));
  });

  test(
    'Importar en modo Fusionar (PC -> Celular) revincula por partialHash, conserva faltantes y no duplica Wrapped',
    () async {
      // --- 1. Equipo A (PC) exporta su backup ---
      final pcDb = AppDatabase(NativeDatabase.memory());
      addTearDown(pcDb.close);

      await pcDb.tracksDao.upsertScannedTracks([
        TracksCompanion.insert(
          id: 'pc-t1',
          filePath: const Value(r'C:\Music\Alba.flac'),
          fileName: 'Alba.flac',
          fileSize: const Value(42000),
          partialHash: const Value('hash_shared_1'),
          title: 'Alba',
          artist: const Value('Luna Roja'),
          album: const Value('Ecos'),
          isFavorite: const Value(true),
        ),
        TracksCompanion.insert(
          id: 'pc-t2',
          filePath: const Value(r'C:\Music\SoloPC.mp3'),
          fileName: 'SoloPC.mp3',
          fileSize: const Value(31000),
          partialHash: const Value('hash_only_pc_2'),
          title: 'Solo en PC',
          artist: const Value('Astro'),
          album: const Value('Órbita'),
        ),
      ]);

      final plId = await pcDb.playlistsDao.createPlaylist(name: 'Mix PC');
      await pcDb.playlistsDao.addTracksToPlaylist(plId, ['pc-t1', 'pc-t2']);

      await pcDb.playbackEventsDao.recordPlaybackEvent(
        eventId: 'evt-pc-1',
        trackId: 'pc-t1',
        playedAt: DateTime(2026, 8, 10, 21, 0),
        durationPlayedMs: 180000,
        completed: true,
        deviceId: 'pc-uuid',
        deviceType: 'windows',
      );
      await pcDb.playbackEventsDao.recordPlaybackEvent(
        eventId: 'evt-pc-2',
        trackId: 'pc-t2',
        playedAt: DateTime(2026, 8, 11, 21, 30),
        durationPlayedMs: 200000,
        completed: true,
        deviceId: 'pc-uuid',
        deviceType: 'windows',
      );

      final pcBackup = await BackupService(
        database: pcDb,
        coverCacheDirResolver: () async => tempDir.path,
      ).buildBackupZip();

      // --- 2. Equipo B (Celular) ya tiene la canción 1 en otra ruta con otro UUID ---
      final mobileDb = AppDatabase(NativeDatabase.memory());
      addTearDown(mobileDb.close);

      await mobileDb.tracksDao.upsertScannedTracks([
        TracksCompanion.insert(
          id: 'mob-t1',
          filePath: const Value('/storage/emulated/0/Music/Alba.flac'),
          fileName: 'Alba.flac',
          fileSize: const Value(42000),
          partialHash: const Value('hash_shared_1'),
          title: 'Alba',
          artist: const Value('Luna Roja'),
          album: const Value('Ecos'),
          isFavorite: const Value(false),
        ),
      ]);
      await mobileDb.playbackEventsDao.recordPlaybackEvent(
        eventId: 'evt-mob-1',
        trackId: 'mob-t1',
        playedAt: DateTime(2026, 8, 12, 9, 0),
        durationPlayedMs: 180000,
        completed: true,
        deviceId: 'mob-uuid',
        deviceType: 'android',
      );

      final mobileService = BackupService(
        database: mobileDb,
        coverCacheDirResolver: () async => tempDir.path,
      );

      // Primera fusión PC -> Celular.
      final firstImport = await mobileService.importBackupZip(
        pcBackup.zipBytes,
        mode: BackupImportMode.merge,
      );

      expect(firstImport.relinkedCount, 1);
      expect(firstImport.pendingRelinkCount, 1);
      expect(firstImport.playlistsImportedCount, 1);
      expect(firstImport.eventsImportedCount, 2);
      expect(firstImport.eventsSkippedDuplicateCount, 0);

      // La canción 1 conservó su ruta móvil y heredó favorito = true desde PC.
      final mobTracks = await mobileDb.tracksDao.getAllTracks();
      expect(mobTracks, hasLength(2));
      final relinked = mobTracks.firstWhere((t) => t.id == 'mob-t1');
      expect(relinked.isMissing, isFalse);
      expect(relinked.isFavorite, isTrue);

      // La canción 2 quedó pendiente (`isMissing = true`) y presente en la playlist.
      final missing = mobTracks.firstWhere((t) => t.title == 'Solo en PC');
      expect(missing.isMissing, isTrue);

      final plEntries = await mobileDb.playlistsDao
          .watchPlaylistEntries(plId)
          .first;
      expect(plEntries.map((e) => e.track.id), ['mob-t1', missing.id]);

      // El historial del Wrapped combina PC + Celular (3 eventos en total).
      final allEvents = await mobileDb.playbackEventsDao.getAllEvents();
      expect(allEvents, hasLength(3));

      // Segunda fusión con el MISMO .zip -> CERO duplicados.
      final secondImport = await mobileService.importBackupZip(
        pcBackup.zipBytes,
        mode: BackupImportMode.merge,
      );
      expect(secondImport.eventsImportedCount, 0);
      expect(secondImport.eventsSkippedDuplicateCount, 2);
      expect(await mobileDb.playbackEventsDao.getAllEvents(), hasLength(3));
      expect(
        (await mobileDb.playlistsDao.watchPlaylistEntries(plId).first).length,
        2,
      );

      // --- 3. Revinculación manual de la pista pendiente a un archivo real ---
      final localFile = File(p.join(tempDir.path, 'SoloPC_copiado.mp3'))
        ..writeAsBytesSync(List<int>.filled(2048, 77));

      await mobileService.relinkTrackManually(
        missingTrackId: missing.id,
        localFilePath: localFile.path,
      );

      final pendingAfterRelink = await mobileDb.tracksDao
          .watchMissingTracks()
          .first;
      expect(pendingAfterRelink, isEmpty);

      final relinkedManual = (await mobileDb.tracksDao.getAllTracks())
          .firstWhere((t) => t.id == missing.id);
      expect(relinkedManual.isMissing, isFalse);
      expect(relinkedManual.filePath, equals(p.normalize(localFile.path)));
    },
  );

  test('Importar en modo Reemplazar restaura tema, reemplaza playlists e historial y revincula archivos locales', () async {
    final sourceDb = AppDatabase(NativeDatabase.memory());
    addTearDown(sourceDb.close);
    await sourceDb.settingsDao.setValue(SettingKeys.themeMode, 'dark');
    await sourceDb.tracksDao.upsertScannedTracks([
      TracksCompanion.insert(
        id: 'src-1',
        filePath: const Value('/src/song.mp3'),
        fileName: 'song.mp3',
        fileSize: const Value(9000),
        partialHash: const Value('hash_replace_1'),
        title: 'Canción Restaurada',
        isFavorite: const Value(true),
      ),
    ]);
    final zip = await BackupService(
      database: sourceDb,
      coverCacheDirResolver: () async => tempDir.path,
    ).buildBackupZip();

    final targetDb = AppDatabase(NativeDatabase.memory());
    addTearDown(targetDb.close);
    await targetDb.settingsDao.setValue(SettingKeys.themeMode, 'light');
    await targetDb.playlistsDao.createPlaylist(name: 'Playlist Vieja');
    await targetDb.tracksDao.upsertScannedTracks([
      TracksCompanion.insert(
        id: 'local-1',
        filePath: const Value('/newpc/song.mp3'),
        fileName: 'song.mp3',
        fileSize: const Value(9000),
        partialHash: const Value('hash_replace_1'),
        title: 'Canción Restaurada',
      ),
    ]);

    final summary = await BackupService(
      database: targetDb,
      coverCacheDirResolver: () async => tempDir.path,
    ).importBackupZip(zip.zipBytes, mode: BackupImportMode.replace);

    expect(summary.relinkedCount, 1);
    expect(summary.pendingRelinkCount, 0);
    expect(
      await targetDb.settingsDao.getValue(SettingKeys.themeMode),
      'dark',
    );
    expect(await targetDb.playlistsDao.watchPlaylists().first, isEmpty);
  });
}
