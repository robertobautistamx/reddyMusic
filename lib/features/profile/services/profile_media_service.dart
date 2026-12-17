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
    double alignmentX = 0.0,
    double alignmentY = 0.0,
    double zoom = 1.0,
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
      final clampedZoom = zoom.clamp(1.0, 2.5);
      final alignX = alignmentX.clamp(-1.0, 1.0);
      final alignY = alignmentY.clamp(-1.0, 1.0);

      double baseCropW;
      double baseCropH;
      if (srcAspect > targetAspect) {
        baseCropH = srcH;
        baseCropW = srcH * targetAspect;
      } else {
        baseCropW = srcW;
        baseCropH = srcW / targetAspect;
      }

      final cropW = baseCropW / clampedZoom;
      final cropH = baseCropH / clampedZoom;
      final maxOffsetX = (srcW - cropW).clamp(0.0, srcW);
      final maxOffsetY = (srcH - cropH).clamp(0.0, srcH);
      final left = maxOffsetX * ((alignX + 1.0) / 2.0);
      final top = maxOffsetY * ((alignY + 1.0) / 2.0);
      final srcRect = Rect.fromLTWH(left, top, cropW, cropH);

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

  static Future<Uint8List?> pickImageBytes(String dialogTitle) async {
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

  static Future<String> saveAvatarBytes(
    Uint8List rawBytes, {
    String? previousPath,
    double alignmentX = 0.0,
    double alignmentY = 0.0,
    double zoom = 1.0,
  }) async {
    final processed = await cropImageCoverBytes(
      rawBytes,
      targetWidth: avatarDimension,
      targetHeight: avatarDimension,
      alignmentX: alignmentX,
      alignmentY: alignmentY,
      zoom: zoom,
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

  static Future<String> saveBannerBytes(
    Uint8List rawBytes, {
    String? previousPath,
    double alignmentX = 0.0,
    double alignmentY = 0.0,
    double zoom = 1.0,
  }) async {
    final processed = await cropImageCoverBytes(
      rawBytes,
      targetWidth: bannerWidth,
      targetHeight: bannerHeight,
      alignmentX: alignmentX,
      alignmentY: alignmentY,
      zoom: zoom,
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

  static Future<String?> pickAndSaveAvatar({String? previousPath}) async {
    final raw = await pickImageBytes(
      'Elegir foto de perfil (1:1 · 320×320 px)',
    );
    if (raw == null) return null;
    return saveAvatarBytes(raw, previousPath: previousPath);
  }

  static Future<String?> pickAndSaveBanner({String? previousPath}) async {
    final raw = await pickImageBytes(
      'Elegir banner de perfil (8:3 · 960×360 px)',
    );
    if (raw == null) return null;
    return saveBannerBytes(raw, previousPath: previousPath);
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
