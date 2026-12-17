import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../shared/widgets/track_cover.dart';
import '../../personalization/providers/personalization_provider.dart';

Future<void> showPickTracksForPlaylistSheet(
  BuildContext context, {
  required String playlistId,
  required String playlistName,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => SizedBox(
      height: 580,
      child: _PickTracksSheet(
        playlistId: playlistId,
        playlistName: playlistName,
      ),
    ),
  );
}

class _PickTracksSheet extends ConsumerStatefulWidget {
  const _PickTracksSheet({
    required this.playlistId,
    required this.playlistName,
  });

  final String playlistId;
  final String playlistName;

  @override
  ConsumerState<_PickTracksSheet> createState() => _PickTracksSheetState();
}

class _PickTracksSheetState extends ConsumerState<_PickTracksSheet> {
  final TextEditingController _searchController = TextEditingController();
  final List<String> _selectedTrackIds = [];
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _toggleSelection(String trackId) {
    setState(() {
      if (_selectedTrackIds.contains(trackId)) {
        _selectedTrackIds.remove(trackId);
      } else {
        _selectedTrackIds.add(trackId);
      }
    });
  }

  Future<void> _confirmAdd() async {
    if (_selectedTrackIds.isEmpty) return;
    final strings = ref.read(appStringsProvider);

    await ref
        .read(playlistsDaoProvider)
        .addTracksToPlaylist(widget.playlistId, _selectedTrackIds);

    if (!mounted) return;
    final count = _selectedTrackIds.length;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            count == 1
                ? strings.tr(
                    '1 canción agregada a “${widget.playlistName}”.',
                    '1 song added to “${widget.playlistName}”.',
                  )
                : strings.tr(
                    '$count canciones agregadas a “${widget.playlistName}”.',
                    '$count songs added to “${widget.playlistName}”.',
                  ),
          ),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tracksStream = ref
        .watch(tracksDaoProvider)
        .watchLibraryTracks(query: _query);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 16, 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  strings.tr('Agregar canciones', 'Add songs'),
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              FilledButton(
                onPressed: _selectedTrackIds.isEmpty ? null : _confirmAdd,
                child: Text(
                  _selectedTrackIds.isEmpty
                      ? strings.tr('Agregar', 'Add')
                      : strings.tr(
                          'Agregar (${_selectedTrackIds.length})',
                          'Add (${_selectedTrackIds.length})',
                        ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: TextField(
            controller: _searchController,
            onChanged: (value) => setState(() => _query = value),
            decoration: InputDecoration(
              hintText: strings.tr(
                'Buscar en tu biblioteca...',
                'Search your library...',
              ),
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _query.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _query = '');
                      },
                    )
                  : null,
              filled: true,
              fillColor: colorScheme.surfaceContainerHighest.withAlpha(110),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 10,
              ),
            ),
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: StreamBuilder<List<Track>>(
            stream: tracksStream,
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return Center(
                  child: Text(
                    strings.tr('Cargando biblioteca...', 'Loading library...'),
                  ),
                );
              }

              final tracks = snapshot.data!;
              if (tracks.isEmpty) {
                return Center(
                  child: Text(
                    strings.tr(
                      'No se encontraron canciones disponibles.',
                      'No available songs found.',
                    ),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                );
              }

              return ListView.builder(
                itemCount: tracks.length,
                itemBuilder: (context, index) {
                  final track = tracks[index];
                  final selected = _selectedTrackIds.contains(track.id);

                  return CheckboxListTile(
                    value: selected,
                    onChanged: (_) => _toggleSelection(track.id),
                    secondary: TrackCover(
                      coverPath: track.coverPath,
                      size: 42,
                      borderRadius: 8,
                    ),
                    title: Text(
                      track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      '${track.artist} · ${track.album}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}
