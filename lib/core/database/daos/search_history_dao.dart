import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables/search_history_table.dart';

part 'search_history_dao.g.dart';

@DriftAccessor(tables: [SearchHistory])
class SearchHistoryDao extends DatabaseAccessor<AppDatabase>
    with _$SearchHistoryDaoMixin {
  SearchHistoryDao(super.db);

  Stream<List<SearchHistoryData>> watchRecent({int limit = 15}) {
    return (select(searchHistory)
          ..orderBy([(t) => OrderingTerm.desc(t.searchedAt)])
          ..limit(limit))
        .watch();
  }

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

  Future<void> deleteById(int id) async {
    await (delete(searchHistory)..where((t) => t.id.equals(id))).go();
  }

  Future<void> clearAll() async {
    await delete(searchHistory).go();
  }
}
