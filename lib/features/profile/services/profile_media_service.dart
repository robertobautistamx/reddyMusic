import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/painting.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

abstract final class ProfileMediaService {
  static const int maxSourceImageBytes = 15 * 1024 * 1024;
  static const int avatarDimension = 320;
  static const int bannerWidth = 960;
  static const int bannerHeight = 360;

  static Future<Directory> _profileDirectory() async {
    final supportDir = await getApplicationSupportDirectory();
    final dir = Directory(p.join(supportDir.path, 'profile_media'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  static Future<Uint8List> cropImageCoverBytes(
    Uint8List sourceBytes, {
    required int targetWidth,
    required int targetHeight,
  }) async {
    if (sourceBytes.isEmpty || sourceBytes.length > maxSourceImageBytes) {
      throw const FormatException(
        'La imagen está vacía o supera el tamaño máximo permitido (15 MB).',
      );
    }

    final codec = await ui.instantiateImageCodec(sourceBytes);
    ui.Image? srcImage;
    ui.Image? outImage;
    try {
      final frame = await codec.getNextFrame();
      srcImage = frame.image;

      final srcW = srcImage.width.toDouble();
      final srcH = srcImage.height.toDouble();
      final targetAspect = targetWidth / targetHeight;
      final srcAspect = srcW / srcH;

      late final Rect srcRect;
      if (srcAspect > targetAspect) {
        final cropW = srcH * targetAspect;
        srcRect = Rect.fromLTWH((srcW - cropW) / 2.0, 0, cropW, srcH);
      } else {
        final cropH = srcW / targetAspect;
        srcRect = Rect.fromLTWH(0, (srcH - cropH) / 2.0, srcW, cropH);
      }

      final dstRect = Rect.fromLTWH(
        0,
        0,
        targetWidth.toDouble(),
        targetHeight.toDouble(),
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
      outImage = await picture.toImage(targetWidth, targetHeight);
      picture.dispose();

      final byteData = await outImage.toByteData(
        format: ui.ImageByteFormat.png,
      );
      if (byteData == null) {
        throw const FormatException('No se pudo procesar la imagen.');
      }
      return byteData.buffer.asUint8List();
    } finally {
      srcImage?.dispose();
      outImage?.dispose();
      codec.dispose();
    }
  }

  static Future<Uint8List?> _pickImageBytes(String dialogTitle) async {
    final picked = await FilePicker.pickFiles(
      dialogTitle: dialogTitle,
      type: FileType.image,
    );
    final file = picked.firstOrNull;
    if (file == null) return null;

    final path = file.path;
    if (path != null && path.isNotEmpty) {
      final localFile = File(path);
      if (await localFile.length() > maxSourceImageBytes) {
        throw const FormatException(
          'La imagen supera el tamaño máximo permitido (15 MB).',
        );
      }
      return localFile.readAsBytes();
    }
    final bytes = await file.readAsBytes();
    if (bytes.length > maxSourceImageBytes) {
      throw const FormatException(
        'La imagen supera el tamaño máximo permitido (15 MB).',
      );
    }
    return bytes;
  }

  static Future<String?> pickAndSaveAvatar({String? previousPath}) async {
    final raw = await _pickImageBytes(
      'Elegir foto de perfil (se ajustará a 1:1 · 320×320 px)',
    );
    if (raw == null) return null;

    final processed = await cropImageCoverBytes(
      raw,
      targetWidth: avatarDimension,
      targetHeight: avatarDimension,
    );
    final dir = await _profileDirectory();
    final targetPath = p.join(
      dir.path,
      'avatar_${DateTime.now().millisecondsSinceEpoch}.png',
    );
    await File(targetPath).writeAsBytes(processed, flush: true);
    await deleteManagedFile(previousPath);
    return targetPath;
  }

  static Future<String?> pickAndSaveBanner({String? previousPath}) async {
    final raw = await _pickImageBytes(
      'Elegir banner de perfil (se ajustará a 8:3 · 960×360 px)',
    );
    if (raw == null) return null;

    final processed = await cropImageCoverBytes(
      raw,
      targetWidth: bannerWidth,
      targetHeight: bannerHeight,
    );
    final dir = await _profileDirectory();
    final targetPath = p.join(
      dir.path,
      'banner_${DateTime.now().millisecondsSinceEpoch}.png',
    );
    await File(targetPath).writeAsBytes(processed, flush: true);
    await deleteManagedFile(previousPath);
    return targetPath;
  }

  static Future<void> deleteManagedFile(String? filePath) async {
    if (filePath == null || filePath.trim().isEmpty) return;
    try {
      final dir = await _profileDirectory();
      final normalizedDir = p.canonicalize(dir.path);
      final normalizedTarget = p.canonicalize(filePath);
      if (!p.isWithin(normalizedDir, normalizedTarget)) return;

      final file = File(normalizedTarget);
      await FileImage(file).evict();
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
  }
}
