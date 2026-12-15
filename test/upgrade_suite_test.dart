import 'dart:math';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reddy_music/core/audio/audio_effects_state.dart';
import 'package:reddy_music/core/audio/playback_queue.dart';
import 'package:reddy_music/core/audio/player_provider.dart';
import 'package:reddy_music/core/audio/reddy_audio_handler.dart';
import 'package:reddy_music/core/database/app_database.dart';
import 'package:reddy_music/core/database/database_provider.dart';
import 'package:reddy_music/core/theme/cover_palette_service.dart';
import 'package:reddy_music/features/lyrics/services/lyrics_service.dart';
import 'package:reddy_music/features/onboarding/onboarding_screen.dart';
import 'package:reddy_music/features/personalization/models/personalization_models.dart';
import 'package:reddy_music/features/personalization/personalization_screen.dart';
import 'package:reddy_music/features/personalization/providers/personalization_provider.dart';
import 'package:reddy_music/features/player/screens/now_playing_screen.dart';
import 'package:reddy_music/features/premium/feature_access_service.dart';
import 'package:reddy_music/features/premium/premium_screen.dart';
import 'package:reddy_music/features/search/search_screen.dart';
import 'package:reddy_music/features/search/services/smart_search_engine.dart';

Track _track(
  String id, {
  required String title,
  String artist = 'Artista Local',
  String album = 'Álbum Local',
  String? genre = 'Pop',
  int durationMs = 210000,
}) {
  final now = DateTime(2026, 8, 1);
  return Track(
    id: id,
    filePath: '/music/$id.mp3',
    fileName: '$id.mp3',
    fileSize: 4096,
    partialHash: 'hash_$id',
    isMissing: false,
    title: title,
    artist: artist,
    album: album,
    albumArtist: null,
    genre: genre,
    trackNumber: 1,
    discNumber: 1,
    year: 2026,
    durationMs: durationMs,
    bitrate: 320000,
    sampleRate: 44100,
    embeddedLyrics: null,
    fileModifiedAt: now,
    coverPath: null,
    isFavorite: false,
    playCount: 0,
    addedAt: now,
    updatedAt: now,
  );
}

