import 'dart:io';
import 'dart:typed_data';

import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

abstract final class CoverCache {
  static String? saveBestPictureSync({
    required List<Picture> pictures,
    required String cacheDirPath,
  }) {
    if (pictures.isEmpty) return null;

    Picture? chosen;
    for (final pic in pictures) {
      if (pic.bytes.isEmpty) continue;
      if (pic.pictureType == PictureType.coverFront) {
        chosen = pic;
        break;
      }
      chosen ??= pic;
    }

    if (chosen == null || chosen.bytes.isEmpty) return null;

    return saveBytesSync(
      bytes: chosen.bytes,
      mimeType: chosen.mimetype,
      cacheDirPath: cacheDirPath,
    );
  }

  static String? saveBytesSync({
    required Uint8List bytes,
    required String mimeType,
    required String cacheDirPath,
  }) {
    if (bytes.isEmpty) return null;

    final dir = Directory(cacheDirPath);
    if (!dir.existsSync()) {
      dir.createSync(recursive: true);
    }

    final hash = sha256.convert(bytes).toString().substring(0, 24);
    final ext = _extensionFromMimeOrBytes(mimeType, bytes);
    final targetPath = p.join(cacheDirPath, '$hash$ext');
    final targetFile = File(targetPath);

    if (!targetFile.existsSync()) {
      targetFile.writeAsBytesSync(bytes, flush: false);
    }

    return targetPath;
  }

  static String _extensionFromMimeOrBytes(String mimeType, Uint8List bytes) {
    final normalized = mimeType.toLowerCase().trim();
    if (normalized.contains('png')) return '.png';
    if (normalized.contains('webp')) return '.webp';
    if (normalized.contains('jpeg') || normalized.contains('jpg')) {
      return '.jpg';
    }

    if (bytes.length >= 4 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return '.png';
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return '.webp';
    }

    return '.jpg';
  }
}
