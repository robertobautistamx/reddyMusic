import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../database/app_database.dart';

/// Puente seguro entre el reproductor de Reddy Music y los controles multimedia
/// nativos de Windows (SMTC: panel de volumen y teclas multimedia del teclado).
///
/// Se comunica mediante `MethodChannel` con nuestra implementación C++ WinRT
/// en `windows/runner/windows_smtc_channel.cpp` (sin requerir Rust ni cargokit).
/// En Android/iOS o pruebas donde SMTC no aplica, todas las llamadas son no-op.
class WindowsSmtcBridge {
  static const MethodChannel _channel = MethodChannel(
    'com.reddy.music/windows_smtc',
  );

  bool _initialized = false;

  /// Conecta los eventos de teclas multimedia de Windows con el reproductor.
  Future<void> initialize({
    required Future<void> Function() onPlay,
    required Future<void> Function() onPause,
    required Future<void> Function() onNext,
    required Future<void> Function() onPrevious,
    required Future<void> Function() onStop,
  }) async {
    if (kIsWeb || !Platform.isWindows || _initialized) return;

    _channel.setMethodCallHandler((call) async {
      if (call.method != 'buttonPressed') return;
      final action = call.arguments as String?;
      switch (action) {
        case 'play':
          await onPlay();
        case 'pause':
          await onPause();
        case 'next':
          await onNext();
        case 'previous':
          await onPrevious();
        case 'stop':
          await onStop();
      }
    });

    _initialized = true;
  }

  /// Actualiza título, artista y álbum visibles en el panel multimedia de Windows.
  Future<void> updateTrack(Track? track) async {
    if (kIsWeb || !Platform.isWindows || !_initialized) return;

    try {
      if (track == null) {
        await _channel.invokeMethod<void>('clearMetadata');
        return;
      }

      await _channel.invokeMethod<void>('updateTrack', {
        'title': track.title,
        'artist': track.artist,
        'album': track.album,
      });
    } catch (_) {
      // Ignoramos errores transitorios o entorno de pruebas sin canal nativo.
    }
  }

  /// Sincroniza el estado Play / Pausa / Detenido con Windows.
  Future<void> updatePlaybackStatus({
    required bool hasTrack,
    required bool isPlaying,
  }) async {
    if (kIsWeb || !Platform.isWindows || !_initialized) return;

    try {
      final status = !hasTrack ? 'stopped' : (isPlaying ? 'playing' : 'paused');
      await _channel.invokeMethod<void>('updatePlaybackStatus', {
        'status': status,
      });
    } catch (_) {}
  }

  /// Libera el handler al cerrar la aplicación.
  Future<void> dispose() async {
    if (_initialized) {
      _channel.setMethodCallHandler(null);
      _initialized = false;
    }
  }
}
