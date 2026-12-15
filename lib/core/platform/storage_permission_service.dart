import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';

/// Estado simplificado del permiso de acceso a música local.
enum StoragePermissionStatus {
  /// Permiso concedido (o no requerido en plataformas como Windows/iOS).
  granted,

  /// Permiso aún no concedido; se puede volver a mostrar el diálogo del sistema.
  denied,

  /// Usuario marcó "No volver a preguntar"; debe abrir los ajustes de Android.
  permanentlyDenied,
}

/// Servicio encargado de consultar y solicitar en tiempo de ejecución el permiso
/// de lectura de archivos de audio locales en Android (`READ_MEDIA_AUDIO` en
/// Android 13+ y `READ_EXTERNAL_STORAGE` en Android 12 e inferiores).
class StoragePermissionService {
  const StoragePermissionService();

  /// Indica si la plataforma actual requiere solicitar permiso en tiempo de ejecución.
  bool get requiresRuntimePermission => !kIsWeb && Platform.isAndroid;

  /// Consulta el estado actual del permiso sin mostrar todavía ningún diálogo.
  Future<StoragePermissionStatus> checkAudioPermission() async {
    if (!requiresRuntimePermission) {
      return StoragePermissionStatus.granted;
    }

    try {
      final audioStatus = await Permission.audio.status;
      if (audioStatus.isGranted) return StoragePermissionStatus.granted;

      final storageStatus = await Permission.storage.status;
      if (storageStatus.isGranted) return StoragePermissionStatus.granted;

      if (audioStatus.isPermanentlyDenied &&
          storageStatus.isPermanentlyDenied) {
        return StoragePermissionStatus.permanentlyDenied;
      }
      return StoragePermissionStatus.denied;
    } catch (_) {
      return StoragePermissionStatus.granted;
    }
  }

  /// Muestra el diálogo oficial de Android pidiendo acceso a música y audio local.
  Future<StoragePermissionStatus> requestAudioPermission() async {
    if (!requiresRuntimePermission) {
      return StoragePermissionStatus.granted;
    }

    try {
      // Android 13+ (API 33+): solicita READ_MEDIA_AUDIO ("Música y audio").
      final audioStatus = await Permission.audio.request();
      if (audioStatus.isGranted) {
        // Aprovechamos para pedir permiso de notificaciones en Android 13+ (no bloqueante).
        await _requestNotificationPermissionIfNeeded();
        return StoragePermissionStatus.granted;
      }

      // Android 12 e inferiores (API <= 32): solicita READ_EXTERNAL_STORAGE.
      final storageStatus = await Permission.storage.request();
      if (storageStatus.isGranted) {
        return StoragePermissionStatus.granted;
      }

      if (audioStatus.isPermanentlyDenied ||
          storageStatus.isPermanentlyDenied) {
        return StoragePermissionStatus.permanentlyDenied;
      }

      return StoragePermissionStatus.denied;
    } catch (_) {
      return StoragePermissionStatus.denied;
    }
  }

  /// Abre la pantalla de permisos de la app en los ajustes de Android.
  Future<bool> openSystemSettings() async {
    if (!requiresRuntimePermission) return false;
    return openAppSettings();
  }

  Future<void> _requestNotificationPermissionIfNeeded() async {
    try {
      final notifStatus = await Permission.notification.status;
      if (notifStatus.isDenied) {
        await Permission.notification.request();
      }
    } catch (_) {}
  }
}
