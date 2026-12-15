import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Tamaño máximo de bloque leído al inicio y al final del archivo (64 KB).
const int _kHashChunkSize = 64 * 1024;

/// Calcula una huella digital parcial rápida (SHA-256) de un archivo de audio.
///
/// Combina:
/// 1. Los primeros 64 KB del archivo.
/// 2. Los últimos 64 KB del archivo (si el archivo es mayor a 64 KB).
/// 3. El tamaño exacto del archivo en bytes.
///
/// Ventaja clave: tarda menos de 1 ms incluso en archivos FLAC de 50 MB y
/// produce el mismo resultado exacto en Windows, Android e iOS, permitiendo
/// revincular canciones al importar backups entre dispositivos.
String computePartialHashSync(File file) {
  final raf = file.openSync(mode: FileMode.read);
  try {
    final length = raf.lengthSync();
    final builder = BytesBuilder(copy: false);

    // 1. Bloque inicial (hasta 64 KB).
    final headSize = length < _kHashChunkSize ? length : _kHashChunkSize;
    if (headSize > 0) {
      builder.add(raf.readSync(headSize));
    }

    // 2. Bloque final (hasta 64 KB) si el archivo tiene contenido adicional.
    if (length > _kHashChunkSize) {
      final tailStart = length - _kHashChunkSize;
      raf.setPositionSync(tailStart);
      builder.add(raf.readSync(_kHashChunkSize));
    }

    // 3. Tamaño total codificado en 8 bytes (big-endian) para evitar colisiones.
    final sizeBytes = ByteData(8)..setInt64(0, length, Endian.big);
    builder.add(sizeBytes.buffer.asUint8List());

    return sha256.convert(builder.takeBytes()).toString();
  } finally {
    raf.closeSync();
  }
}
