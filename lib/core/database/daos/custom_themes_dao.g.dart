// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'custom_themes_dao.dart';

// ignore_for_file: type=lint
mixin _$CustomThemesDaoMixin on DatabaseAccessor<AppDatabase> {
  $CustomThemesTable get customThemes => attachedDatabase.customThemes;
  CustomThemesDaoManager get managers => CustomThemesDaoManager(this);
}

class CustomThemesDaoManager {
  final _$CustomThemesDaoMixin _db;
  CustomThemesDaoManager(this._db);
  $$CustomThemesTableTableManager get customThemes =>
      $$CustomThemesTableTableManager(_db.attachedDatabase, _db.customThemes);
}
