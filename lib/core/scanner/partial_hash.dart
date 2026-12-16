import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

const int _kHashChunkSize = 64 * 1024;

String computePartialHashSync(File file) {
  final raf = file.openSync(mode: FileMode.read);
  try {
    final length = raf.lengthSync();
    final builder = BytesBuilder(copy: false);

    final headSize = length < _kHashChunkSize ? length : _kHashChunkSize;
    if (headSize > 0) {
      builder.add(raf.readSync(headSize));
    }

    if (length > _kHashChunkSize) {
      final tailStart = length - _kHashChunkSize;
      raf.setPositionSync(tailStart);
      builder.add(raf.readSync(_kHashChunkSize));
    }

    final sizeBytes = ByteData(8)..setInt64(0, length, Endian.big);
    builder.add(sizeBytes.buffer.asUint8List());

    return sha256.convert(builder.takeBytes()).toString();
  } finally {
    raf.closeSync();
  }
}
