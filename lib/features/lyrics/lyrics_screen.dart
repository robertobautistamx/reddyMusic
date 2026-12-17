import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/player_provider.dart';
import '../../core/database/app_database.dart';
import '../../core/database/database_provider.dart';
import '../personalization/providers/personalization_provider.dart';
import 'services/lyrics_service.dart';

class LyricsScreen extends ConsumerStatefulWidget {
  const LyricsScreen({super.key, this.trackOverride});

  final Track? trackOverride;

  @override
  ConsumerState<LyricsScreen> createState() => _LyricsScreenState();
}

class _LyricsScreenState extends ConsumerState<LyricsScreen> {
  final ScrollController _scrollController = ScrollController();
  LoadedLyrics? _lyrics;
  String? _loadedTrackId;
  bool _loading = true;
  bool _userDragging = false;
  int _lastAutoScrolledIndex = -1;
  int _offsetMs = 0;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadLyrics(Track track) async {
    if (_loadedTrackId == track.id && !_loading) return;
    _loadedTrackId = track.id;
    setState(() {
      _loading = true;
      _lastAutoScrolledIndex = -1;
    });
    final loaded = await LyricsService.loadForTrack(
      track: track,
      lyricsDao: ref.read(lyricsDaoProvider),
    );
    if (!mounted || _loadedTrackId != track.id) return;
    setState(() {
      _lyrics = loaded;
      _offsetMs = loaded?.offsetMs ?? 0;
      _loading = false;
    });
  }

