import '../../../core/database/app_database.dart';

/// Filtros de periodo disponibles en el módulo de Estadísticas / Wrapped.
enum WrappedPeriodType {
  today('Hoy'),
  last7Days('7 días'),
  last30Days('30 días'),
  currentMonth('Este mes'),
  selectedYear('Este año'),
  allTime('Todo');

  const WrappedPeriodType(this.label);

  final String label;
}

/// Estado del filtro activo en la pantalla de Wrapped.
class WrappedFilter {
  const WrappedFilter({required this.periodType, required this.selectedYear});

  final WrappedPeriodType periodType;
  final int selectedYear;

  WrappedFilter copyWith({WrappedPeriodType? periodType, int? selectedYear}) {
    return WrappedFilter(
      periodType: periodType ?? this.periodType,
      selectedYear: selectedYear ?? this.selectedYear,
    );
  }
}

/// Unión ligera de un evento de reproducción con su canción asociada.
class PlaybackEventWithTrack {
  const PlaybackEventWithTrack({required this.event, required this.track});

  final PlaybackEvent event;
  final Track track;
}

/// Elemento clasificado en cualquiera de los Top 5 (canción, artista, álbum o género).
class WrappedRankedItem {
  const WrappedRankedItem({
    required this.title,
    this.subtitle,
    this.coverPath,
    required this.playCount,
    required this.totalDurationMs,
  });

  final String title;
  final String? subtitle;
  final String? coverPath;
  final int playCount;
  final int totalDurationMs;

  int get totalMinutes => (totalDurationMs / 60000).round();
}

/// Mes con mayor tiempo de escucha dentro del periodo analizado.
class PeakMonthStat {
  const PeakMonthStat({
    required this.year,
    required this.month,
    required this.totalDurationMs,
    required this.playCount,
  });

  final int year;
  final int month;
  final int totalDurationMs;
  final int playCount;

  String get monthLabel => '${_spanishMonthName(month)} $year';
  int get totalMinutes => (totalDurationMs / 60000).round();
}

/// Horario musical predominante calculado según `localHour` (0–23).
enum ListeningHabit {
  morning('Mañanero', '05:00 – 11:59'),
  afternoon('De tarde', '12:00 – 19:59'),
  night('Nocturno', '20:00 – 04:59');

  const ListeningHabit(this.label, this.timeRange);

  final String label;
  final String timeRange;
}

/// Distribución de escuchas por franja horaria.
class ListeningHabitStat {
  const ListeningHabitStat({
    required this.dominant,
    required this.morningPercent,
    required this.afternoonPercent,
    required this.nightPercent,
  });

  final ListeningHabit dominant;
  final int morningPercent;
  final int afternoonPercent;
  final int nightPercent;
}

/// Comparativa de tiempo escuchado entre PC y Celular.
class DeviceSplitStat {
  const DeviceSplitStat({
    required this.pcDurationMs,
    required this.mobileDurationMs,
    required this.otherDurationMs,
    required this.pcPercent,
    required this.mobilePercent,
  });

  final int pcDurationMs;
  final int mobileDurationMs;
  final int otherDurationMs;
  final int pcPercent;
  final int mobilePercent;

  bool get hasData => pcDurationMs + mobileDurationMs + otherDurationMs > 0;

  String get summaryHeadline {
    if (!hasData) return 'Sin datos de dispositivos todavía';
    if (pcDurationMs > 0 && mobileDurationMs > 0) {
      return '$pcPercent % en PC y $mobilePercent % en Celular';
    }
    if (pcDurationMs > 0) return '100 % en PC';
    if (mobileDurationMs > 0) return '100 % en Celular';
    return 'Otros dispositivos';
  }
}

/// Reporte completo calculado para la vista Wrapped.
class WrappedReport {
  const WrappedReport({
    required this.filter,
    required this.totalEvents,
    required this.totalDurationMs,
    required this.uniqueTracksCount,
    required this.uniqueArtistsCount,
    required this.topTracks,
    required this.topArtists,
    required this.topAlbums,
    required this.topGenres,
    required this.mostRepeatedTrack,
    required this.peakMonth,
    required this.habit,
    required this.maxStreakDays,
    required this.deviceSplit,
    this.hourlyPlayCounts = const [],
    this.recentHistory = const [],
  });

