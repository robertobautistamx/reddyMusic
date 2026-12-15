import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reddy_music/core/database/app_database.dart';
import 'package:reddy_music/core/database/database_provider.dart';
import 'package:reddy_music/features/library/library_screen.dart';
import 'package:reddy_music/features/library/models/library_models.dart';

Future<void> _seedSampleLibrary(AppDatabase db) async {
  await db.tracksDao.upsertScannedTracks([
    TracksCompanion.insert(
      id: 't1',
      filePath: const Value('/music/brisa.mp3'),
      fileName: 'brisa.mp3',
      title: 'Brisa Nocturna',
      artist: const Value('Luna Roja'),
      album: const Value('Ecos'),
      trackNumber: const Value(2),
      durationMs: const Value(210000),
      addedAt: Value(DateTime(2026, 1, 10)),
    ),
    TracksCompanion.insert(
      id: 't2',
      filePath: const Value('/music/alba.mp3'),
      fileName: 'alba.mp3',
      title: 'Alba',
      artist: const Value('Luna Roja'),
      album: const Value('Ecos'),
      trackNumber: const Value(1),
      durationMs: const Value(180000),
      addedAt: Value(DateTime(2026, 2, 15)),
    ),
    TracksCompanion.insert(
      id: 't3',
      filePath: const Value('/music/cielo.flac'),
      fileName: 'cielo.flac',
      title: 'Cielo Eléctrico',
      artist: const Value('Astro Sur'),
      album: const Value('Órbita'),
      trackNumber: const Value(1),
      durationMs: const Value(305000),
      addedAt: Value(DateTime(2026, 3, 20)),
    ),
    TracksCompanion.insert(
      id: 't4',
      filePath: const Value('/music/perdida.mp3'),
      fileName: 'perdida.mp3',
      title: 'Pista Perdida',
      artist: const Value('Fantasma'),
      album: const Value('Archivo'),
      isMissing: const Value(true),
      durationMs: const Value(120000),
    ),
  ]);
}

void main() {
  group('Consultas SQLite de Biblioteca (TracksDao)', () {
    late AppDatabase db;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      await _seedSampleLibrary(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('ordena correctamente A-Z, Z-A, duración y fecha de agregado, excluyendo faltantes', () async {
      final asc = await db.tracksDao
          .watchLibraryTracks(sort: TrackSortOption.titleAsc)
          .first;
      expect(asc.map((t) => t.title), [
        'Alba',
        'Brisa Nocturna',
        'Cielo Eléctrico',
      ]);

      final desc = await db.tracksDao
          .watchLibraryTracks(sort: TrackSortOption.titleDesc)
          .first;
      expect(desc.map((t) => t.title), [
        'Cielo Eléctrico',
        'Brisa Nocturna',
        'Alba',
      ]);

      final byDuration = await db.tracksDao
          .watchLibraryTracks(sort: TrackSortOption.durationDesc)
          .first;
      expect(byDuration.first.title, 'Cielo Eléctrico');

      final recent = await db.tracksDao.watchRecentTracks().first;
      expect(recent.first.title, 'Cielo Eléctrico');
      expect(recent.last.title, 'Brisa Nocturna');
    });

    test('busca instantáneamente por título, artista o álbum', () async {
      final byArtist = await db.tracksDao
          .watchLibraryTracks(query: 'astro')
          .first;
      expect(byArtist.map((t) => t.id), ['t3']);

      final byAlbum = await db.tracksDao
          .watchLibraryTracks(query: 'ecos')
          .first;
      expect(byAlbum.map((t) => t.id), ['t2', 't1']);
    });

    test('agrupa álbumes y artistas correctamente y respeta orden de pista en álbum', () async {
      final albums = await db.tracksDao.watchAlbums().first;
      expect(albums, hasLength(2));
      final ecos = albums.firstWhere((a) => a.album == 'Ecos');
      expect(ecos.trackCount, 2);
      expect(ecos.totalDurationMs, 390000);

      final albumTracks = await db.tracksDao.watchTracksByAlbum('Ecos').first;
      expect(albumTracks.map((t) => t.title), ['Alba', 'Brisa Nocturna']);

      final artists = await db.tracksDao.watchArtists().first;
      expect(artists, hasLength(2));
      final luna = artists.firstWhere((a) => a.artist == 'Luna Roja');
      expect(luna.trackCount, 2);
      expect(luna.albumCount, 1);
    });

    test('marca y consulta favoritos en SQLite', () async {
      await db.tracksDao.setFavorite('t2', isFavorite: true);
      final favorites = await db.tracksDao
          .watchLibraryTracks(favoritesOnly: true)
          .first;
      expect(favorites.map((t) => t.id), ['t2']);
    });
  });

  testWidgets(
    'LibraryScreen permite buscar, marcar favorito y abrir detalle de álbum',
    (WidgetTester tester) async {
      final testDb = AppDatabase(NativeDatabase.memory());
      await _seedSampleLibrary(testDb);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(testDb)],
          child: MaterialApp(home: LibraryScreen(onOpenSettings: () {})),
        ),
      );
      await tester.pumpAndSettle();

      // Vemos las 3 canciones activas (y NO la marcada como isMissing).
      expect(find.text('Alba'), findsOneWidget);
      expect(find.text('Brisa Nocturna'), findsOneWidget);
      expect(find.text('Cielo Eléctrico'), findsOneWidget);
      expect(find.text('Pista Perdida'), findsNothing);

      // Buscador instantáneo.
      await tester.enterText(find.byType(TextField), 'Astro');
      await tester.pumpAndSettle();
      expect(find.text('Cielo Eléctrico'), findsOneWidget);
      expect(find.text('Alba'), findsNothing);

      // Marcamos favorito desde la lista.
      await tester.tap(find.byIcon(Icons.favorite_border_rounded).first);
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);

      // Limpiamos búsqueda y pasamos a la pestaña Álbumes.
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Álbumes'));
      await tester.pumpAndSettle();
      expect(find.text('Ecos'), findsOneWidget);

      // Abrimos el detalle del álbum "Ecos".
      await tester.tap(find.text('Ecos'));
      await tester.pumpAndSettle();
      expect(find.text('Alba'), findsOneWidget);
      expect(find.text('Brisa Nocturna'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
      await testDb.close();
    },
  );
}