void main() {
  group('SmartSearchEngine (acentos, multi-token y tolerancia a typos)', () {
    final tracks = [
      _track('1', title: 'Canción del Corazón', artist: 'José José', album: 'Clásicos'),
      _track('2', title: 'Noche Eléctrica', artist: 'Soda Stereo', album: 'Sueño'),
      _track('3', title: 'Música Ligera', artist: 'Soda Stereo', album: 'Canción Animal'),
    ];

    test('ignora acentos, mayúsculas y espacios extra', () async {
      final res = await SmartSearchEngine.search(
        rawQuery: '   cancion   CORAZON  ',
        allTracks: tracks,
        allArtists: const [],
        allAlbums: const [],
        allFolders: const [],
        allPlaylists: const [],
      );
      expect(res.tracks, isNotEmpty);
      expect(res.tracks.first.id, '1');
    });

    test('permite buscar por artista y canción al mismo tiempo', () async {
      final res = await SmartSearchEngine.search(
        rawQuery: 'soda ligera',
        allTracks: tracks,
        allArtists: const [],
        allAlbums: const [],
        allFolders: const [],
        allPlaylists: const [],
      );
      expect(res.tracks, isNotEmpty);
      expect(res.tracks.first.id, '3');
    });

    test('tolera pequeños errores ortográficos (Levenshtein)', () async {
      final res = await SmartSearchEngine.search(
        rawQuery: 'electrka',
        allTracks: tracks,
        allArtists: const [],
        allAlbums: const [],
        allFolders: const [],
        allPlaylists: const [],
      );
      expect(res.tracks, isNotEmpty);
      expect(res.tracks.first.id, '2');
    });
  });

  group('LyricsService (parseo LRC sincronizado y offset)', () {
    test('parsea marcas [mm:ss.xx] y calcula la línea activa con offset', () {
      const lrc = '''
[ar:Banda Prueba]
[00:05.00] Primera línea
[00:12.50] Segunda línea
[00:20.00] Tercera línea
''';
      final loaded = LyricsService.parse(lrc, offsetMs: 500);
      expect(loaded.isSynced, isTrue);
      expect(loaded.lines, hasLength(3));
      expect(loaded.activeLineIndex(const Duration(seconds: 4)), -1);
      // Con offset +500ms, en 00:04.60 -> 00:05.10 >= 00:05.00 (índice 0)
      expect(
        loaded.activeLineIndex(const Duration(milliseconds: 4600)),
        0,
      );
      expect(loaded.activeLineIndex(const Duration(seconds: 15)), 1);
      expect(loaded.activeLineIndex(const Duration(seconds: 25)), 2);
    });

    test('soporta texto plano sin marcas de tiempo', () {
      final loaded = LyricsService.parse('Verso 1\nVerso 2');
      expect(loaded.isSynced, isFalse);
      expect(loaded.lines, hasLength(2));
      expect(loaded.activeLineIndex(const Duration(seconds: 10)), -1);
    });
  });

  group('CoverPalette WCAG & AppPersonalization JSON', () {
    test('calcula contraste legible WCAG sobre fondos claros y oscuros', () {
      expect(CoverPalette.bestOnColor(Colors.black), Colors.white);
      expect(CoverPalette.bestOnColor(Colors.white), const Color(0xFF111114));
      final readable = CoverPalette.ensureReadableAccent(
        const Color(0xFF1A1A22),
        Colors.black,
      );
      expect(CoverPalette.contrastRatio(readable, Colors.black), greaterThan(3.0));
    });

    test('persiste y serializa AppPersonalization + valida JSON de temas', () async {
      final db = AppDatabase(NativeDatabase.memory());
      final container = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
      );
      addTearDown(() async {
        container.dispose();
        await db.close();
      });

      final notifier = container.read(personalizationProvider.notifier);
      await notifier.modify(
        (c) => c.copyWith(
          themePreset: ThemePresetId.amoled,
          playerDesign: PlayerDesignStyle.vinyl,
          miniPlayerStyle: MiniPlayerStyle.capsule,
          playerScrollMode: PlayerScrollNavigationMode.horizontal,
        ),
      );

      final exported = container
          .read(activePersonalizationProvider)
          .exportThemeJson('Mi AMOLED');
      final importedName = await notifier.importThemeJson(exported);
      expect(importedName, 'Mi AMOLED');

      expect(
        () => notifier.importThemeJson('{"type": "invalido"}'),
        throwsFormatException,
      );
    });
  });

  group('PlaybackQueue avanzado (undo, multi-remove y duplicados)', () {
    test('permite deshacer eliminación y soporta canciones duplicadas en cola', () {
      final q = PlaybackQueue(random: Random(1));
      final t1 = _track('a', title: 'A');
      final t2 = _track('b', title: 'B');
      q.setQueue([t1, t2, t1], initialIndex: 0);

      q.removeAt(2);
      expect(q.queue, hasLength(2));
      expect(q.canUndoRemoval, isTrue);

      expect(q.undoLastRemoval(), isTrue);
      expect(q.queue, hasLength(3));

      q.removeMultiple({1, 2});
      expect(q.queue, hasLength(1));
      expect(q.currentTrack?.id, 'a');
    });
  });

  group('ReddyAudioHandler (cambios rápidos, A–B, timer y sesión)', () {
    test('actualiza velocidad, crossfade, A–B y temporizador sin error', () async {
      final db = AppDatabase(NativeDatabase.memory());
      final handler = ReddyAudioHandler(
        database: db,
        enableAudioEngine: false,
      );
      addTearDown(() async {
        await handler.disposeResources();
        await db.close();
      });

      final list = [
        _track('r1', title: 'Uno'),
        _track('r2', title: 'Dos'),
        _track('r3', title: 'Tres'),
      ];
      await handler.playQueue(list, initialIndex: 0);
      await handler.playAtIndex(2);
      expect(handler.uiState.currentTrack?.id, 'r3');

      await handler.setSpeed(1.25);
      await handler.setCrossfadeSeconds(6);
      expect(handler.uiState.effects.speed, 1.25);
      expect(handler.uiState.effects.crossfadeSeconds, 6);

      handler.setAbLoopPointA(const Duration(seconds: 10));
      handler.setAbLoopPointB(const Duration(seconds: 25));
      expect(handler.uiState.isAbLoopActive, isTrue);
      handler.clearAbLoop();
      expect(handler.uiState.isAbLoopActive, isFalse);

      handler.setSleepTimerMode(SleepTimerMode.endOfTrack);
      expect(handler.uiState.isSleepTimerActive, isTrue);
      handler.cancelSleepTimer();
      expect(handler.uiState.isSleepTimerActive, isFalse);
    });
  });

  group('Pruebas de Widgets (Búsqueda, Personalización, Premium, Scroll Player y Onboarding)', () {
    testWidgets('SearchScreen muestra barra accesible, categorías y estado vacío amigable', (
      WidgetTester tester,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());
      await db.tracksDao.upsertScannedTracks([
        TracksCompanion.insert(
          id: 's1',
          filePath: const Value('/music/s1.mp3'),
          fileName: 's1.mp3',
          title: 'Sol Naciente',
          artist: const Value('Orquesta Luz'),
          album: const Value('Amanecer'),
          durationMs: const Value(200000),
        ),
      ]);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            home: SearchScreen(
              onNavigateLibraryTab: (_) {},
              onNavigateFavorites: () {},
              onOpenSettings: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Buscar canciones, artistas, álbumes o carpetas'),
        findsOneWidget,
      );
      expect(find.text('Explorar por categoría'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'xyz_inexistente_999');
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(find.text('No encontramos esa canción.'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
      await db.close();
    });

    testWidgets('PremiumScreen muestra todas las funciones gratis y sin bloqueos', (
      WidgetTester tester,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());
      const access = FeatureAccessService();
      for (final f in PremiumFeature.values) {
        expect(access.isFeatureEnabled(f), isTrue);
      }

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: const MaterialApp(home: PremiumScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Premium · Gratis por ahora'), findsOneWidget);
      expect(find.text('Animaciones avanzadas'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
      await db.close();
    });

    testWidgets('PersonalizationScreen actualiza vista previa en vivo y guarda tema AMOLED', (
      WidgetTester tester,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());
      tester.view.physicalSize = const Size(430, 860);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: const MaterialApp(home: PersonalizationScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('AMOLED negro puro'));
      await tester.pumpAndSettle();
      expect(find.text('Sin guardar'), findsOneWidget);

      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(find.text('Sin guardar'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
      await db.close();
    });

    testWidgets('NowPlayingScreen cambia de canción con scroll vertical y soporta pantallas pequeñas', (
      WidgetTester tester,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());
      final handler = ReddyAudioHandler(database: db, enableAudioEngine: false);
      await handler.playQueue([
        _track('np1', title: 'Canción Primera con Nombre Muy Largo para Probar Truncado'),
        _track('np2', title: 'Canción Segunda'),
      ], initialIndex: 0);

      // Pantalla pequeña (360x680) + escala accesible 1.2x
      tester.view.physicalSize = const Size(360, 680);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            audioHandlerProvider.overrideWithValue(handler),
          ],
          child: const MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(1.2)),
              child: NowPlayingScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(PageView), findsOneWidget);
      // Deslizamos hacia arriba para avanzar a la segunda canción.
      await tester.drag(find.byType(PageView), const Offset(0, -350));
      await tester.pumpAndSettle();
      expect(handler.uiState.currentTrack?.id, 'np2');

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
      await handler.disposeResources();
      await db.close();
    });

    testWidgets('OnboardingScreen es opcional y permite omitir', (
      WidgetTester tester,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());
      var completed = false;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            home: OnboardingScreen(onCompleted: () => completed = true),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Bienvenido a Reddy Music'), findsOneWidget);
      await tester.tap(find.text('Omitir'));
      await tester.pumpAndSettle();
      expect(completed, isTrue);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
      await db.close();
    });
  });
}