  final WrappedFilter filter;
  final int totalEvents;
  final int totalDurationMs;
  final int uniqueTracksCount;
  final int uniqueArtistsCount;
  final List<WrappedRankedItem> topTracks;
  final List<WrappedRankedItem> topArtists;
  final List<WrappedRankedItem> topAlbums;
  final List<WrappedRankedItem> topGenres;
  final WrappedRankedItem? mostRepeatedTrack;
  final PeakMonthStat? peakMonth;
  final ListeningHabitStat? habit;
  final int maxStreakDays;
  final DeviceSplitStat deviceSplit;
  final List<int> hourlyPlayCounts;
  final List<PlaybackEventWithTrack> recentHistory;

  bool get isEmpty => totalEvents == 0;
  int get totalMinutes => (totalDurationMs / 60000).round();
  double get totalHours => totalDurationMs / 3600000.0;
}

/// Motor analítico puro que transforma los eventos filtrados en un [WrappedReport].
WrappedReport computeWrappedReport({
  required List<PlaybackEventWithTrack> rows,
  required WrappedFilter filter,
}) {
  if (rows.isEmpty) {
    return WrappedReport(
      filter: filter,
      totalEvents: 0,
      totalDurationMs: 0,
      uniqueTracksCount: 0,
      uniqueArtistsCount: 0,
      topTracks: const [],
      topArtists: const [],
      topAlbums: const [],
      topGenres: const [],
      mostRepeatedTrack: null,
      peakMonth: null,
      habit: null,
      maxStreakDays: 0,
      deviceSplit: const DeviceSplitStat(
        pcDurationMs: 0,
        mobileDurationMs: 0,
        otherDurationMs: 0,
        pcPercent: 0,
        mobilePercent: 0,
      ),
    );
  }

  var totalDurationMs = 0;
  final uniqueTrackIds = <String>{};
  final uniqueArtists = <String>{};

  final trackBuckets = <String, _MutableBucket>{};
  final artistBuckets = <String, _MutableBucket>{};
  final albumBuckets = <String, _MutableBucket>{};
  final genreBuckets = <String, _MutableBucket>{};
  final monthBuckets = <(int, int), _MonthAccumulator>{};

  var morningMs = 0;
  var afternoonMs = 0;
  var nightMs = 0;
  final hourlyCounts = List<int>.filled(24, 0);

  var pcMs = 0;
  var mobileMs = 0;
  var otherMs = 0;

  final activeLocalDays = <DateTime>{};

  for (final row in rows) {
    final event = row.event;
    final track = row.track;
    final ms = event.durationPlayedMs > 0 ? event.durationPlayedMs : 0;

    totalDurationMs += ms;
    uniqueTrackIds.add(track.id);
    uniqueArtists.add(track.artist);

    // 1. Acumuladores de Top 5.
    trackBuckets
        .putIfAbsent(
          track.id,
          () => _MutableBucket(
            title: track.title,
            subtitle: track.artist,
            coverPath: track.coverPath,
          ),
        )
        .add(ms, coverPath: track.coverPath);

    artistBuckets
        .putIfAbsent(
          track.artist,
          () => _MutableBucket(title: track.artist, coverPath: track.coverPath),
        )
        .add(ms, coverPath: track.coverPath);

    final albumKey = '${track.album}::${track.albumArtist ?? track.artist}';
    albumBuckets
        .putIfAbsent(
          albumKey,
          () => _MutableBucket(
            title: track.album,
            subtitle: track.albumArtist ?? track.artist,
            coverPath: track.coverPath,
          ),
        )
        .add(ms, coverPath: track.coverPath);

    final normalizedGenre = track.genre?.trim();
    final genreLabel = (normalizedGenre != null && normalizedGenre.isNotEmpty)
        ? normalizedGenre
        : 'Sin género';
    genreBuckets
        .putIfAbsent(genreLabel, () => _MutableBucket(title: genreLabel))
        .add(ms);

    // 2. Mes pico.
    final localDate = event.playedAt.toLocal();
    final monthKey = (localDate.year, localDate.month);
    monthBuckets.putIfAbsent(monthKey, _MonthAccumulator.new).add(ms);

    // 3. Días activos para calcular racha máxima (Streak).
    activeLocalDays.add(
      DateTime(localDate.year, localDate.month, localDate.day),
    );

    // 4. Horario habitual usando `localHour` (0..23).
    final hour = event.localHour.clamp(0, 23);
    hourlyCounts[hour]++;
    if (hour >= 5 && hour <= 11) {
      morningMs += ms > 0 ? ms : 1;
    } else if (hour >= 12 && hour <= 19) {
      afternoonMs += ms > 0 ? ms : 1;
    } else {
      nightMs += ms > 0 ? ms : 1;
    }

    // 5. Comparativa de dispositivos (PC vs. Celular).
    final deviceType = event.deviceType.toLowerCase();
    if (deviceType == 'windows' ||
        deviceType == 'macos' ||
        deviceType == 'linux') {
      pcMs += ms > 0 ? ms : 1;
    } else if (deviceType == 'android' || deviceType == 'ios') {
      mobileMs += ms > 0 ? ms : 1;
    } else {
      otherMs += ms > 0 ? ms : 1;
    }
  }

  // Top 10 canciones y artistas; Top 5 álbumes y géneros.
  final topTracks = _topN(trackBuckets.values, 10);
  final topArtists = _topN(artistBuckets.values, 10);
  final topAlbums = _topN(albumBuckets.values, 5);
  final topGenres = _topN(genreBuckets.values, 5);

  // Canción más repetida: prioridad al mayor número de reproducciones.
  final allTracksByRepeats = trackBuckets.values.toList()
    ..sort((a, b) {
      final byCount = b.playCount.compareTo(a.playCount);
      if (byCount != 0) return byCount;
      return b.totalDurationMs.compareTo(a.totalDurationMs);
    });
  final mostRepeatedTrack = allTracksByRepeats.first.toRankedItem();

  // Mes pico (mayor tiempo escuchado).
  final sortedMonths = monthBuckets.entries.toList()
    ..sort((a, b) {
      final byMs = b.value.totalDurationMs.compareTo(a.value.totalDurationMs);
      if (byMs != 0) return byMs;
      return b.value.playCount.compareTo(a.value.playCount);
    });
  final bestMonthEntry = sortedMonths.first;
  final peakMonth = PeakMonthStat(
    year: bestMonthEntry.key.$1,
    month: bestMonthEntry.key.$2,
    totalDurationMs: bestMonthEntry.value.totalDurationMs,
    playCount: bestMonthEntry.value.playCount,
  );

  // Horario musical predominante y porcentajes.
  final habitTotal = morningMs + afternoonMs + nightMs;
  final morningPct = habitTotal > 0
      ? (morningMs * 100 / habitTotal).round()
      : 0;
  final afternoonPct = habitTotal > 0
      ? (afternoonMs * 100 / habitTotal).round()
      : 0;
  final nightPct = (100 - morningPct - afternoonPct).clamp(0, 100);

  ListeningHabit dominantHabit;
  if (morningMs >= afternoonMs && morningMs >= nightMs) {
    dominantHabit = ListeningHabit.morning;
  } else if (afternoonMs >= morningMs && afternoonMs >= nightMs) {
    dominantHabit = ListeningHabit.afternoon;
  } else {
    dominantHabit = ListeningHabit.night;
  }

  // Racha máxima de días consecutivos escuchando música.
  final maxStreakDays = _computeMaxStreakDays(activeLocalDays);

  // Comparativa PC vs Celular (porcentajes suman 100 % cuando ambos/alguno tiene datos).
  final pcMobileTotal = pcMs + mobileMs;
  final pcPct = pcMobileTotal > 0 ? (pcMs * 100 / pcMobileTotal).round() : 0;
  final mobilePct = pcMobileTotal > 0 ? (100 - pcPct).clamp(0, 100) : 0;

  return WrappedReport(
    filter: filter,
    totalEvents: rows.length,
    totalDurationMs: totalDurationMs,
    uniqueTracksCount: uniqueTrackIds.length,
    uniqueArtistsCount: uniqueArtists.length,
    topTracks: topTracks,
    topArtists: topArtists,
    topAlbums: topAlbums,
    topGenres: topGenres,
    mostRepeatedTrack: mostRepeatedTrack,
    peakMonth: peakMonth,
    habit: ListeningHabitStat(
      dominant: dominantHabit,
      morningPercent: morningPct,
      afternoonPercent: afternoonPct,
      nightPercent: nightPct,
    ),
    maxStreakDays: maxStreakDays,
    deviceSplit: DeviceSplitStat(
      pcDurationMs: pcMs,
      mobileDurationMs: mobileMs,
      otherDurationMs: otherMs,
      pcPercent: pcPct,
      mobilePercent: mobilePct,
    ),
    hourlyPlayCounts: hourlyCounts,
    recentHistory: rows.reversed.take(25).toList(growable: false),
  );
}

