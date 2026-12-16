import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' show Value;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../shared/widgets/track_cover.dart';
import '../audio/player_provider.dart';
import '../database/app_database.dart';
import '../database/database_provider.dart';
import '../theme/cover_palette_service.dart';

abstract final class CoverEditorService {
  static const int defaultCoverDimension = 600;
  static const int maxSourceImageBytes = 15 * 1024 * 1024;

  static Future<Uint8List> cropToSquareCoverBytes(
    Uint8List sourceBytes, {
    int dimension = defaultCoverDimension,
  }) async {
    if (sourceBytes.isEmpty || sourceBytes.length > maxSourceImageBytes) {
      throw const FormatException(
        'La imagen está vacía o supera el tamaño máximo permitido (15 MB).',
      );
    }

    final codec = await ui.instantiateImageCodec(sourceBytes);
    ui.Image? srcImage;
    ui.Image? squaredImage;
    try {
      final frame = await codec.getNextFrame();
      srcImage = frame.image;

      final srcW = srcImage.width.toDouble();
      final srcH = srcImage.height.toDouble();
      final side = math.min(srcW, srcH);
      final srcRect = Rect.fromLTWH(
        (srcW - side) / 2.0,
        (srcH - side) / 2.0,
        side,
        side,
      );
      final targetDim = dimension.clamp(256, 1024);
      final dstRect = Rect.fromLTWH(
        0,
        0,
        targetDim.toDouble(),
        targetDim.toDouble(),
      );

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder, dstRect);
      canvas.drawImageRect(
        srcImage,
        srcRect,
        dstRect,
        Paint()..filterQuality = FilterQuality.high,
      );
      final picture = recorder.endRecording();
      squaredImage = await picture.toImage(targetDim, targetDim);
      picture.dispose();

      final byteData = await squaredImage.toByteData(
        format: ui.ImageByteFormat.png,
      );
      if (byteData == null) {
        throw const FormatException('No se pudo procesar la carátula.');
      }
      return byteData.buffer.asUint8List();
    } finally {
      srcImage?.dispose();
      squaredImage?.dispose();
      codec.dispose();
    }
  }

  static Future<String?> pickAndSaveSquareCover() async {
    final picked = await FilePicker.pickFiles(
      dialogTitle: 'Elegir portada (se ajustará a 1:1 · 600×600 px)',
      type: FileType.image,
    );
    final file = picked.firstOrNull;
    if (file == null) return null;

    final path = file.path;
    late final Uint8List sourceBytes;
    if (path != null && path.isNotEmpty) {
      final localFile = File(path);
      if (await localFile.length() > maxSourceImageBytes) {
        throw const FormatException(
          'La imagen supera el tamaño máximo permitido (15 MB).',
        );
      }
      sourceBytes = await localFile.readAsBytes();
    } else {
      sourceBytes = await file.readAsBytes();
    }

    final pngBytes = await cropToSquareCoverBytes(sourceBytes);
    final supportDir = await getApplicationSupportDirectory();
    final cacheDir = Directory(p.join(supportDir.path, 'cover_cache'));
    if (!await cacheDir.exists()) {
      await cacheDir.create(recursive: true);
    }

    final hash = sha256.convert(pngBytes).toString().substring(0, 24);
    final targetPath = p.join(cacheDir.path, 'custom_$hash.png');
    final targetFile = File(targetPath);
    if (!await targetFile.exists()) {
      await targetFile.writeAsBytes(pngBytes, flush: true);
    }

    TrackCover.invalidatePath(targetPath);
    CoverPaletteService.invalidatePath(targetPath);
    return targetPath;
  }

  static Future<Track?> pickAndApplyTrackCover({
    required WidgetRef ref,
    required Track track,
  }) async {
    final savedPath = await pickAndSaveSquareCover();
    if (savedPath == null) return null;

    final previousCover = track.coverPath;
    await ref.read(tracksDaoProvider).updateCoverPath(track.id, savedPath);
    if (previousCover != null && previousCover.isNotEmpty) {
      CoverPaletteService.invalidatePath(previousCover);
    }

    final updated = track.copyWith(
      coverPath: Value(savedPath),
      updatedAt: DateTime.now(),
    );
    ref.read(audioHandlerProvider).syncTrack(updated);
    if (ref.read(playerStateProvider).currentTrack?.id == track.id) {
      ref.invalidate(currentTrackPaletteProvider);
    }
    return updated;
  }

  static Future<Track> clearTrackCover({
    required WidgetRef ref,
    required Track track,
  }) async {
    final previousCover = track.coverPath;
    await ref.read(tracksDaoProvider).updateCoverPath(track.id, null);
    if (previousCover != null && previousCover.isNotEmpty) {
      CoverPaletteService.invalidatePath(previousCover);
    }

    final updated = track.copyWith(
      coverPath: const Value(null),
      updatedAt: DateTime.now(),
    );
    ref.read(audioHandlerProvider).syncTrack(updated);
    if (ref.read(playerStateProvider).currentTrack?.id == track.id) {
      ref.invalidate(currentTrackPaletteProvider);
    }
    return updated;
  }
}
