import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:reddy_music/core/database/app_database.dart';
import 'package:reddy_music/core/scanner/cover_cache.dart';
import 'package:reddy_music/core/scanner/library_scanner_service.dart';
import 'package:reddy_music/core/scanner/partial_hash.dart';
import 'package:reddy_music/core/scanner/scanner_models.dart';
import 'package:reddy_music/core/scanner/scanner_provider.dart';

void main() {
  late AppDatabase db;
  late Directory tempRoot;
  late Directory musicDir;
  late Directory coverCacheDir;
  late LibraryScannerService scannerService;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    tempRoot = await Directory.systemTemp.createTemp('reddy_music_scanner_');
    musicDir = Directory(p.join(tempRoot.path, 'music'))..createSync();
    coverCacheDir = Directory(p.join(tempRoot.path, 'covers'))..createSync();

    scannerService = LibraryScannerService(
      foldersDao: db.musicFoldersDao,
      tracksDao: db.tracksDao,
      coverCacheDirResolver: () async => coverCacheDir.path,
    );
  });

  tearDown(() async {
    await db.close();
    if (tempRoot.existsSync()) {
      await tempRoot.delete(recursive: true);
    }
  });

  test('computePartialHashSync genera huella determinística y sensible a cambios', () {
    final fileA = File(p.join(musicDir.path, 'a.mp3'))
      ..writeAsBytesSync(List<int>.generate(1024, (i) => i % 256));
    final fileB = File(p.join(musicDir.path, 'b.mp3'))
      ..writeAsBytesSync(List<int>.generate(1024, (i) => i % 256));
    final fileC = File(p.join(musicDir.path, 'c.mp3'))
      ..writeAsBytesSync(List<int>.generate(1024, (i) => (i + 1) % 256));

    final hashA = computePartialHashSync(fileA);
    final hashB = computePartialHashSync(fileB);
    final hashC = computePartialHashSync(fileC);

    expect(hashA, equals(hashB));
    expect(hashA, isNot(equals(hashC)));
  });

  test('CoverCache deduplica carátulas idénticas y detecta PNG por firma mágica', () {
    final pngBytes = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 1, 2, 3, 4]);

    final firstPath = CoverCache.saveBytesSync(
      bytes: pngBytes,
      mimeType: '',
      cacheDirPath: coverCacheDir.path,
    );
    final secondPath = CoverCache.saveBytesSync(
      bytes: pngBytes,
      mimeType: 'image/png',
      cacheDirPath: coverCacheDir.path,
    );

    expect(firstPath, isNotNull);
    expect(firstPath, equals(secondPath));
    expect(p.extension(firstPath!), equals('.png'));
    expect(coverCacheDir.listSync(), hasLength(1));
  });

  test('resolveDirectoryUriToPath convierte URIs de Android SAF correctamente', () {
    final safUri = Uri.parse(
      'content://com.android.externalstorage.documents/tree/primary%3AMusic%2FRock',
    );
    expect(
      resolveDirectoryUriToPath(safUri),
      equals('/storage/emulated/0/Music/Rock'),
    );

    final sdCardUri = Uri.parse(
      'content://com.android.externalstorage.documents/tree/1234-5678%3AMusica',
    );
    expect(
      resolveDirectoryUriToPath(sdCardUri),
      equals('/storage/1234-5678/Musica'),
    );

    final nestedDocUri = Uri.parse(
      'content://com.android.externalstorage.documents/tree/primary%3AMusic/document/primary%3AMusic',
    );
    expect(
      resolveDirectoryUriToPath(nestedDocUri),
      equals('/storage/emulated/0/Music'),
    );
  });

  test(
    'Escáner en Isolate indexa formatos válidos, conserva favoritos, revincula archivos movidos y detecta eliminados',
    () async {
      // Creamos archivos de prueba (formatos válidos + ignorados).
      final song1 = File(p.join(musicDir.path, '01 - Amanecer.mp3'))
        ..writeAsBytesSync(List<int>.filled(4096, 11));
      final song2 = File(p.join(musicDir.path, '02 - Horizonte.flac'))
        ..writeAsBytesSync(List<int>.filled(4096, 22));
      File(p.join(musicDir.path, 'notas.txt')).writeAsStringSync('ignorar');
      final hiddenDir = Directory(p.join(musicDir.path, '.hidden'))
        ..createSync();
      File(p.join(hiddenDir.path, 'oculta.mp3'))
          .writeAsBytesSync(List<int>.filled(2048, 33));

      await db.musicFoldersDao.addFolder(musicDir.path);

      // 1. Escaneo inicial.
      final progressLog = <ScanPhase>[];
      final firstScan = await scannerService.scanAllFolders(
        onProgress: (p) => progressLog.add(p.phase),
      );

      expect(firstScan.phase, ScanPhase.completed);
      expect(firstScan.totalFiles, 2);
      expect(firstScan.addedCount, 2);
      expect(progressLog, contains(ScanPhase.discovering));
      expect(progressLog, contains(ScanPhase.scanning));
      expect(progressLog, contains(ScanPhase.saving));

      final initialTracks = await db.tracksDao.getAllTracks();
      expect(initialTracks, hasLength(2));

      // Marcamos song1 como favorita y con 9 reproducciones para probar preservación.
      final track1 = initialTracks.firstWhere(
        (t) => t.fileName == '01 - Amanecer.mp3',
      );
      await (db.update(db.tracks)..where((t) => t.id.equals(track1.id))).write(
        const TracksCompanion(isFavorite: Value(true), playCount: Value(9)),
      );

      // 2. Movemos song1 a una subcarpeta y eliminamos song2 del disco.
      final subDir = Directory(p.join(musicDir.path, 'AlbumNuevo'))
        ..createSync();
      final movedSong1Path = p.join(subDir.path, '01 - Amanecer.mp3');
      await song1.rename(movedSong1Path);
      await song2.delete();

      final secondScan = await scannerService.scanAllFolders(
        onProgress: (_) {},
      );

      expect(secondScan.phase, ScanPhase.completed);
      expect(secondScan.relinkedCount, 1);
      expect(secondScan.missingCount, 1);
      expect(secondScan.addedCount, 0);

      final afterTracks = await db.tracksDao.getAllTracks();
      expect(afterTracks, hasLength(2));

      // song1 conservó su UUID, favorito y contador de reproducciones tras moverse.
      final relinked = afterTracks.firstWhere((t) => t.id == track1.id);
      expect(relinked.isMissing, isFalse);
      expect(relinked.filePath, equals(p.normalize(movedSong1Path)));
      expect(relinked.isFavorite, isTrue);
      expect(relinked.playCount, 9);

      // song2 fue marcada como faltante en vez de eliminarse.
      final missing = afterTracks.firstWhere(
        (t) => t.fileName == '02 - Horizonte.flac',
      );
      expect(missing.isMissing, isTrue);
    },
  );
}