List<WrappedRankedItem> _topN(Iterable<_MutableBucket> buckets, int limit) {
  final list = buckets.toList()
    ..sort((a, b) {
      final byDuration = b.totalDurationMs.compareTo(a.totalDurationMs);
      if (byDuration != 0) return byDuration;
      final byCount = b.playCount.compareTo(a.playCount);
      if (byCount != 0) return byCount;
      return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    });
  return list.take(limit).map((b) => b.toRankedItem()).toList();
}

int _computeMaxStreakDays(Set<DateTime> activeDays) {
  if (activeDays.isEmpty) return 0;

  final sortedDays = activeDays.toList()..sort();
  var maxStreak = 1;
  var currentStreak = 1;

  for (var i = 1; i < sortedDays.length; i++) {
    // Comparamos usando DateTime.utc para evitar saltos por horario de verano (DST).
    final prevUtc = DateTime.utc(
      sortedDays[i - 1].year,
      sortedDays[i - 1].month,
      sortedDays[i - 1].day,
    );
    final currUtc = DateTime.utc(
      sortedDays[i].year,
      sortedDays[i].month,
      sortedDays[i].day,
    );

    if (currUtc.difference(prevUtc).inDays == 1) {
      currentStreak++;
      if (currentStreak > maxStreak) {
        maxStreak = currentStreak;
      }
    } else {
      currentStreak = 1;
    }
  }

  return maxStreak;
}

