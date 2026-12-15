import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reddy_music/core/database/app_database.dart';
import 'package:reddy_music/core/database/daos/settings_dao.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    // Base de datos SQLite temporal en memoria: rápida y sin tocar disco.
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test('SettingsDao guarda y recupera preferencias y genera deviceId único', () async {
    expect(await db.settingsDao.getValue(SettingKeys.themeMode), isNull);

    await db.settingsDao.setValue(SettingKeys.themeMode, 'dark');
    expect(await db.settingsDao.getValue(SettingKeys.themeMode), 'dark');

    // Al pedir el deviceId dos veces debe devolver exactamente el mismo UUID.
    final firstId = await db.settingsDao.getOrCreateDeviceId();
    final secondId = await db.settingsDao.getOrCreateDeviceId();
    expect(firstId, isNotEmpty);
    expect(secondId, equals(firstId));
  });

  test('Las tablas relacionales respetan claves foráneas y borrado en cascada', () async {
    const trackId = 'track-001';
    const playlistId = 'playlist-001';

    await db.into(db.tracks).insert(
          TracksCompanion.insert(
            id: trackId,
            fileName: '01 - Intro.flac',
            title: 'Intro',
            artist: const Value('Reddy Band'),
            album: const Value('Primer Álbum'),
            durationMs: const Value(185000),
          ),
        );

    await db.into(db.playlists).insert(
          PlaylistsCompanion.insert(
            id: playlistId,
            name: 'Favoritas de prueba',
          ),
        );

    await db.into(db.playlistTracks).insert(
          PlaylistTracksCompanion.insert(
            playlistId: playlistId,
            trackId: trackId,
            position: 0,
          ),
        );

    await db.into(db.playbackEvents).insert(
          PlaybackEventsCompanion.insert(
            eventId: 'evt-001',
            trackId: trackId,
            playedAt: DateTime(2026, 5, 1, 21, 30),
            localHour: 21,
            durationPlayedMs: 185000,
            deviceId: 'device-test',
            deviceType: 'windows',
          ),
        );

    // Al eliminar la playlist, deben eliminarse automáticamente sus filas en PlaylistTracks.
    await (db.delete(db.playlists)..where((p) => p.id.equals(playlistId))).go();
    final remainingEntries = await db.select(db.playlistTracks).get();
    expect(remainingEntries, isEmpty);

    // La canción y su historial siguen existiendo intactos.
    final events = await db.select(db.playbackEvents).get();
    expect(events, hasLength(1));
  });
}
