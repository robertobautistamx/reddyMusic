---
name: flutter-ui-design
description: >-
  Audits, designs, and polishes Flutter UI/UX for Reddy Music (Material 3,
  AMOLED/dynamic cover themes, WCAG contrast, responsive layouts, accessibility,
  and motion ergonomics). Use this skill when creating or restyling screens,
  fixing overflows, refining themes, or reviewing visual quality.
---

# Flutter UI & UX Design — Reddy Music

Use this workflow when designing, restyling, or reviewing any screen or widget in `lib/features/` or `lib/shared/`.

## 1. Visual System & Dynamic Color Integrity

1. **Theme tokens first**: Always read colors from `Theme.of(context).colorScheme` and `ReddyColorTokens.of(context)` (`lib/core/theme/app_theme.dart`). Never hardcode raw light/dark hex colors that break across the 15 theme presets (including pure `#000000` AMOLED).
2. **WCAG contrast on dynamic artwork**: Whenever text or icons sit over album-derived colors (`CoverPalette`), enforce >= 4.5:1 contrast using `CoverPalette.bestOnColor(...)` and `CoverPalette.ensureReadableAccent(...)` (`lib/core/theme/cover_palette_service.dart`).
3. **Clear visual hierarchy & iconography**:
   - Limit each card/tile to 1–2 focal elements (artwork + title/subtitle + primary action).
   - Use crisp Material rounded/outlined vector icons (`Icons.*_rounded` / `Icons.*_outlined`) exclusively; never use emojis or raw Unicode pictographs in UI copy or controls.
   - Use `FontFeature.tabularFigures()` for durations, track counts, and timers so digits never jitter.
   - Always cap text with `maxLines` and `overflow: TextOverflow.ellipsis` inside `Row` / `Expanded` / `Flexible`.

## 2. Responsive Layout & Overflow Prevention

1. **Compact mobile baseline (`360×680`)**: Wrap variable-width text or chip rows in `Expanded`, `Flexible`, `Wrap`, or horizontal `SingleChildScrollView`. Never place unbounded `Text` or `Row` children inside another `Row` without flex constraints.
2. **Large text accessibility (`textScaler` 1.2x–1.5x)**: Avoid fixed `height` containers around multi-line text; use `minHeight` / `Padding` or scale container height cleanly so labels never clip.
3. **Desktop / tablet ergonomics**: Constrain full-width forms, player stages, and detail views with `ConstrainedBox(maxWidth: ...)` and preserve keyboard/pointer usability alongside touch gestures.

## 3. Accessibility & Motion Ergonomics

1. **Touch targets**: Interactive buttons must maintain at least `48×48 dp` hit area (use `IconButton`, `InkWell` with adequate padding, or `MaterialTapTargetSize.padded`).
2. **Tooltips & semantics**: Every icon-only button requires a clear Spanish/localized `tooltip` (using `appStringsProvider` where localized).
3. **Reduced motion**: Always respect both `MediaQuery.disableAnimationsOf(context)` and `activePersonalizationProvider.reduceHeavyEffects` — disable blur, heavy shadows, and non-essential motion when active.
4. **Honest controls only**: Never add decorative or simulated sliders/buttons for unsupported platform features (see `TASKS.md`).

## 4. Verification Checklist

1. Check all edited widgets for missing `Expanded`/`Flexible` inside `Row`, hardcoded colors, and missing `tooltip` on icon buttons.
2. Run widget tests covering compact viewport (`360×680`) and `1.2x` text scale:
   ```bash
   flutter analyze
   flutter test
   ```
3. Format touched files with `dart format lib test`.
