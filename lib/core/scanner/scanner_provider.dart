import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../features/personalization/providers/personalization_provider.dart';
import '../database/app_database.dart';
import '../database/database_provider.dart';
import '../platform/storage_permission_service.dart';
import 'android_media_store_bridge.dart';
import 'library_scanner_service.dart';
import 'scanner_models.dart';

final storagePermissionServiceProvider = Provider<StoragePermissionService>(
  (ref) => const StoragePermissionService(),
);

final androidMediaStoreBridgeProvider = Provider<AndroidMediaStoreBridge>(
  (ref) => const AndroidMediaStoreBridge(),
);

class AudioPermissionNotifier extends AsyncNotifier<StoragePermissionStatus> {
  @override
  Future<StoragePermissionStatus> build() {
    final service = ref.watch(storagePermissionServiceProvider);
    return service.checkAudioPermission();
  }

  Future<StoragePermissionStatus> requestPermission() async {
    final service = ref.read(storagePermissionServiceProvider);
    final result = await service.requestAudioPermission();
    state = AsyncData(result);
    return result;
  }

  Future<StoragePermissionStatus> refresh() async {
    final service = ref.read(storagePermissionServiceProvider);
    final result = await service.checkAudioPermission();
    state = AsyncData(result);
    return result;
  }

  Future<void> openSystemSettings() async {
    final service = ref.read(storagePermissionServiceProvider);
    await service.openSystemSettings();
  }
}

final audioPermissionProvider =
    AsyncNotifierProvider<AudioPermissionNotifier, StoragePermissionStatus>(
      AudioPermissionNotifier.new,
    );

final musicFoldersStreamProvider =
    StreamProvider.autoDispose<List<MusicFolder>>((ref) {
      final dao = ref.watch(musicFoldersDaoProvider);
      return dao.watchAllFolders();
    });

final excludedFoldersStreamProvider =
    StreamProvider.autoDispose<List<ExcludedFolder>>((ref) {
      return ref.watch(musicFoldersDaoProvider).watchExcludedFolders();
    });

final activeTrackCountProvider = StreamProvider<int>((ref) {
  final dao = ref.watch(tracksDaoProvider);
  return dao.watchActiveTrackCount();
});

final missingTrackCountProvider = StreamProvider.autoDispose<int>((ref) {
  final dao = ref.watch(tracksDaoProvider);
  return dao.watchMissingTrackCount();
});

final libraryScannerServiceProvider = Provider<LibraryScannerService>((ref) {
  return LibraryScannerService(
    foldersDao: ref.watch(musicFoldersDaoProvider),
    tracksDao: ref.watch(tracksDaoProvider),
  );
});

class ScannerController extends Notifier<ScanProgress> {
  @override
  ScanProgress build() => const ScanProgress();

  Future<bool> _ensurePermission() async {
    final permissionStatus = await ref
        .read(audioPermissionProvider.notifier)
        .requestPermission();

    if (permissionStatus == StoragePermissionStatus.granted) {
      return true;
    }

    final isPermanent =
        permissionStatus == StoragePermissionStatus.permanentlyDenied;
    state = ScanProgress(
      phase: ScanPhase.error,
      permissionDenied: true,
      permissionPermanentlyDenied: isPermanent,
      errorMessage: isPermanent
          ? 'El permiso de acceso a música fue denegado permanentemente. '
                'Habilítalo en Ajustes del sistema para escanear tus carpetas.'
          : 'Necesitamos tu permiso para leer archivos de música locales en este dispositivo.',
    );
    return false;
  }

  Future<bool> requestStoragePermission() async {
    final granted = await _ensurePermission();
    if (granted && state.permissionDenied) {
      state = const ScanProgress();
    }
    return granted;
  }

  Future<int> discoverAndScanAndroidMusic() async {
    if (state.isScanning) return 0;

    final hasPermission = await _ensurePermission();
    if (!hasPermission) return 0;

    state = const ScanProgress(phase: ScanPhase.discovering);

    final mediaStore = ref.read(androidMediaStoreBridgeProvider);
    final discoveredFolders = await mediaStore.discoverMusicFolders();

    if (discoveredFolders.isEmpty) {
      state = const ScanProgress(
        phase: ScanPhase.error,
        errorMessage:
            'Android no reportó canciones locales en MediaStore. '
            'Verifica que tengas archivos MP3/FLAC/M4A/OGG/WAV/Opus en tu teléfono '
            'o agrega tu carpeta manualmente.',
      );
      return 0;
    }

    final foldersDao = ref.read(musicFoldersDaoProvider);
    var addedFolders = 0;
    for (final folderPath in discoveredFolders) {
      final inserted = await foldersDao.addFolder(folderPath);
      if (inserted) addedFolders++;
    }

    state = const ScanProgress();
    await scanLibrary();
    return addedFolders;
  }

