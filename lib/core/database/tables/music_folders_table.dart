import 'package:drift/drift.dart';

/// Carpetas raíz de música configuradas por el usuario en este dispositivo.
///
/// Cada fila representa una carpeta local que el escáner recorrerá para
/// descubrir archivos de audio (MP3, FLAC, M4A, OGG, WAV, Opus).
class MusicFolders extends Table {
  /// Identificador numérico interno autoincremental.
  IntColumn get id => integer().autoIncrement()();

  /// Ruta absoluta de la carpeta en el sistema de archivos local.
  /// Es única para evitar escanear la misma carpeta dos veces.
  TextColumn get path => text().unique()();

  /// Fecha y hora en que el usuario agregó esta carpeta.
  DateTimeColumn get addedAt => dateTime().withDefault(currentDateAndTime)();

  /// Última vez que esta carpeta fue escaneada por completo.
  DateTimeColumn get lastScannedAt => dateTime().nullable()();
}
