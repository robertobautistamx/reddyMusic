import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';

enum StoragePermissionStatus { granted, denied, permanentlyDenied }

class StoragePermissionService {
  const StoragePermissionService();

  bool get requiresRuntimePermission => !kIsWeb && Platform.isAndroid;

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

  Future<StoragePermissionStatus> requestAudioPermission() async {
    if (!requiresRuntimePermission) {
      return StoragePermissionStatus.granted;
    }

    try {
      final audioStatus = await Permission.audio.request();
      if (audioStatus.isGranted) {
        await _requestNotificationPermissionIfNeeded();
        return StoragePermissionStatus.granted;
      }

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

  Future<bool> openSystemSettings() async {
    if (!requiresRuntimePermission) return false;
    return openAppSettings();
  }

  static bool _notificationPromptChecked = false;

  Future<void> ensureNotificationPermissionRequested() async {
    if (!requiresRuntimePermission || _notificationPromptChecked) return;
    _notificationPromptChecked = true;
    await _requestNotificationPermissionIfNeeded();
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
