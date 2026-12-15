---
name: flutter-performance
description: >-
  Audits and optimizes Flutter runtime performance for Reddy Music (Riverpod
  rebuild isolation, 60/120 fps scroll, GPU compositing, image memory, SQLite
  Drift queries, and background isolates). Use this skill when profiling,
  fixing jank, reducing memory/battery usage, or optimizing lists, animations,
  and database access.
---

# Flutter Performance Audit & Optimization — Reddy Music

Follow this checklist when auditing or optimizing screens, providers, audio streams, animations, or SQLite queries.

## 1. Rebuild Isolation (Riverpod & Scroll Listeners)

1. **Never watch high-frequency streams broadly**: Keep playback position updates isolated to `playerPositionProvider` inside leaf progress/lyrics widgets. Never watch `playerPositionProvider` in screens or list tiles.
2. **Granular `.select()` in lists**: Every item tile (e.g., `TrackListTile`, grid cards) must select a per-item boolean (`s.currentTrack?.id == track.id`), never a global ID or global `isPlaying` that rebuilds all visible rows on track change.
3. **No `setState` on scroll/page listeners**: Drive `PageView` and scroll-linked transforms with `AnimatedBuilder(animation: controller, child: staticChild, ...)` and use `ValueNotifier` + `ValueListenableBuilder` for settled-page captions. Always guard `controller.positions.length == 1 && controller.position.hasContentDimensions`.
4. **Isolate multi-section screens**: In screens like `HomeScreen`, wrap each section in its own `ConsumerWidget` so hidden sections never subscribe to streams and unrelated updates do not rebuild the whole page.
5. **Conditional root watches**: Guard `currentTrackPaletteProvider` in `ReddyMusicApp` behind `prefs.useDynamicCoverColors` so the root `MaterialApp` does not rebuild when dynamic cover colors are disabled.

## 2. GPU Compositing, Animations & Image Memory

1. **Avoid unnecessary `Opacity` (`saveLayer`)**: Skip wrapping settled/opaque children (`opacity >= 0.995` or `delta.abs() < 0.002`) in `Opacity`. Prefer `FadeTransition` when animating opacity.
2. **No idle `BackdropFilter`**: When `reduceMotion` / battery-saver mode is active, omit `BackdropFilter` entirely instead of passing `sigma: 0`.
3. **Isolate expensive repaints**: Wrap static blurred backgrounds, spinning artwork, custom visualizers, and complex list tiles in `RepaintBoundary`.
4. **Zero per-frame allocations in `CustomPainter`**: Hoist `Paint` objects outside `for` loops and cache repeated trig values (`cos`/`sin`) inside `paint()`.
5. **Bounded image decoding**: Always decode local covers with `cacheWidth` sized to `size * devicePixelRatioOf(context)` and `gaplessPlayback: true`. Keep `PaintingBinding.instance.imageCache` bounded (`maximumSize` / `maximumSizeBytes`).
6. **Cap list entrance animations**: Restrict cascade/entrance animations (`ScrollEffectItemWrapper`) to initial visible items (`index < 16`) so scrolling 10,000+ tracks stays at 60/120 fps.

## 3. SQLite (Drift), Providers & UI Thread I/O

1. **Provider lifecycle**: Use `.autoDispose` on `.family` and screen-scoped `StreamProvider`s (`albumTracksProvider`, `artistTracksProvider`, `genreTracksProvider`, `folderTracksProvider`, `trackFavoriteStatusProvider`) to prevent unbounded watcher retention and SQLite re-query storms.
2. **SQLite tuning**: Keep `PRAGMA journal_mode = WAL`, `synchronous = NORMAL`, `temp_store = MEMORY`, `cache_size`, and composite indexes for frequent `is_missing` / `is_favorite` / `play_count` / `added_at` / `playback_events(track_id, played_at)` queries.
3. **Batch writes**: Always wrap bulk upserts/relinks in Drift `batch(...)` transactions.
4. **No synchronous I/O on UI thread**: Never call `existsSync`, `readAsBytesSync`, or `listSync` inside `build()`, callbacks, or precache helpers; use async `File` APIs or `Isolate` / `compute` for heavy scanning and search ranking.

## 4. Verification Steps

1. Search for regressions across `lib/`:
   ```bash
   rg -n "existsSync|readAsBytesSync|BackdropFilter|shrinkWrap:\s*true" lib/
   ```
2. Format, statically analyze, and run the test suite:
   ```bash
   dart format lib test
   flutter analyze
   flutter test
   ```
