import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables/search_history_table.dart';

part 'search_history_dao.g.dart';

/// DAO encargado del historial local de búsquedas recientes.
@DriftAccessor(tables: [SearchHistory])
class SearchHistoryDao extends DatabaseAccessor<AppDatabase>
    with _$SearchHistoryDaoMixin {
  SearchHistoryDao(super.db);

  /// Observa las búsquedas recientes ordenadas de la más nueva a la más antigua.
  Stream<List<SearchHistoryData>> watchRecent({int limit = 15}) {
    return (select(searchHistory)
          ..orderBy([(t) => OrderingTerm.desc(t.searchedAt)])
          ..limit(limit))
        .watch();
  }

  /// Guarda o actualiza una búsqueda reciente (ignora textos vacíos o de 1 carácter).
  Future<void> recordQuery(String rawQuery) async {
    final trimmed = rawQuery.trim();
    if (trimmed.length < 2) return;

    await into(searchHistory).insert(
      SearchHistoryCompanion.insert(
        query: trimmed,
        searchedAt: Value(DateTime.now()),
      ),
      onConflict: DoUpdate(
        (old) => SearchHistoryCompanion(searchedAt: Value(DateTime.now())),
        target: [searchHistory.query],
      ),
    );
  }

  /// Elimina una búsqueda individual del historial.
  Future<void> deleteById(int id) async {
    await (delete(searchHistory)..where((t) => t.id.equals(id))).go();
  }

  /// Borra todo el historial de búsquedas.
  Future<void> clearAll() async {
    await delete(searchHistory).go();
  }
}
