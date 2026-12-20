import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import 'package:crypto/crypto.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;

abstract final class CoverCache {
  static const int kMaxCoverDimension = 600;
  static const int kJpegQuality = 82;
  static const int kSkipOptimizationThresholdBytes = 65 * 1024;
  static const int _kExistingOptimizeThresholdBytes = 80 * 1024;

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
    final optimizedJpg = bytes.length > kSkipOptimizationThresholdBytes
        ? _optimizeToJpeg(bytes)
        : null;

    final useOptimized =
        optimizedJpg != null && optimizedJpg.length < bytes.length;
    final bytesToWrite = useOptimized ? optimizedJpg : bytes;
    final ext = useOptimized
        ? '.jpg'
        : _extensionFromMimeOrBytes(mimeType, bytes);

    final targetPath = p.join(cacheDirPath, '$hash$ext');
    final targetFile = File(targetPath);

    if (!targetFile.existsSync()) {
      targetFile.writeAsBytesSync(bytesToWrite, flush: false);
    }

    return targetPath;
  }

  /// Re-comprime las portadas ya almacenadas en [cacheDirPath] en un Isolate
  /// secundario sin modificar nunca los archivos de música originales.
  ///
  /// Sobrescribe cada archivo *in-place* únicamente si la versión JPEG
  /// optimizada pesa menos, manteniendo intactas todas las rutas en SQLite.
  static Future<({int optimizedFiles, int savedBytes})> optimizeExistingCache(
    String cacheDirPath,
  ) {
    return Isolate.run(() {
      final dir = Directory(cacheDirPath);
      if (!dir.existsSync()) {
        return (optimizedFiles: 0, savedBytes: 0);
      }

      var optimizedFiles = 0;
      var savedBytes = 0;

      for (final entity in dir.listSync(followLinks: false)) {
        if (entity is! File) continue;
        try {
          final originalLength = entity.lengthSync();
          if (originalLength <= _kExistingOptimizeThresholdBytes) continue;

          final rawBytes = entity.readAsBytesSync();
          final compressed = _optimizeToJpeg(rawBytes);
          if (compressed != null && compressed.length < rawBytes.length) {
            entity.writeAsBytesSync(compressed, flush: false);
            optimizedFiles++;
            savedBytes += rawBytes.length - compressed.length;
          }
        } catch (_) {
          // Omitimos archivos corruptos o en uso para no interrumpir la limpieza.
        }
      }

      return (optimizedFiles: optimizedFiles, savedBytes: savedBytes);
    });
  }

  static Uint8List? _optimizeToJpeg(Uint8List bytes) {
    try {
      final decoded = img.decodeImage(bytes);
      if (decoded == null) return null;

      final resized =
          (decoded.width > kMaxCoverDimension ||
              decoded.height > kMaxCoverDimension)
          ? img.copyResize(
              decoded,
              width: decoded.width >= decoded.height
                  ? kMaxCoverDimension
                  : null,
              height: decoded.height > decoded.width
                  ? kMaxCoverDimension
                  : null,
              interpolation: img.Interpolation.linear,
            )
          : decoded;

      return Uint8List.fromList(img.encodeJpg(resized, quality: kJpegQuality));
    } catch (_) {
      return null;
    }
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
