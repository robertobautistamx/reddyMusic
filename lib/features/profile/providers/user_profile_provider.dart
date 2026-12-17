import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_provider.dart';
import '../models/user_profile.dart';
import '../services/profile_media_service.dart';

const String _kUserProfileSettingKey = 'user_profile_v1';

class UserProfileNotifier extends AsyncNotifier<UserProfile> {
  @override
  Future<UserProfile> build() async {
    final settingsDao = ref.watch(settingsDaoProvider);
    final raw = await settingsDao.getValue(_kUserProfileSettingKey);
    if (raw == null || raw.isEmpty) {
      return UserProfile.empty;
    }
    return UserProfile.fromJsonString(raw);
  }

  UserProfile get current => state.asData?.value ?? UserProfile.empty;

  Future<void> _persist(UserProfile next) async {
    state = AsyncData(next);
    await ref
        .read(settingsDaoProvider)
        .setValue(_kUserProfileSettingKey, next.toJsonString());
  }

  Future<void> setName(String name) async {
    final cleaned = name.trim();
    final clamped = cleaned.length > UserProfile.maxNameLength
        ? cleaned.substring(0, UserProfile.maxNameLength)
        : cleaned;
    await _persist(current.copyWith(name: clamped));
  }

  Future<void> saveAvatarFromBytes(
    Uint8List rawBytes, {
    double alignmentX = 0.0,
    double alignmentY = 0.0,
    double zoom = 1.0,
  }) async {
    final saved = await ProfileMediaService.saveAvatarBytes(
      rawBytes,
      previousPath: current.avatarPath,
      alignmentX: alignmentX,
      alignmentY: alignmentY,
      zoom: zoom,
    );
    await _persist(current.copyWith(avatarPath: saved));
  }

  Future<void> saveBannerFromBytes(
    Uint8List rawBytes, {
    double alignmentX = 0.0,
    double alignmentY = 0.0,
    double zoom = 1.0,
  }) async {
    final saved = await ProfileMediaService.saveBannerBytes(
      rawBytes,
      previousPath: current.bannerPath,
      alignmentX: alignmentX,
      alignmentY: alignmentY,
      zoom: zoom,
    );
    await _persist(current.copyWith(bannerPath: saved));
  }

  Future<bool> pickAndUpdateAvatar() async {
    final saved = await ProfileMediaService.pickAndSaveAvatar(
      previousPath: current.avatarPath,
    );
    if (saved == null) return false;
    await _persist(current.copyWith(avatarPath: saved));
    return true;
  }

  Future<void> removeAvatar() async {
    await ProfileMediaService.deleteManagedFile(current.avatarPath);
    await _persist(current.copyWith(clearAvatar: true));
  }

  Future<bool> pickAndUpdateBanner() async {
    final saved = await ProfileMediaService.pickAndSaveBanner(
      previousPath: current.bannerPath,
    );
    if (saved == null) return false;
    await _persist(current.copyWith(bannerPath: saved));
    return true;
  }

  Future<void> removeBanner() async {
    await ProfileMediaService.deleteManagedFile(current.bannerPath);
    await _persist(current.copyWith(clearBanner: true));
  }
}

final userProfileProvider =
    AsyncNotifierProvider<UserProfileNotifier, UserProfile>(
      UserProfileNotifier.new,
    );

final activeUserProfileProvider = Provider<UserProfile>((ref) {
  return ref.watch(userProfileProvider).asData?.value ?? UserProfile.empty;
});
