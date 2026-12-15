import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reddy_music/core/database/app_database.dart';
import 'package:reddy_music/core/database/database_provider.dart';
import 'package:reddy_music/features/wrapped/models/wrapped_models.dart';
import 'package:reddy_music/features/wrapped/wrapped_screen.dart';

Future<void> _seedWrappedData(AppDatabase db) async {
  await db.tracksDao.upsertScannedTracks([
    TracksCompanion.insert(
      id: 'w1',
      filePath: const Value('/music/neon.mp3'),
      fileName: 'neon.mp3',
      title: 'Noche Neón',
      artist: const Value('Synth Sur'),
      album: const Value('Horizonte'),
      genre: const Value('Synthwave'),
      durationMs: const Value(240000),
    ),
    TracksCompanion.insert(
      id: 'w2',
      filePath: const Value('/music/bruma.flac'),
      fileName: 'bruma.flac',
      title: 'Bruma',
      artist: const Value('Luna Roja'),
      album: const Value('Ecos'),
      genre: const Value('Indie'),
      durationMs: const Value(600000),
    ),
  ]);

  // 3 días consecutivos (30 Ene -> 31 Ene -> 1 Feb 2026) + 1 día aislado en Marzo.
  // Mezclamos PC (windows: 65 % del tiempo) y Celular (android: 35 % del tiempo).
  // Total = 100 minutos: 65 min PC + 35 min Celular.
  await db.playbackEventsDao.recordPlaybackEvent(
    eventId: 'e1',
    trackId: 'w1',
    playedAt: DateTime(2026, 1, 30, 22, 0),
    durationPlayedMs: 20 * 60000,
    completed: true,
    deviceId: 'pc-1',
    deviceType: 'windows',
  );
  await db.playbackEventsDao.recordPlaybackEvent(
    eventId: 'e2',
    trackId: 'w1',
    playedAt: DateTime(2026, 1, 31, 23, 15),
    durationPlayedMs: 25 * 60000,
    completed: true,
    deviceId: 'pc-1',
    deviceType: 'windows',
  );
  await db.playbackEventsDao.recordPlaybackEvent(
    eventId: 'e3',
    trackId: 'w1',
    playedAt: DateTime(2026, 2, 1, 1, 10),
    durationPlayedMs: 20 * 60000,
    completed: true,
    deviceId: 'pc-1',
    deviceType: 'windows',
  );
  await db.playbackEventsDao.recordPlaybackEvent(
    eventId: 'e4',
    trackId: 'w2',
    playedAt: DateTime(2026, 3, 10, 15, 0),
    durationPlayedMs: 35 * 60000,
    completed: true,
    deviceId: 'mob-1',
    deviceType: 'android',
  );
}

void main() {
  group('Motor analítico Wrapped (computeWrappedReport + SQLite)', () {
    late AppDatabase db;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      await _seedWrappedData(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('calcula tiempo total, tops, mes pico, nocturno, racha de 3 días y 65 % PC / 35 % Celular', () async {
      final rows = await db.playbackEventsDao.watchEventsWithTracks().first;
      final report = computeWrappedReport(
        rows: rows,
        filter: const WrappedFilter(
          periodType: WrappedPeriodType.allTime,
          selectedYear: 2026,
        ),
      );

      expect(report.totalEvents, 4);
      expect(report.totalMinutes, 100);
      expect(report.uniqueTracksCount, 2);
      expect(report.uniqueArtistsCount, 2);

      expect(report.topTracks.first.title, 'Noche Neón');
      expect(report.topArtists.first.title, 'Synth Sur');
      expect(report.topAlbums.first.title, 'Horizonte');
      expect(report.topGenres.first.title, 'Synthwave');

      expect(report.mostRepeatedTrack?.title, 'Noche Neón');
      expect(report.mostRepeatedTrack?.playCount, 3);

      // Enero tiene 45 min > Marzo 35 min > Febrero 20 min.
      expect(report.peakMonth?.month, 1);
      expect(report.peakMonth?.year, 2026);

      // 65 min entre 22h-01h vs 35 min a las 15h => Nocturno.
      expect(report.habit?.dominant, ListeningHabit.night);

      // 30 Ene -> 31 Ene -> 1 Feb = racha máxima de 3 días consecutivos.
      expect(report.maxStreakDays, 3);

      // 65 min PC y 35 min Celular.
      expect(report.deviceSplit.pcPercent, 65);
      expect(report.deviceSplit.mobilePercent, 35);
      expect(
        report.deviceSplit.summaryHeadline,
        '65 % en PC y 35 % en Celular',
      );
    });
  });

  testWidgets(
    'WrappedScreen filtra a Histórico y muestra tarjetas de resumen y comparativa',
    (WidgetTester tester) async {
      final testDb = AppDatabase(NativeDatabase.memory());
      await _seedWrappedData(testDb);

      tester.view.physicalSize = const Size(1100, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(testDb)],
          child: const MaterialApp(home: WrappedScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Cambiamos a Todo para incluir todos los eventos de prueba.
      await tester.tap(find.text('Todo'));
      await tester.pumpAndSettle();

      expect(find.text('1 h 40 min'), findsOneWidget);
      expect(find.text('Enero 2026'), findsOneWidget);
      expect(find.text('Nocturno'), findsOneWidget);
      expect(find.text('3 días'), findsOneWidget);
      expect(find.text('65 % en PC y 35 % en Celular'), findsOneWidget);
      expect(find.text('Top 2 canciones'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Géneros frecuentes'),
        240,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Top 2 artistas'), findsOneWidget);
      expect(find.text('Álbumes más escuchados'), findsOneWidget);
      expect(find.text('Géneros frecuentes'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
      await testDb.close();
    },
  );
}