/// Formatea un total en milisegundos de forma amigable para tarjetas de Wrapped.
String formatListeningTime(int durationMs) {
  final totalMinutes = (durationMs / 60000).round();
  if (totalMinutes < 60) {
    return '$totalMinutes min';
  }
  final hours = totalMinutes ~/ 60;
  final minutes = totalMinutes % 60;
  if (minutes == 0) {
    return '$hours ${hours == 1 ? 'hora' : 'horas'}';
  }
  return '$hours h $minutes min';
}

String _spanishMonthName(int month) {
  const names = [
    '',
    'Enero',
    'Febrero',
    'Marzo',
    'Abril',
    'Mayo',
    'Junio',
    'Julio',
    'Agosto',
    'Septiembre',
    'Octubre',
    'Noviembre',
    'Diciembre',
  ];
  return (month >= 1 && month <= 12) ? names[month] : 'Mes $month';
}

class _MutableBucket {
  _MutableBucket({required this.title, this.subtitle, this.coverPath});

  final String title;
  final String? subtitle;
  String? coverPath;
  int playCount = 0;
  int totalDurationMs = 0;

  void add(int durationMs, {String? coverPath}) {
    playCount++;
    totalDurationMs += durationMs;
    if ((this.coverPath == null || this.coverPath!.isEmpty) &&
        coverPath != null &&
        coverPath.isNotEmpty) {
      this.coverPath = coverPath;
    }
  }

  WrappedRankedItem toRankedItem() {
    return WrappedRankedItem(
      title: title,
      subtitle: subtitle,
      coverPath: coverPath,
      playCount: playCount,
      totalDurationMs: totalDurationMs,
    );
  }
}

class _MonthAccumulator {
  int totalDurationMs = 0;
  int playCount = 0;

  void add(int durationMs) {
    totalDurationMs += durationMs;
    playCount++;
  }
}
