// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'music_folders_dao.dart';

// ignore_for_file: type=lint
mixin _$MusicFoldersDaoMixin on DatabaseAccessor<AppDatabase> {
  $MusicFoldersTable get musicFolders => attachedDatabase.musicFolders;
  $ExcludedFoldersTable get excludedFolders => attachedDatabase.excludedFolders;
  MusicFoldersDaoManager get managers => MusicFoldersDaoManager(this);
}

class MusicFoldersDaoManager {
  final _$MusicFoldersDaoMixin _db;
  MusicFoldersDaoManager(this._db);
  $$MusicFoldersTableTableManager get musicFolders =>
      $$MusicFoldersTableTableManager(_db.attachedDatabase, _db.musicFolders);
  $$ExcludedFoldersTableTableManager get excludedFolders =>
      $$ExcludedFoldersTableTableManager(
        _db.attachedDatabase,
        _db.excludedFolders,
      );
}
