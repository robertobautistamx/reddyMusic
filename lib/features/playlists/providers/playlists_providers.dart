import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../models/playlist_models.dart';

final playlistsSummaryProvider = StreamProvider<List<PlaylistSummary>>((ref) {
  final dao = ref.watch(playlistsDaoProvider);
  return dao.watchPlaylists();
});

final playlistDetailProvider = StreamProvider.family<Playlist?, String>((
  ref,
  playlistId,
) {
  final dao = ref.watch(playlistsDaoProvider);
  return dao.watchPlaylistById(playlistId);
});

final playlistEntriesProvider =
    StreamProvider.family<List<PlaylistTrackEntry>, String>((ref, playlistId) {
      final dao = ref.watch(playlistsDaoProvider);
      return dao.watchPlaylistEntries(playlistId);
    });
