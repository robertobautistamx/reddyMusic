import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_provider.dart';
import '../models/wrapped_models.dart';

/// Controlador del filtro activo de Estadísticas / Wrapped.
class WrappedFilterNotifier extends Notifier<WrappedFilter> {
  @override
  WrappedFilter build() {
    return WrappedFilter(
      periodType: WrappedPeriodType.currentMonth,
      selectedYear: DateTime.now().year,
    );
  }

  void setPeriodType(WrappedPeriodType periodType) {
    state = state.copyWith(periodType: periodType);
  }

  void setSelectedYear(int year) {
    state = state.copyWith(
      periodType: WrappedPeriodType.selectedYear,
      selectedYear: year,
    );
  }
}

final wrappedFilterProvider =
    NotifierProvider<WrappedFilterNotifier, WrappedFilter>(
      WrappedFilterNotifier.new,
    );

/// Años disponibles para el selector de año en Estadísticas.
final wrappedAvailableYearsProvider = StreamProvider<List<int>>((ref) {
  final dao = ref.watch(playbackEventsDaoProvider);
  return dao.watchAvailableYears();
});

/// Reporte reactivo de Estadísticas según cualquiera de los 6 periodos.
final wrappedReportProvider = StreamProvider<WrappedReport>((ref) {
  final dao = ref.watch(playbackEventsDaoProvider);
  final filter = ref.watch(wrappedFilterProvider);
  final now = DateTime.now();

  DateTime? startInclusive;
  DateTime? endExclusive;

  switch (filter.periodType) {
    case WrappedPeriodType.today:
      startInclusive = DateTime(now.year, now.month, now.day);
      endExclusive = startInclusive.add(const Duration(days: 1));
    case WrappedPeriodType.last7Days:
      startInclusive = now.subtract(const Duration(days: 7));
      endExclusive = null;
    case WrappedPeriodType.last30Days:
      startInclusive = now.subtract(const Duration(days: 30));
      endExclusive = null;
    case WrappedPeriodType.currentMonth:
      startInclusive = DateTime(now.year, now.month, 1);
      endExclusive = DateTime(now.year, now.month + 1, 1);
    case WrappedPeriodType.selectedYear:
      startInclusive = DateTime(filter.selectedYear, 1, 1);
      endExclusive = DateTime(filter.selectedYear + 1, 1, 1);
    case WrappedPeriodType.allTime:
      startInclusive = null;
      endExclusive = null;
  }

  return dao
      .watchEventsWithTracks(
        startInclusive: startInclusive,
        endExclusive: endExclusive,
      )
      .map((rows) => computeWrappedReport(rows: rows, filter: filter));
});
