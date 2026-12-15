import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Puente nativo hacia Android MediaStore (`MainActivity.kt`).
///
/// En Android 10–16 (Scoped Storage), consultar `MediaStore.Audio.Media`
/// garantiza descubrir todos los archivos de audio autorizados con
/// `READ_MEDIA_AUDIO` / `READ_EXTERNAL_STORAGE` incluso cuando `Directory.listSync`
/// es restringido por el sistema. En Windows/iOS/pruebas devuelve listas vacías.
class AndroidMediaStoreBridge {
  const AndroidMediaStoreBridge();

  static const MethodChannel _channel = MethodChannel(
    'com.reddy.music/android_media_scanner',
  );

  bool get isSupported => !kIsWeb && Platform.isAndroid;

  /// Devuelve las rutas absolutas de archivos de audio encontradas por MediaStore
  /// dentro de [folderPaths] (o en todo el teléfono si [folderPaths] es vacío).
  Future<List<String>> queryAudioFiles({List<String>? folderPaths}) async {
    if (!isSupported) return const [];
    try {
      final result = await _channel.invokeListMethod<String>(
        'queryAudioFiles',
        {'folderPaths': folderPaths},
      );
      return result ?? const [];
    } catch (_) {
      return const [];
    }
  }

  /// Detecta automáticamente las carpetas del celular que contienen música local.
  Future<List<String>> discoverMusicFolders() async {
    if (!isSupported) return const [];
    try {
      final result = await _channel.invokeListMethod<String>(
        'discoverMusicFolders',
      );
      return result ?? const [];
    } catch (_) {
      return const [];
    }
  }
}
