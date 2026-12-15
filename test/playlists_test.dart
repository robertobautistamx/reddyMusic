import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reddy_music/core/database/app_database.dart';
import 'package:reddy_music/core/database/database_provider.dart';
import 'package:reddy_music/features/playlists/playlists_screen.dart';
import 'package:reddy_music/features/playlists/screens/playlist_detail_screen.dart';

Future<void> _seedTracks(AppDatabase db) async {
  await db.tracksDao.upsertScannedTracks([
    TracksCompanion.insert(
      id: 't1',
      filePath: const Value('/music/uno.mp3'),
      fileName: 'uno.mp3',
      title: 'Canción Uno',
      artist: const Value('Banda Alfa'),
      album: const Value('Inicio'),
      durationMs: const Value(180000),
    ),
    TracksCompanion.insert(
      id: 't2',
      filePath: const Value('/music/dos.mp3'),
      fileName: 'dos.mp3',
      title: 'Canción Dos',
      artist: const Value('Banda Beta'),
      album: const Value('Medio'),
      durationMs: const Value(200000),
    ),
    TracksCompanion.insert(
      id: 't3',
      filePath: const Value(null),
      fileName: 'perdida.flac',
      title: 'Pista Sin Archivo',
      artist: const Value('Backup Antiguo'),
      album: const Value('Importado'),
      isMissing: const Value(true),
      durationMs: const Value(240000),
    ),
  ]);
}

void main() {
  group('PlaylistsDao (CRUD, orden exacto y pistas sin archivo)', () {
    late AppDatabase db;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      await _seedTracks(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('crea, edita, agrega, reordena conservando posición exacta y elimina en cascada', () async {
      final playlistId = await db.playlistsDao.createPlaylist(
        name: 'Trabajo',
        description: 'Instrumental',
      );

      await db.playlistsDao.updatePlaylist(
        playlistId: playlistId,
        name: 'Programación Nocturna',
        description: 'Lo-fi y synthwave',
      );

      await db.playlistsDao.addTracksToPlaylist(playlistId, ['t1', 't2', 't3']);

      var entries = await db.playlistsDao
          .watchPlaylistEntries(playlistId)
          .first;
      expect(entries.map((e) => e.track.id), ['t1', 't2', 't3']);
      expect(entries.map((e) => e.position), [0, 1, 2]);
      expect(entries[2].isFileMissing, isTrue);

      // Reordenamos t3 (índice 2) al índice 0.
      await db.playlistsDao.reorderEntries(
        playlistId: playlistId,
        oldIndex: 2,
        newIndex: 0,
      );

      entries = await db.playlistsDao.watchPlaylistEntries(playlistId).first;
      expect(entries.map((e) => e.track.id), ['t3', 't1', 't2']);
      expect(entries.map((e) => e.position), [0, 1, 2]);

      // Verificamos el resumen: 3 canciones, 1 sin archivo.
      final summaries = await db.playlistsDao.watchPlaylists().first;
      expect(summaries, hasLength(1));
      expect(summaries.first.playlist.name, 'Programación Nocturna');
      expect(summaries.first.trackCount, 3);
      expect(summaries.first.missingCount, 1);

      // Quitamos t1 y verificamos reindexación 0..1.
      final t1Entry = entries.firstWhere((e) => e.track.id == 't1');
      await db.playlistsDao.removeEntryFromPlaylist(
        playlistId: playlistId,
        entryId: t1Entry.entryId,
      );

      entries = await db.playlistsDao.watchPlaylistEntries(playlistId).first;
      expect(entries.map((e) => e.track.id), ['t3', 't2']);
      expect(entries.map((e) => e.position), [0, 1]);

      // Eliminar la playlist borra también sus filas en playlist_tracks.
      await db.playlistsDao.deletePlaylist(playlistId);
      expect(await db.select(db.playlistTracks).get(), isEmpty);
    });
  });

  testWidgets(
    'PlaylistsScreen crea una playlist y PlaylistDetailScreen marca pistas sin archivo',
    (WidgetTester tester) async {
      final testDb = AppDatabase(NativeDatabase.memory());
      await _seedTracks(testDb);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(testDb)],
          child: const MaterialApp(home: PlaylistsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Estado vacío inicial -> creamos playlist desde la UI.
      expect(
        find.text('Todavía no tienes playlists personalizadas'),
        findsOneWidget,
      );
      await tester.tap(find.text('Crear primera playlist'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).first, 'Favoritas PC');
      await tester.tap(find.text('Crear'));
      await tester.pumpAndSettle();

      expect(find.text('Favoritas PC'), findsOneWidget);

      // Agregamos una canción normal y una canción sin archivo a esa playlist.
      final summaries = await testDb.playlistsDao.watchPlaylists().first;
      final playlistId = summaries.first.playlist.id;
      await testDb.playlistsDao.addTracksToPlaylist(playlistId, ['t1', 't3']);
      await tester.pumpAndSettle();

      expect(find.text('1 sin archivo'), findsOneWidget);

      // Abrimos el detalle y comprobamos la marca "Archivo no encontrado".
      await tester.tap(find.text('Favoritas PC'));
      await tester.pumpAndSettle();

      expect(find.byType(PlaylistDetailScreen), findsOneWidget);
      expect(find.text('Canción Uno'), findsOneWidget);
      expect(find.text('Pista Sin Archivo'), findsOneWidget);
      expect(find.text('Archivo no encontrado'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
      await testDb.close();
    },
  );
}
