import 'dart:convert';

class UserProfile {
  const UserProfile({this.name = '', this.avatarPath, this.bannerPath});

  static const UserProfile empty = UserProfile();
  static const int maxNameLength = 32;

  final String name;
  final String? avatarPath;
  final String? bannerPath;

  String get trimmedName => name.trim();
  bool get hasName => trimmedName.isNotEmpty;
  bool get hasAvatar => avatarPath != null && avatarPath!.trim().isNotEmpty;
  bool get hasBanner => bannerPath != null && bannerPath!.trim().isNotEmpty;

  String get initials {
    final cleaned = trimmedName;
    if (cleaned.isEmpty) return 'R';
    final parts = cleaned
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'R';
    if (parts.length == 1) {
      return String.fromCharCodes(parts.first.runes.take(2)).toUpperCase();
    }
    return '${String.fromCharCode(parts.first.runes.first)}${String.fromCharCode(parts.last.runes.first)}'
        .toUpperCase();
  }

  UserProfile copyWith({
    String? name,
    String? avatarPath,
    bool clearAvatar = false,
    String? bannerPath,
    bool clearBanner = false,
  }) {
    return UserProfile(
      name: name ?? this.name,
      avatarPath: clearAvatar ? null : (avatarPath ?? this.avatarPath),
      bannerPath: clearBanner ? null : (bannerPath ?? this.bannerPath),
    );
  }

  Map<String, dynamic> toJson() => {
    'name': trimmedName,
    'avatarPath': avatarPath,
    'bannerPath': bannerPath,
  };

  String toJsonString() => jsonEncode(toJson());

  factory UserProfile.fromJsonString(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return UserProfile.empty;
      final rawName = decoded['name'] is String
          ? (decoded['name'] as String)
          : '';
      final clampedName = rawName.trim().length > maxNameLength
          ? rawName.trim().substring(0, maxNameLength)
          : rawName.trim();
      final avatar = decoded['avatarPath'] is String
          ? (decoded['avatarPath'] as String).trim()
          : '';
      final banner = decoded['bannerPath'] is String
          ? (decoded['bannerPath'] as String).trim()
          : '';
      return UserProfile(
        name: clampedName,
        avatarPath: avatar.isEmpty ? null : avatar,
        bannerPath: banner.isEmpty ? null : banner,
      );
    } catch (_) {
      return UserProfile.empty;
    }
  }
}
