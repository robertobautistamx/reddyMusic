---
name: flutter-security-audit
description: >-
  Audits and hardens security for Reddy Music (safe ZIP/JSON/M3U8 import
  validation, path traversal prevention, parameterized SQLite queries, Android
  manifest least-privilege permissions, and secure release builds). Use this
  skill when reviewing or modifying backup import/export, file parsing, custom
  SQL queries, Android/Windows platform config, or release hardening.
---

# Flutter Security Audit & Hardening — Reddy Music

Use this workflow when reviewing or modifying file I/O, backups, theme/lyrics/playlist imports, SQLite DAOs, permissions, or release configurations.

## 1. Untrusted Local File & Archive Imports

1. **ZIP Slip / Path Traversal (`lib/features/backup/services/backup_service.dart`)**:
   - Before reading or extracting any archive entry, normalize its path and reject entries containing `..`, absolute paths, or drive prefixes.
   - Verify canonical resolved target paths stay strictly inside the intended destination directory (`p.isWithin(destDir, targetPath)`).
   - Enforce reasonable entry-count and decompressed-size limits to defend against ZIP bombs / OOM crashes.
2. **JSON & Text Imports (themes, backups, `.lrc`, `.m3u8`)**:
   - Check file size before `readAsString()` / `readAsBytes()`.
   - Validate schema types, numeric ranges (e.g., color ARGB ints, blur sigma, font scale, timestamps), and fallback cleanly on malformed input without crashing or corrupting SQLite state.
   - Never resolve external/arbitrary file paths from imported `.m3u8` or JSON into write operations; treat imported paths strictly as read-only lookup hints.

## 2. SQLite / Drift Injection & Data Integrity

1. **Parameterized queries only**: Inspect every `customSelect`, `customStatement`, and `customUpdate` in `lib/core/database/`. User input (search queries, folder/artist/album/genre names, playlist names) must always be passed via `Variable.withString(...)` / Drift expressions — never string-interpolated into SQL.
2. **Foreign keys & transactions**: Keep `PRAGMA foreign_keys = ON` active in `AppDatabase.migration.beforeOpen` and execute multi-table import/restore writes inside atomic `transaction(...)` blocks.

## 3. Android & Platform Hardening

1. **Manifest review (`android/app/src/main/AndroidManifest.xml`)**:
   - Enforce least privilege: request only `READ_MEDIA_AUDIO` (API 33+), `READ_EXTERNAL_STORAGE` (`maxSdkVersion="32"`), and required foreground media playback permissions. Never add `RECORD_AUDIO`, `INTERNET`, or `MANAGE_EXTERNAL_STORAGE` unless explicitly required and justified.
   - Audit every `android:exported="true"` component (`MainActivity`, `ReddyMusicWidgetProvider`, `AudioService`, `MediaButtonReceiver`) and confirm intent actions cannot trigger unintended privileged behavior.
   - Explicitly set `android:allowBackup="false"` (or scoped backup rules) and `android:usesCleartextTraffic="false"` when network access is absent/unneeded.
2. **No hardcoded secrets or sensitive logs**:
   - Ensure no API keys, signing passwords, or private tokens exist in `lib/`, `android/`, or `pubspec.yaml`.
   - Never log raw user file paths or personal history in release builds (`kDebugMode` / `debugPrint` only where strictly necessary).

## 4. Release Build & Dependency Hygiene

1. **Obfuscation & shrinking**: Verify Android release builds in `android/app/build.gradle*` enable R8 shrinking (`isMinifyEnabled = true`, `isShrinkResources = true`) and keep ProGuard rules for `audio_service` / `just_audio` / Drift native libraries.
2. **Dependency audit**: Review `pubspec.yaml` and `pubspec.lock` for unmaintained or overly permissive plugins.

## 5. Verification Steps

1. Scan for unsafe SQL interpolation, secret patterns, or overly broad permissions:
   ```bash
   rg -n "customSelect|customStatement|customUpdate" lib/core/database/
   rg -n "android:exported|uses-permission|allowBackup|usesCleartextTraffic" android/app/src/main/AndroidManifest.xml
   ```
2. Run static analysis and tests (including `test/backup_test.dart` and `test/database_test.dart`):
   ```bash
   flutter analyze
   flutter test
   ```
