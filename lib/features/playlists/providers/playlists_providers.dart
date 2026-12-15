import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../models/playlist_models.dart';

/// Stream reactivo con el resumen de todas las playlists personalizadas.
final playlistsSummaryProvider = StreamProvider<List<PlaylistSummary>>((ref) {
  final dao = ref.watch(playlistsDaoProvider);
  return dao.watchPlaylists();
});

/// Stream reactivo con los metadatos de una playlist por su UUID.
final playlistDetailProvider = StreamProvider.family<Playlist?, String>((
  ref,
  playlistId,
) {
  final dao = ref.watch(playlistsDaoProvider);
  return dao.watchPlaylistById(playlistId);
});

/// Stream reactivo con las canciones ordenadas de una playlist (incluyendo faltantes).
final playlistEntriesProvider =
    StreamProvider.family<List<PlaylistTrackEntry>, String>((ref, playlistId) {
      final dao = ref.watch(playlistsDaoProvider);
      return dao.watchPlaylistEntries(playlistId);
    });
