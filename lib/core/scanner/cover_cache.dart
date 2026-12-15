import 'dart:io';
import 'dart:typed_data';

import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

/// Administra el guardado en disco de las carátulas extraídas de archivos de audio.
///
/// Características clave:
/// - **Nunca guarda blobs en SQLite**: escribe archivos de imagen ligeros en
///   una carpeta de caché local y guarda solo la ruta en la base de datos.
/// - **Deduplicación automática**: usa el hash SHA-256 de los bytes de la imagen
///   como nombre de archivo, así todas las canciones de un mismo álbum comparten
///   una sola copia de la portada en disco.
abstract final class CoverCache {
  /// Selecciona la mejor portada disponible (priorizando [PictureType.coverFront])
  /// y la guarda en [cacheDirPath]. Devuelve la ruta al archivo o `null`.
  static String? saveBestPictureSync({
    required List<Picture> pictures,
    required String cacheDirPath,
  }) {
    if (pictures.isEmpty) return null;

    // Buscamos primero la portada frontal; si no existe, tomamos la primera válida.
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

  /// Guarda los [bytes] de una carátula en [cacheDirPath] deduplicando por hash.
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

    // Si la portada ya fue cacheada por otra pista del mismo álbum, la reutilizamos.
    if (!targetFile.existsSync()) {
      targetFile.writeAsBytesSync(bytes, flush: false);
    }

    return targetPath;
  }

  /// Determina la extensión adecuada según el MIME type o la cabecera de bytes.
  static String _extensionFromMimeOrBytes(String mimeType, Uint8List bytes) {
    final normalized = mimeType.toLowerCase().trim();
    if (normalized.contains('png')) return '.png';
    if (normalized.contains('webp')) return '.webp';
    if (normalized.contains('jpeg') || normalized.contains('jpg')) {
      return '.jpg';
    }

    // Detección por firma mágica (magic bytes) si el MIME viene vacío o genérico.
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