  Future<void> _importLyricsFile(Track track) async {
    final strings = ref.read(appStringsProvider);
    final picked = await FilePicker.pickFiles(
      dialogTitle: strings.tr(
        'Importar archivo de letras (.lrc o .txt)',
        'Import lyrics file (.lrc or .txt)',
      ),
      type: FileType.custom,
      allowedExtensions: const ['lrc', 'txt'],
    );
    final file = picked.firstOrNull;
    if (file == null) return;

    try {
      final path = file.path;
      late final String text;
      if (path != null && path.isNotEmpty) {
        final localFile = File(path);
        if (await localFile.length() > LyricsService.maxLyricsBytes) {
          throw FormatException(
            strings.tr(
              'El archivo de letras supera el límite permitido (512 KB).',
              'The lyrics file exceeds the allowed limit (512 KB).',
            ),
          );
        }
        text = await localFile.readAsString();
      } else {
        final bytes = await file.readAsBytes();
        if (bytes.length > LyricsService.maxLyricsBytes) {
          throw FormatException(
            strings.tr(
              'El archivo de letras supera el límite permitido (512 KB).',
              'The lyrics file exceeds the allowed limit (512 KB).',
            ),
          );
        }
        text = utf8.decode(bytes, allowMalformed: true);
      }
      final parsed = LyricsService.parse(text, source: 'imported');
      await ref
          .read(lyricsDaoProvider)
          .saveLyrics(
            trackId: track.id,
            content: parsed.rawText,
            isSynced: parsed.isSynced,
            offsetMs: parsed.offsetMs,
          );
      setState(() {
        _lyrics = parsed;
        _offsetMs = parsed.offsetMs;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              strings.tr(
                'No se pudo leer el archivo: $e',
                'Could not read file: $e',
              ),
            ),
          ),
        );
      }
    }
  }

  Future<void> _editLyricsDialog(Track track) async {
    final strings = ref.read(appStringsProvider);
    final controller = TextEditingController(text: _lyrics?.rawText ?? '');
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(strings.tr('Editar letras', 'Edit lyrics')),
        content: SizedBox(
          width: 460,
          child: TextField(
            controller: controller,
            maxLines: 14,
            decoration: InputDecoration(
              hintText: strings.tr(
                'Pega texto plano o líneas LRC con tiempo, por ejemplo:\n[00:12.50] Primera línea...',
                'Paste plain text or timed LRC lines, for example:\n[00:12.50] First line...',
              ),
              border: const OutlineInputBorder(),
            ),
          ),
        ),
        actions: [
          if (_lyrics != null)
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(''),
              child: Text(strings.tr('Eliminar', 'Delete')),
            ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(strings.tr('Cancelar', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text),
            child: Text(strings.tr('Guardar', 'Save')),
          ),
        ],
      ),
    );
    controller.dispose();
    if (saved == null) return;

    if (saved.trim().isEmpty) {
      await ref.read(lyricsDaoProvider).deleteForTrack(track.id);
      setState(() => _lyrics = null);
      return;
    }

    final parsed = LyricsService.parse(
      saved,
      source: 'manual',
      offsetMs: _offsetMs,
    );
    await ref
        .read(lyricsDaoProvider)
        .saveLyrics(
          trackId: track.id,
          content: parsed.rawText,
          isSynced: parsed.isSynced,
          offsetMs: _offsetMs,
        );
    setState(() => _lyrics = parsed);
  }

  Future<void> _adjustOffset(Track track, int deltaMs) async {
    final next = (_offsetMs + deltaMs).clamp(-5000, 5000);
    setState(() => _offsetMs = next);
    if (_lyrics != null) {
      await ref.read(lyricsDaoProvider).updateOffset(track.id, next);
      setState(() {
        _lyrics = LoadedLyrics(
          rawText: _lyrics!.rawText,
          lines: _lyrics!.lines,
          isSynced: _lyrics!.isSynced,
          source: _lyrics!.source,
          offsetMs: next,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final track =
        widget.trackOverride ??
        ref.watch(playerStateProvider.select((s) => s.currentTrack));
    final palette = ref.watch(currentTrackPaletteProvider).asData?.value;
    final prefs = ref.watch(activePersonalizationProvider);
    final position = ref
        .watch(playerPositionProvider)
        .maybeWhen(data: (d) => d, orElse: () => Duration.zero);

    if (track != null && _loadedTrackId != track.id) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadLyrics(track);
      });
    }

    final bgTop = palette?.darkMuted ?? const Color(0xFF15161D);
    final bgBottom =
        palette?.dominant.withAlpha(110) ?? const Color(0xFF0A0B0F);

    final activeIdx = _lyrics?.activeLineIndex(position) ?? -1;
    if (activeIdx >= 0 &&
        activeIdx != _lastAutoScrolledIndex &&
        !_userDragging &&
        _scrollController.hasClients) {
      _lastAutoScrolledIndex = activeIdx;
      final targetOffset = (activeIdx * 54.0 - 120.0).clamp(
        0.0,
        _scrollController.position.maxScrollExtent,
      );
      _scrollController.animateTo(
        targetOffset,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    }

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              track?.title ?? strings.tr('Letras', 'Lyrics'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            if (track != null)
              Text(
                track.artist,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: Colors.white70),
              ),
          ],
        ),
        actions: [
          if (track != null) ...[
            IconButton(
              tooltip: strings.tr(
                'Importar archivo .lrc / .txt',
                'Import .lrc / .txt file',
              ),
              icon: const Icon(Icons.file_open_outlined),
              onPressed: () => _importLyricsFile(track),
            ),
            IconButton(
              tooltip: strings.tr('Editar letras', 'Edit lyrics'),
              icon: const Icon(Icons.edit_note_rounded),
              onPressed: () => _editLyricsDialog(track),
            ),
          ],
        ],
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [bgTop, bgBottom, const Color(0xFF08090C)],
          ),
        ),
        child: SafeArea(
          child: track == null
              ? Center(
                  child: Text(
                    strings.tr('No hay canción activa', 'No active song'),
                    style: const TextStyle(color: Colors.white70),
                  ),
                )
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.text_fields_rounded,
                            color: Colors.white70,
                            size: 18,
                          ),
                          Expanded(
                            child: Slider(
                              value: prefs.lyricsFontSize,
                              min: 14,
                              max: 28,
                              activeColor: Colors.white,
                              inactiveColor: Colors.white24,
                              onChanged: (v) => ref
                                  .read(personalizationProvider.notifier)
                                  .modify((c) => c.copyWith(lyricsFontSize: v)),
                            ),
                          ),
                          if (_lyrics?.isSynced ?? false) ...[
                            IconButton(
                              tooltip: strings.tr(
                                'Adelantar letras -0.25s',
                                'Advance lyrics -0.25s',
                              ),
                              icon: const Icon(
                                Icons.remove_circle_outline,
                                color: Colors.white70,
                                size: 20,
                              ),
                              onPressed: () => _adjustOffset(track, -250),
                            ),
                            Text(
                              '${(_offsetMs / 1000).toStringAsFixed(2)}s',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                            IconButton(
                              tooltip: strings.tr(
                                'Retrasar letras +0.25s',
                                'Delay lyrics +0.25s',
                              ),
                              icon: const Icon(
                                Icons.add_circle_outline,
                                color: Colors.white70,
                                size: 20,
                              ),
                              onPressed: () => _adjustOffset(track, 250),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Expanded(
                      child: _loading
                          ? Center(
                              child: Text(
                                strings.tr(
                                  'Buscando letras locales...',
                                  'Searching local lyrics...',
                                ),
                                style: const TextStyle(color: Colors.white70),
                              ),
                            )
                          : (_lyrics == null || _lyrics!.isEmpty)
                          ? _EmptyLyricsView(
                              onImport: () => _importLyricsFile(track),
                              onEdit: () => _editLyricsDialog(track),
                            )
                          : NotificationListener<ScrollNotification>(
                              onNotification: (n) {
                                if (n is ScrollStartNotification &&
                                    n.dragDetails != null) {
                                  _userDragging = true;
                                } else if (n is ScrollEndNotification) {
                                  Future<void>.delayed(
                                    const Duration(seconds: 2),
                                    () {
                                      if (mounted) _userDragging = false;
                                    },
                                  );
                                }
                                return true;
                              },
                              child: ListView.builder(
                                controller: _scrollController,
                                padding: const EdgeInsets.fromLTRB(
                                  24,
                                  36,
                                  24,
                                  120,
                                ),
                                itemCount: _lyrics!.lines.length,
                                itemBuilder: (context, index) {
                                  final line = _lyrics!.lines[index];
                                  final isCurrent =
                                      _lyrics!.isSynced && index == activeIdx;
                                  return InkWell(
                                    borderRadius: BorderRadius.circular(10),
                                    onTap: line.timestamp == null
                                        ? null
                                        : () => ref
                                              .read(audioHandlerProvider)
                                              .seek(line.timestamp!),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 10,
                                        horizontal: 6,
                                      ),
                                      child: AnimatedDefaultTextStyle(
                                        duration: const Duration(
                                          milliseconds: 220,
                                        ),
                                        style: TextStyle(
                                          fontSize: isCurrent
                                              ? prefs.lyricsFontSize + 2
                                              : prefs.lyricsFontSize,
                                          height: 1.45,
                                          fontWeight: isCurrent
                                              ? FontWeight.w800
                                              : FontWeight.w500,
                                          color: _lyrics!.isSynced
                                              ? (isCurrent
                                                    ? Colors.white
                                                    : Colors.white.withAlpha(
                                                        115,
                                                      ))
                                              : Colors.white.withAlpha(230),
                                        ),
                                        child: Text(line.text),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _EmptyLyricsView extends ConsumerWidget {
  const _EmptyLyricsView({required this.onImport, required this.onEdit});

  final VoidCallback onImport;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(appStringsProvider);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.lyrics_outlined,
                size: 52,
                color: Colors.white60,
              ),
              const SizedBox(height: 14),
              Text(
                strings.tr('Sin letras disponibles', 'No lyrics available'),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                strings.tr(
                  'No se encontraron letras embebidas ni archivos .lrc/.txt junto a esta canción. Puedes importar un archivo o escribirla manualmente.',
                  'No embedded lyrics or .lrc/.txt files were found next to this song. You can import a file or write them manually.',
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, height: 1.4),
              ),
              const SizedBox(height: 18),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: [
                  FilledButton.icon(
                    onPressed: onImport,
                    icon: const Icon(Icons.file_open_outlined),
                    label: Text(
                      strings.tr('Importar .LRC / .TXT', 'Import .LRC / .TXT'),
                    ),
                  ),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white38),
                    ),
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit_outlined),
                    label: Text(strings.tr('Escribir letra', 'Write lyrics')),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
