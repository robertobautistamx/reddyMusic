import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;

import '../app_database.dart';
import '../tables/excluded_folders_table.dart';
import '../tables/music_folders_table.dart';

part 'music_folders_dao.g.dart';

@DriftAccessor(tables: [MusicFolders, ExcludedFolders])
class MusicFoldersDao extends DatabaseAccessor<AppDatabase>
    with _$MusicFoldersDaoMixin {
  MusicFoldersDao(super.db);

  Stream<List<MusicFolder>> watchAllFolders() {
    return (select(
      musicFolders,
    )..orderBy([(t) => OrderingTerm.asc(t.addedAt)])).watch();
  }

  Future<List<MusicFolder>> getAllFolders() {
    return (select(
      musicFolders,
    )..orderBy([(t) => OrderingTerm.asc(t.addedAt)])).get();
  }

  Future<bool> addFolder(String rawPath) async {
    final normalizedPath = p.normalize(rawPath);
    final existing = await (select(
      musicFolders,
    )..where((t) => t.path.equals(normalizedPath))).getSingleOrNull();

    if (existing != null) {
      return false;
    }

    await into(musicFolders)
        .insert(MusicFoldersCompanion.insert(path: normalizedPath));
    return true;
  }

  Future<void> removeFolder(int folderId) async {
    await (delete(musicFolders)..where((t) => t.id.equals(folderId))).go();
  }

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

    await into(excludedFolders)
        .insert(ExcludedFoldersCompanion.insert(path: normalizedPath));
    return true;
  }

  Future<void> removeExcludedFolder(int id) async {
    await (delete(excludedFolders)..where((t) => t.id.equals(id))).go();
  }
}
