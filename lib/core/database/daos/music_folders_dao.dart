import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;

import '../app_database.dart';
import '../tables/excluded_folders_table.dart';
import '../tables/music_folders_table.dart';

part 'music_folders_dao.g.dart';

/// DAO encargado de administrar las carpetas raíz y carpetas excluidas del escaneo.
@DriftAccessor(tables: [MusicFolders, ExcludedFolders])
class MusicFoldersDao extends DatabaseAccessor<AppDatabase>
    with _$MusicFoldersDaoMixin {
  MusicFoldersDao(super.db);

  /// Observa en tiempo real la lista de carpetas configuradas.
  Stream<List<MusicFolder>> watchAllFolders() {
    return (select(
      musicFolders,
    )..orderBy([(t) => OrderingTerm.asc(t.addedAt)])).watch();
  }

  /// Obtiene una fotografía actual de todas las carpetas configuradas.
  Future<List<MusicFolder>> getAllFolders() {
    return (select(
      musicFolders,
    )..orderBy([(t) => OrderingTerm.asc(t.addedAt)])).get();
  }

  /// Agrega una carpeta nueva normalizando su ruta.
  ///
  /// Devuelve `true` si se insertó, o `false` si ya existía en la lista.
  Future<bool> addFolder(String rawPath) async {
    final normalizedPath = p.normalize(rawPath);
    final existing = await (select(
      musicFolders,
    )..where((t) => t.path.equals(normalizedPath))).getSingleOrNull();

    if (existing != null) {
      return false;
    }

    await into(
      musicFolders,
    ).insert(MusicFoldersCompanion.insert(path: normalizedPath));
    return true;
  }

  /// Elimina una carpeta de la lista de escaneo.
  Future<void> removeFolder(int folderId) async {
    await (delete(musicFolders)..where((t) => t.id.equals(folderId))).go();
  }

  /// Actualiza la marca de tiempo del último escaneo completado para las carpetas.
  Future<void> markFoldersScanned(
    Iterable<int> folderIds,
    DateTime scannedAt,
  ) async {
    final ids = folderIds.toList();
    if (ids.isEmpty) return;

    await (update(musicFolders)..where((t) => t.id.isIn(ids))).write(
      MusicFoldersCompanion(lastScannedAt: Value(scannedAt)),
    );
  }

  // --- Carpetas excluidas ---

  /// Observa las carpetas excluidas del escaneo (ej. notas de voz o tonos).
  Stream<List<ExcludedFolder>> watchExcludedFolders() {
    return (select(
      excludedFolders,
    )..orderBy([(t) => OrderingTerm.asc(t.addedAt)])).watch();
  }

  Future<List<ExcludedFolder>> getExcludedFolders() {
    return select(excludedFolders).get();
  }

  Future<bool> addExcludedFolder(String rawPath) async {
    final normalizedPath = p.normalize(rawPath);
    final existing = await (select(
      excludedFolders,
    )..where((t) => t.path.equals(normalizedPath))).getSingleOrNull();
    if (existing != null) return false;

    await into(
      excludedFolders,
    ).insert(ExcludedFoldersCompanion.insert(path: normalizedPath));
    return true;
  }

  Future<void> removeExcludedFolder(int id) async {
    await (delete(excludedFolders)..where((t) => t.id.equals(id))).go();
  }
}
