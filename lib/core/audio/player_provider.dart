import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/app_database.dart';
import '../database/database_provider.dart';
import '../theme/cover_palette_service.dart';
import 'player_state.dart';
import 'reddy_audio_handler.dart';
import 'wrapped_playback_tracker.dart';

final audioHandlerProvider = Provider<ReddyAudioHandler>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final tracker = WrappedPlaybackTracker(
    playbackEventsDao: ref.watch(playbackEventsDaoProvider),
    settingsDao: ref.watch(settingsDaoProvider),
  );
  final handler = ReddyAudioHandler(
    database: db,
    tracker: tracker,
    enableAudioEngine: false,
  );
  ref.onDispose(handler.disposeResources);
  return handler;
});

final playerStateStreamProvider = StreamProvider<PlayerUiState>((ref) async* {
  final handler = ref.watch(audioHandlerProvider);
  yield handler.uiState;
  yield* handler.uiStateStream;
});

final playerStateProvider = Provider<PlayerUiState>((ref) {
  final handler = ref.watch(audioHandlerProvider);
  return ref
      .watch(playerStateStreamProvider)
      .maybeWhen(data: (state) => state, orElse: () => handler.uiState);
});

final playerPositionProvider = StreamProvider<Duration>((ref) async* {
  final handler = ref.watch(audioHandlerProvider);
  yield handler.currentPosition;
  yield* handler.positionStream;
});

final currentTrackPaletteProvider = FutureProvider<CoverPalette?>((ref) async {
  final coverPath = ref.watch(
    playerStateProvider.select((s) => s.currentTrack?.coverPath),
  );
  return CoverPaletteService.extractFromPath(coverPath);
});

final trackFavoriteStatusProvider = StreamProvider.autoDispose
    .family<bool, String>((ref, trackId) {
      final db = ref.watch(appDatabaseProvider);
      return (db.select(db.tracks)..where((t) => t.id.equals(trackId)))
          .watchSingleOrNull()
          .map((track) => track?.isFavorite ?? false);
    });

Future<void> toggleTrackFavorite(WidgetRef ref, Track track) async {
  final nextValue = !track.isFavorite;
  await ref
      .read(tracksDaoProvider)
      .setFavorite(track.id, isFavorite: nextValue);
  ref
      .read(audioHandlerProvider)
      .syncTrack(track.copyWith(isFavorite: nextValue));
}
