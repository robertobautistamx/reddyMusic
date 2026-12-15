import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../app_database.dart';
import '../tables/custom_themes_table.dart';

part 'custom_themes_dao.g.dart';

/// DAO encargado de administrar los temas visuales personalizados guardados por el usuario.
@DriftAccessor(tables: [CustomThemes])
class CustomThemesDao extends DatabaseAccessor<AppDatabase>
    with _$CustomThemesDaoMixin {
  CustomThemesDao(super.db);

  static const _uuid = Uuid();

  /// Observa todos los temas guardados ordenados del más reciente al más antiguo.
  Stream<List<CustomTheme>> watchAll() {
    return (select(
      customThemes,
    )..orderBy([(t) => OrderingTerm.desc(t.updatedAt)])).watch();
  }

  /// Guarda un tema nuevo o actualiza uno existente si se proporciona [id].
  Future<String> saveTheme({
    String? id,
    required String name,
    required String configJson,
  }) async {
    final targetId = id ?? _uuid.v4();
    final now = DateTime.now();

    await into(customThemes).insertOnConflictUpdate(
      CustomThemesCompanion(
        id: Value(targetId),
        name: Value(name.trim()),
        configJson: Value(configJson),
        createdAt: id == null ? Value(now) : const Value.absent(),
        updatedAt: Value(now),
      ),
    );
    return targetId;
  }

  /// Elimina un tema guardado por su ID.
  Future<void> deleteTheme(String id) async {
    await (delete(customThemes)..where((t) => t.id.equals(id))).go();
  }
}
