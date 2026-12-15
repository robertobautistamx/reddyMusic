import 'dart:math';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reddy_music/core/audio/playback_queue.dart';
import 'package:reddy_music/core/audio/player_state.dart';
import 'package:reddy_music/core/audio/wrapped_playback_tracker.dart';
import 'package:reddy_music/core/database/app_database.dart';
import 'package:reddy_music/core/database/database_provider.dart';
import 'package:reddy_music/main.dart';

Track _fakeTrack(String id, String title, {int durationMs = 180000}) {
  final now = DateTime(2026, 6, 1);
  return Track(
    id: id,
    filePath: '/music/$id.mp3',
    fileName: '$id.mp3',
    fileSize: 1024,
    partialHash: 'hash_$id',
    isMissing: false,
    title: title,
    artist: 'Artista $id',
    album: 'Álbum $id',
    albumArtist: null,
    genre: 'Indie',
    trackNumber: 1,
    discNumber: 1,
    year: 2026,
    durationMs: durationMs,
    coverPath: null,
    isFavorite: false,
    playCount: 0,
    addedAt: now,
    updatedAt: now,
  );
}

void main() {
  group('PlaybackQueue (Cola Up Next, Shuffle y Repeat)', () {
    test('playNext, addToEnd y reorder mantienen la canción activa intacta', () {
      final queue = PlaybackQueue(random: Random(42));
      final a = _fakeTrack('a', 'Canción A');
      final b = _fakeTrack('b', 'Canción B');
      final c = _fakeTrack('c', 'Canción C');
      final d = _fakeTrack('d', 'Canción D');

      queue.setQueue([a, b], initialIndex: 0);
      expect(queue.currentTrack?.id, 'a');

      // Reproducir a continuación inserta justo después de A.
      queue.playNext(c);
      expect(queue.queue.map((t) => t.id), ['a', 'c', 'b']);

      // Agregar al final añade D al final.
      queue.addToEnd(d);
      expect(queue.queue.map((t) => t.id), ['a', 'c', 'b', 'd']);

      // Reordenamos B (índice 2) antes de A (índice 0): A debe seguir activa en índice 1.
      queue.reorder(2, 0);
      expect(queue.queue.map((t) => t.id), ['b', 'a', 'c', 'd']);
      expect(queue.currentIndex, 1);
      expect(queue.currentTrack?.id, 'a');
    });

    test('toggleShuffle mantiene canción actual y restaura orden original al desactivar', () {
      final queue = PlaybackQueue(random: Random(7));
      final tracks = [
        _fakeTrack('1', 'Uno'),
        _fakeTrack('2', 'Dos'),
        _fakeTrack('3', 'Tres'),
        _fakeTrack('4', 'Cuatro'),
      ];

      queue.setQueue(tracks, initialIndex: 2);
      expect(queue.currentTrack?.id, '3');

      queue.toggleShuffle();
      expect(queue.shuffleEnabled, isTrue);
      expect(queue.currentIndex, 0);
      expect(queue.currentTrack?.id, '3');

      queue.toggleShuffle();
      expect(queue.shuffleEnabled, isFalse);
      expect(queue.queue.map((t) => t.id), ['1', '2', '3', '4']);
      expect(queue.currentTrack?.id, '3');
      expect(queue.currentIndex, 2);
    });

    test('RepeatModeSetting controla avance al final de la cola', () {
      final queue = PlaybackQueue();
      queue.setQueue([_fakeTrack('1', 'Uno'), _fakeTrack('2', 'Dos')], initialIndex: 1);

      // Repeat off: no avanza más allá de la última pista.
      expect(queue.moveNext(autoAdvance: true), isFalse);

      // Repeat all: vuelve al índice 0.
      queue.setRepeatMode(RepeatModeSetting.all);
      expect(queue.moveNext(autoAdvance: true), isTrue);
      expect(queue.currentIndex, 0);

      // Repeat one: autoAdvance se queda en el mismo índice.
      queue.setRepeatMode(RepeatModeSetting.one);
      expect(queue.moveNext(autoAdvance: true), isTrue);
      expect(queue.currentIndex, 0);
    });
  });

  group('WrappedPlaybackTracker (Historial de escuchas en SQLite)', () {
    late AppDatabase db;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      await db.tracksDao.upsertScannedTracks([
        TracksCompanion.insert(
          id: 'track-w1',
          filePath: const Value('/music/w1.mp3'),
          fileName: 'w1.mp3',
          title: 'Ritmo Nocturno',
          durationMs: const Value(200000),
        ),
      ]);
    });

    tearDown(() async {
      await db.close();
    });

    test('ignora pausas y registra evento + incrementa playCount al superar umbral', () async {
      var fakeNow = DateTime(2026, 7, 15, 22, 10, 0);
      final tracker = WrappedPlaybackTracker(
        playbackEventsDao: db.playbackEventsDao,
        settingsDao: db.settingsDao,
        clock: () => fakeNow,
        deviceTypeOverride: 'windows',
      );

      final track = (await db.tracksDao.getAllTracks()).first;

      // 1. Escucha corta (10 s) no debe registrarse.
      await tracker.onTrackChanged(track, isPlaying: true);
      fakeNow = fakeNow.add(const Duration(seconds: 10));
      expect(await tracker.flushCurrentSession(), isFalse);
      expect(await db.playbackEventsDao.getAllEvents(), isEmpty);

      // 2. Escucha de 20 s -> pausa de 10 min -> 25 s más = 45 s reales (> 30 s).
      await tracker.onTrackChanged(track, isPlaying: true);
      fakeNow = fakeNow.add(const Duration(seconds: 20));
      tracker.onPlayingStateChanged(false);
      fakeNow = fakeNow.add(const Duration(minutes: 10)); // pausa no cuenta
      tracker.onPlayingStateChanged(true);
      fakeNow = fakeNow.add(const Duration(seconds: 25));

      expect(await tracker.flushCurrentSession(), isTrue);

      final events = await db.playbackEventsDao.getAllEvents();
      expect(events, hasLength(1));
      expect(events.first.durationPlayedMs, 45000);
      expect(events.first.localHour, 22);
      expect(events.first.deviceType, 'windows');

      final updatedTrack = (await db.tracksDao.getAllTracks()).first;
      expect(updatedTrack.playCount, 1);
    });
  });

  testWidgets(
    'Tocar una canción muestra el MiniPlayer y abre la pantalla de reproducción y la cola',
    (WidgetTester tester) async {
      final testDb = AppDatabase(NativeDatabase.memory());
      await testDb.tracksDao.upsertScannedTracks([
        TracksCompanion.insert(
          id: 'p1',
          filePath: const Value('/music/p1.mp3'),
          fileName: 'p1.mp3',
          title: 'Melodía Solar',
          artist: const Value('Banda Sur'),
          album: const Value('Verano'),
          durationMs: const Value(195000),
        ),
      ]);

      tester.view.physicalSize = const Size(430, 860);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(testDb)],
          child: const ReddyMusicApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Al inicio no hay minireproductor visible.
      expect(find.byIcon(Icons.pause_rounded), findsNothing);

      // Navegamos a Biblioteca y tocamos la canción: aparece el MiniPlayer en reproducción.
      await tester.tap(find.text('Biblioteca'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Melodía Solar').first);
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.pause_rounded), findsWidgets);

      // Tocamos el MiniPlayer (por el artista) para abrir NowPlayingScreen.
      await tester.tap(find.text('Banda Sur').last);
      await tester.pumpAndSettle();
      expect(find.text('REPRODUCIENDO'), findsOneWidget);
      expect(find.byIcon(Icons.shuffle_rounded), findsOneWidget);
      expect(find.byIcon(Icons.repeat_rounded), findsOneWidget);

      // Abrimos la cola de reproducción desde NowPlayingScreen.
      await tester.tap(find.byIcon(Icons.queue_music_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Cola de reproducción'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
      await testDb.close();
    },
  );
}
