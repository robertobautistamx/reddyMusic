import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio_media_kit/just_audio_media_kit.dart';

import 'core/audio/player_provider.dart';
import 'core/audio/reddy_audio_handler.dart';
import 'core/audio/wrapped_playback_tracker.dart';
import 'core/database/app_database.dart';
import 'core/database/database_provider.dart';
import 'core/theme/app_theme.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/personalization/models/personalization_models.dart';
import 'features/personalization/providers/personalization_provider.dart';
import 'shared/widgets/responsive_shell.dart';

/// Punto de entrada principal de Reddy Music.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Acota la caché de bitmaps decodificados para mantener scroll fluido sin
  // picos de memoria ni presión de GC en bibliotecas con miles de portadas.
  PaintingBinding.instance.imageCache
    ..maximumSize = 250
    ..maximumSizeBytes = 64 << 20;

  // En Windows y Linux usamos libmpv (LGPL v3) como backend de just_audio.
  // En Android e iOS just_audio utiliza ExoPlayer y AVPlayer nativos.
  if (!kIsWeb && (Platform.isWindows || Platform.isLinux)) {
    JustAudioMediaKit.title = 'Reddy Music';
    JustAudioMediaKit.ensureInitialized(windows: true, linux: true);
  }

  final database = AppDatabase();
  final tracker = WrappedPlaybackTracker(
    playbackEventsDao: database.playbackEventsDao,
    settingsDao: database.settingsDao,
  );

  ReddyAudioHandler audioHandler;
  if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
    audioHandler = await AudioService.init<ReddyAudioHandler>(
      builder: () => ReddyAudioHandler(database: database, tracker: tracker),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'com.reddy.music.playback',
        androidNotificationChannelName: 'Reproducción de Reddy Music',
        androidNotificationOngoing: true,
        androidStopForegroundOnPause: true,
        androidNotificationClickStartsActivity: true,
      ),
    );
  } else {
    audioHandler = ReddyAudioHandler(database: database, tracker: tracker);
  }

  await audioHandler.initializeSystemIntegrations();

  runApp(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(database),
        audioHandlerProvider.overrideWithValue(audioHandler),
      ],
      child: const ReddyMusicApp(),
    ),
  );
}

/// Widget raíz de Reddy Music.
///
/// Conecta el motor de personalización (15 temas, 11 roles de color, escala
/// tipográfica, colores dinámicos de portada con contraste WCAG automático)
/// y transiciones suaves de color entre canciones.
class ReddyMusicApp extends ConsumerWidget {
  const ReddyMusicApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(activePersonalizationProvider);
    final dynamicPalette = prefs.useDynamicCoverColors
        ? ref.watch(currentTrackPaletteProvider).asData?.value
        : null;

    final themeMode = switch (prefs.themePreset) {
      ThemePresetId.system => ThemeMode.system,
      _ =>
        prefs.themePreset.brightness == Brightness.light
            ? ThemeMode.light
            : ThemeMode.dark,
    };

    final lightTheme = AppTheme.buildTheme(
      personalization: prefs,
      brightnessOverride: Brightness.light,
      dynamicPalette: dynamicPalette,
    );
    final darkTheme = AppTheme.buildTheme(
      personalization: prefs,
      brightnessOverride: Brightness.dark,
      dynamicPalette: dynamicPalette,
    );

    return MaterialApp(
      title: 'Reddy Music',
      debugShowCheckedModeBanner: false,
      theme: lightTheme,
      darkTheme: darkTheme,
      themeMode: themeMode,
      themeAnimationDuration: prefs.reduceHeavyEffects
          ? Duration.zero
          : const Duration(milliseconds: 350),
      themeAnimationCurve: Curves.easeOutCubic,
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            textScaler: TextScaler.linear(
              (media.textScaler.scale(1.0) * prefs.fontScale).clamp(0.85, 1.5),
            ),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: prefs.onboardingCompleted
          ? const ResponsiveShell()
          : const OnboardingScreen(),
    );
  }
}
