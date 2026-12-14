# Skip (Fuse) trial: Components.swift on Android

December 13, 2026. Skip 1.9.26, Swift SDK for Android 6.4.3, Android 16 emulator (API 36, Pixel 8 profile).

The app shows every view in `Packages/TideKit/Sources/TideUI/Components.swift` with the widget previews'
sample data (`StationSnapshot.preview`). TideKit is used unchanged, as a local package. `Components.swift`,
`Format.swift` and `Visuals.swift` are copies; every change is marked "Skip trial" or `#if os(Android)`.

## Result

All 12 views run on Android, in light and dark mode. Colors, the ROUGH badge, tide rows, minus-tide line,
run-up line, stats and alert text carry over. `Format.swift` (times, feet, spans) needed no change.

## What had to change (8 changes)

| # | Problem on Android | Change |
|---|---|---|
| 1 | `private` `@Environment` property can't be bridged | made it internal |
| 2 | `@Entry` macro missing | long-form `EnvironmentKey` (works on both) |
| 3 | `UIColor`/`NSColor` dynamic colors (Contrast) | light/dark color sets in `Module.xcassets`, `Color(name, bundle: .module)` on Android |
| 4 | Two-color (palette) SF Symbols | alert shapes drawn with SwiftUI shapes (`DrawnSeverityBadge`: octagon, triangle, square) |
| 5 | Unknown SF Symbols draw as a black ⚠ (arrow.down, octagon, square, triangle, info.square.fill, exclamationmark.octagon.fill, diamond.fill, dot.radiowaves.up.forward) | `Symbol(name)`: characters (↑ ↓ ◆ ((·))) or drawn shapes on Android; SF Symbols aren't licensed for Android anyway |
| 6 | `monospacedDigit()` missing | `tabularDigits()`: no-op on Android (Roboto digits are already tabular) |
| 7 | `Text + Text` missing | alert line: title and details stacked in a VStack (two lines instead of one wrapping paragraph) |
| 8 | `Text(Image)` missing | buoy label: the one-line form |

Test screen only: `ForEach` ids must be unique across a whole `List` (Compose keys); iOS tolerated duplicates, Android crashed.

## Differences still visible

- Dates: Android's Foundation formats "Fri, 22 Jan" where iOS says "Fri, Jan 22" (same en-US locale).
- The alert line takes two lines on Android (change 7).
- The buoy icon is the text "((·))"; a drawn icon or a Material icon would look better.

## Build notes

- Order that works: `rm -rf .build && skip android build`, then `gradle assembleDebug` in `Android/`.
  Mixing `swift build` (Mac) between them broke the Gradle step (generated `Package.swift` missing).
- The shell's open-file limit (1024) can break a cold Gradle build: `gradle --stop` and rerun.
- iPhone simulator: `xcodebuild -workspace Project.xcworkspace -scheme "SkipTrial App" SKIP_ACTION=none ...`;
  launch options `-from N` (start at section N) and `-dark`.

## Tide chart, option A (SwiftUI paths), December 13, 2026

`PathTideChart.swift` draws TideUI's Beach tide chart with SwiftUI `Path`s (SkipUI in native mode has
`Path` and shapes, but no `Canvas` or Charts): 24 h back and ahead, curve and gradient area, dashed −2 ft line
(labeled), now line and dot, ▲ highs and ▼ lows, the run-up index (solid measured, dashed forecast, ◆, right-hand
scale), "N ft" scale in teal, times every 6 hours, "interpolated from hi/lo". The numbers are in
`TideChartModel`, apart from the drawing. Same code on iPhone and Android; the iPhone screen also shows the real
Swift Charts medium widget (`TideUI.MediumTideView`, Apple only) for comparison.

Accessibility: SkipUI has accessibilityLabel/Value/Hint/Hidden only. Missing on Android:
`accessibilityElement(children:)`, `accessibilityChildren`, input labels (Voice Control), custom actions,
rotors, traits and chart descriptors. Workaround for the chart: the drawing is `accessibilityHidden(true)` and
the frame carries `accessibilityLabel(Text(verbatim: Speech().tideChart(d)))`; `uiautomator dump` shows one
node with the approved summary. A `String` label needs `isEnabled:` in SkipUI; `Text(verbatim:)` works on both.

Found on Android: the ROUGH badge's icon (Label systemImage) is announced as "exclamationmark.triangle.fill"
(needs hiding); time labels read "12 a" instead of "12a".

## Sea charts and live data, December 13, 2026

`PathSeaChart.swift` ports TideUI's SeaChart (medium and up) to SwiftUI paths: measured lines (solid, area under
the main one), forecasts as dashed steps (Swift Charts' `.stepEnd`), shape markers every 6 hours (○ ▲ ▼ as
characters), the right-hand scale (periods, pressure), wind arrows (a rotated ↑), chance-of-rain bars with the
peak labeled, past rain strip, fog bands. `SeaChartModel` holds the numbers. `LiveCharts.swift` loads Southbeach
with TideKit's own `SnapshotLoader().refresh` and draws the tide chart and the three Sea charts: on Android the
whole NOAA refresh worked (about 9.7 s, no errors). On Apple it also shows `TideUI.MediumSeaView` for comparison
(launch option `-appleOnly` shows only those). TalkBack: each chart is one stop with `Speech().graph(...)`,
the approved summary.

Differences from the iOS charts: time labels on the clock (12a, 12p) where iOS counts 12 hours from the start
(07, 19); fewer scale numbers (2–3 instead of 3–4).

## Right now on Android, December 13, 2026

`RightNowView.swift` copies the app's "Right now" box (`AlertTitles` + `RightNowRows` from
`Sea/StationSections.swift`, plus `alertTitle`, which lives in the app, not TideKit) and runs it on live data.
Changes for SkipUI: the alert name and time are two texts (no Text interpolation of Texts); on Android the
sea-temperature and tide values are HStacks of texts (no `Text + Text`; Apple keeps the concatenation, which
wraps); no accessibility-size layout (needs `dynamicTypeSize`); the SafetyNote text inline.

Icons: SkipUI maps only some SF Symbols to Material icons; `water.waves`, `thermometer.medium` and `wind` drew as
a black ⚠, which is misleading in a safety app. They're now Google Material Symbols (Outlined; Apache 2.0, see
`Resources/Module.xcassets/MATERIAL_SYMBOLS_LICENSE.txt`) as template SVG image sets (`Material.waves`,
`.thermostat`, `.air`, `.check_circle`), mapped in `Symbol` on Android only. Custom `.symbolset`s for
`Image(systemName:)` are looked up only in the main bundle, so image sets with `bundle: .module` are used instead.

TalkBack (uiautomator): one stop per alert, the bar and each line, with the approved sentences
("Seas rough: waves 7.9 feet every 11 seconds.", "Sea temperature 57 degrees, cold shock: …"). Pattern: hide the
drawn row inside a wrapper and put the label on the wrapper (a label on the hidden view itself is dropped).
