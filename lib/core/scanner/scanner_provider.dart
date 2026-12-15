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

/// Provider del servicio de permisos de almacenamiento/audio local.
final storagePermissionServiceProvider = Provider<StoragePermissionService>(
  (ref) => const StoragePermissionService(),
);

/// Provider del puente MediaStore nativo de Android.
final androidMediaStoreBridgeProvider = Provider<AndroidMediaStoreBridge>(
  (ref) => const AndroidMediaStoreBridge(),
);

/// Estado reactivo del permiso de música local en Android.
class AudioPermissionNotifier extends AsyncNotifier<StoragePermissionStatus> {
  @override
  Future<StoragePermissionStatus> build() {
    final service = ref.watch(storagePermissionServiceProvider);
    return service.checkAudioPermission();
  }

  /// Solicita el permiso al sistema y actualiza el estado en la interfaz.
  Future<StoragePermissionStatus> requestPermission() async {
    final service = ref.read(storagePermissionServiceProvider);
    final result = await service.requestAudioPermission();
    state = AsyncData(result);
    return result;
  }

  /// Vuelve a comprobar el estado (útil tras volver de los ajustes de Android).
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

/// Stream reactivo con las carpetas de música configuradas por el usuario.
final musicFoldersStreamProvider = StreamProvider<List<MusicFolder>>((ref) {
  final dao = ref.watch(musicFoldersDaoProvider);
  return dao.watchAllFolders();
});

/// Stream reactivo con las carpetas excluidas del escaneo.
final excludedFoldersStreamProvider = StreamProvider<List<ExcludedFolder>>((
  ref,
) {
  return ref.watch(musicFoldersDaoProvider).watchExcludedFolders();
});

/// Stream reactivo con la cantidad total de canciones disponibles en biblioteca.
final activeTrackCountProvider = StreamProvider<int>((ref) {
  final dao = ref.watch(tracksDaoProvider);
  return dao.watchActiveTrackCount();
});

/// Stream reactivo con la cantidad de canciones marcadas como "Archivo no encontrado".
final missingTrackCountProvider = StreamProvider<int>((ref) {
  final dao = ref.watch(tracksDaoProvider);
  return dao.watchMissingTrackCount();
});

/// Provider del servicio coordinador de escaneo.
final libraryScannerServiceProvider = Provider<LibraryScannerService>((ref) {
  return LibraryScannerService(
    foldersDao: ref.watch(musicFoldersDaoProvider),
    tracksDao: ref.watch(tracksDaoProvider),
  );
});

/// Controlador de estado (Riverpod 3) que gestiona permisos, carpetas y escaneo en vivo.
class ScannerController extends Notifier<ScanProgress> {
  @override
  ScanProgress build() => const ScanProgress();

  /// Verifica y solicita al usuario el permiso de acceso a música local (Android).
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

  /// Solicita el permiso explícitamente desde el banner de Ajustes.
  Future<bool> requestStoragePermission() async {
    final granted = await _ensurePermission();
    if (granted && state.permissionDenied) {
      state = const ScanProgress();
    }
    return granted;
  }

  /// En Android: detecta automáticamente todas las carpetas con música del
  /// teléfono mediante MediaStore, las agrega a SQLite y las escanea al instante.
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

    // Liberamos el estado discovering para que scanLibrary pueda ejecutarse.
    state = const ScanProgress();
    await scanLibrary();
    return addedFolders;
  }

  /// Abre el selector nativo de carpetas, agrega la elegida a SQLite y
  /// dispara automáticamente el escaneo en segundo plano.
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

    // Aunque la carpeta ya existiera, disparamos el escaneo para detectar archivos nuevos.
    await scanLibrary();
    return inserted;
  }

  /// Quita una carpeta de la lista y actualiza el estado de la biblioteca.
  Future<void> removeFolder(int folderId) async {
    if (state.isScanning) return;

    final foldersDao = ref.read(musicFoldersDaoProvider);
    await foldersDao.removeFolder(folderId);
    await scanLibrary();
  }

  /// Permite excluir una carpeta específica del escaneo local.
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

  /// Lanza el escaneo (incremental por defecto, o completo si [forceFullRescan]).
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

/// Provider principal para observar el progreso del escaneo y ejecutar acciones.
final scannerControllerProvider =
    NotifierProvider<ScannerController, ScanProgress>(ScannerController.new);

/// Convierte el [Uri] devuelto por `FilePicker.pickDirectory()` a una ruta local.
///
/// - En Windows / macOS / Linux / iOS devuelve un `file://` URI -> `toFilePath()`.
/// - En Android SAF (`content://...tree/primary%3AMusic`) lo traduce al path
///   de almacenamiento interno (`/storage/emulated/0/Music`).
/// - En tarjetas SD Android (`content://...tree/1234-5678%3AMusic`) lo traduce
///   a `/storage/1234-5678/Music`.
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
      // En algunos teléfonos Android el URI termina en `/document/...`; lo recortamos.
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

  // En android_file_picker sin opciones SAF, `pickDirectory` devuelve una ruta
  // directa sin esquema (ej. `/storage/emulated/0/Music`).
  final fallback = Uri.decodeFull(uri.path);
  return fallback.isEmpty ? null : p.normalize(fallback);
}
