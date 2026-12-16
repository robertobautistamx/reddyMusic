import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../services/backup_service.dart';

final backupServiceProvider = Provider<BackupService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return BackupService(database: db);
});

final missingTracksStreamProvider = StreamProvider<List<Track>>((ref) {
  final dao = ref.watch(tracksDaoProvider);
  return dao.watchMissingTracks();
});