  Future<bool> pickAndAddFolder() async {
    if (state.isScanning) return false;

    final hasPermission = await _ensurePermission();
    if (!hasPermission) return false;

    Uri? selectedUri;
    try {
      selectedUri = await FilePicker.pickDirectory(
        dialogTitle: 'Selecciona una carpeta de música',
      );
    } catch (error) {
      state = ScanProgress(
        phase: ScanPhase.error,
        errorMessage:
            'Android no permite abrir esa carpeta virtual directamente '
            '(por ejemplo "Descargas" o la raíz). Usa "Buscar música en el celular" '
            'o elige una carpeta dentro del almacenamiento interno. ($error)',
      );
      return false;
    }

    if (selectedUri == null) return false;

    final resolvedPath = resolveDirectoryUriToPath(selectedUri);
    if (resolvedPath == null || resolvedPath.isEmpty) {
      state = const ScanProgress(
        phase: ScanPhase.error,
        errorMessage:
            'No se pudo obtener la ruta local de la carpeta elegida. '
            'Prueba usar "Buscar música en el celular".',
      );
      return false;
    }

    final foldersDao = ref.read(musicFoldersDaoProvider);
    final inserted = await foldersDao.addFolder(resolvedPath);

    await scanLibrary();
    return inserted;
  }

  Future<void> removeFolder(int folderId) async {
    if (state.isScanning) return;

    final foldersDao = ref.read(musicFoldersDaoProvider);
    await foldersDao.removeFolder(folderId);
    await scanLibrary();
  }

  Future<bool> pickAndExcludeFolder() async {
    final uri = await FilePicker.pickDirectory(
      dialogTitle: 'Selecciona una carpeta para excluir',
    );
    if (uri == null) return false;
    final resolved = resolveDirectoryUriToPath(uri);
    if (resolved == null || resolved.isEmpty) return false;
    await ref.read(musicFoldersDaoProvider).addExcludedFolder(resolved);
    return true;
  }

  Future<void> removeExcludedFolder(int id) async {
    await ref.read(musicFoldersDaoProvider).removeExcludedFolder(id);
  }

  Future<void> scanLibrary({bool forceFullRescan = false}) async {
    if (state.isScanning) return;

    final hasPermission = await _ensurePermission();
    if (!hasPermission) return;

    state = const ScanProgress(phase: ScanPhase.discovering);

    try {
      final filters = ref.read(activePersonalizationProvider).scanFilters;
      final service = ref.read(libraryScannerServiceProvider);
      await service.scanAllFolders(
        forceFullRescan: forceFullRescan,
        minDurationSeconds: filters.minDurationSeconds,
        minFileSizeKb: filters.minFileSizeKb,
        hideVoiceNotesAndRingtones: filters.hideVoiceNotesAndRingtones,
        onProgress: (progress) {
          state = progress;
        },
      );
    } catch (error) {
      state = ScanProgress(
        phase: ScanPhase.error,
        errorMessage: error.toString(),
      );
    }
  }
}

final scannerControllerProvider =
    NotifierProvider<ScannerController, ScanProgress>(ScannerController.new);

String? resolveDirectoryUriToPath(Uri uri) {
  if (uri.scheme == 'file') {
    return p.normalize(uri.toFilePath());
  }

  if (uri.scheme == 'content') {
    final decoded = Uri.decodeFull(uri.toString());
    const treeMarker = '/tree/';
    final treeIndex = decoded.indexOf(treeMarker);
    if (treeIndex != -1) {
      var treeSpec = decoded.substring(treeIndex + treeMarker.length);

      final docIndex = treeSpec.indexOf('/document/');
      if (docIndex != -1) {
        treeSpec = treeSpec.substring(0, docIndex);
      }

      final colonIndex = treeSpec.indexOf(':');
      if (colonIndex != -1) {
        final volume = treeSpec.substring(0, colonIndex);
        final relative = treeSpec.substring(colonIndex + 1);
        if (volume.toLowerCase() == 'primary') {
          return relative.isEmpty
              ? '/storage/emulated/0'
              : p.posix.normalize('/storage/emulated/0/$relative');
        }
        return relative.isEmpty
            ? '/storage/$volume'
            : p.posix.normalize('/storage/$volume/$relative');
      }
    }
  }

  final fallback = Uri.decodeFull(uri.path);
  return fallback.isEmpty ? null : p.normalize(fallback);
}
