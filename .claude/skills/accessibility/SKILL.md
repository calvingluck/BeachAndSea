---
name: accessibility
description: Accessibility work on Beach and Sea (VoiceOver, spoken text, color, text size, widgets). Use when making or reviewing any accessibility, spoken-output, contrast or Dynamic Type change, or when planning the next accessibility step. Holds the process the user expects and the lessons learned so far.
---

# Accessibility on Beach and Sea: process and lessons learned

Follow this to move fast without redoing past work. The user's checklist is "Beach and Sea Accessibility and Android Porting Checklist.md" in iCloud Drive/llm; CLAUDE.md has the decisions already approved.

## Process the user expects

1. **Show before coding.** For any spoken text or visible change, show exact samples or rendered mockups and get approval first. Number the open questions (A, B, C…) and give a recommendation.
2. **Render, don't describe.** Mock up with real SF Symbols and real layouts:
   - Mockup views go in `Packages/TideKit/Tests/TideUITests/` (e.g. `PagingMockups.swift`), never in the app.
   - **Text size must be rendered on the iOS simulator.** macOS has no Dynamic Type: Mac renders ignore `.dynamicTypeSize` and look identical at every size. Run:
     `TEST_RUNNER_RENDER_DIR=<dir> xcodebuild test -scheme TideKit-Package -destination 'platform=iOS Simulator,name=iPhone 17' -derivedDataPath <scratch>/dd-ios -only-testing:TideUITests`
     (`RenderTests.render` writes PNGs with `uiImage` on iOS and `nsImage` on macOS.)
   - Quick one-off mockups without Dynamic Type: a SwiftUI script with `ImageRenderer`, run by `swift file.swift`, wrapped in `MainActor.assumeIsolated { … }`.
   - Compose several renders into one labeled sheet with Pillow (scratchpad venv) so the user can compare on a phone.
3. **Look at every render yourself before sending.** Fix cut-off text ("…"), overlaps and broken words first; say plainly what still doesn't work.
4. **Send with `SendUserFile`** (the user often follows from the iPhone) and **copy every image shown into `images/`** as `YYYY-MM-DD_<description>.png`.
5. **Test at four text sizes:** Default (`.large`), Largest standard (`.xxxLarge`), Accessibility 2, Accessibility 5. Also Bold Text, Increase Contrast, a red Color Filter, and tinted Home Screens on a device.
6. After building: `swift test` (spoken text is checked word for word in `SpeechTests`), renders, and iOS/macOS/tvOS builds.

## Lessons: spoken text and VoiceOver

- **One wording, in TideKit `Speech`.** VoiceOver, read-aloud, Siri, CarPlay and later Android all use it, so wording is fixed once and tested.
- **Safety first:** warnings and bar, then seas, wind, tide, data age. **Read every alert**, including app-only ones, never "and N more" (user's rule, for drivers and VoiceOver users).
- **No acronyms when spoken** ("wave period divided by wave height"); units in words, said once in a range ("rose from 4.6 to 6.2 feet").
- **Formatted times contain U+202F** (narrow no-break space) before AM/PM; normalize to a plain space so tests and Android match.
- **Each widget is one VoiceOver stop** (`accessibilityElement(children: .ignore)` + label). Charts get `accessibilityChartDescriptor` for Audio Graphs (`AXNumericDataAxisDescriptor(… gridlinePositions:)`, not `gridlines:`).
- **Headings:** wrap app sections in `HeadedBox` (title gets `.isHeader`; spoken override for symbol titles like "DPD÷WVHT").
- **Old data** (3 h+) is said in words and announced once with `AccessibilityNotification.Announcement`.

## Lessons: color

- **Never color alone.** Pair color with shape and words: ▲/▼ for high/low tide, severity shapes, "−2 ft" label, line markers (○, ▲) and patterns (dotted, dashed).
- **Severity shapes the user chose:** red octagon = warning, orange triangle = advisory, **blue square "i"** = watch/statement (a circle was too close to the octagon without color).
- **Red color filters wipe out fills.** Give every shape a dark outline and a white glyph (`symbolRenderingMode(.palette)` + outline symbol overlay). Simulate a red filter by converting to luminance and tinting red.
- Mark meaningful marks `widgetAccentable()` for tinted/clear Home Screens and StandBy; darker grey text and deeper teal in light mode for sunlight.

## Lessons: text size and widgets

- **Widgets can't fit Accessibility 3–5.** Even one word overflows a small widget. Cap widget text with `.dynamicTypeSize(...limit)`: small at **Largest standard**, medium/large at **Accessibility 2**. The app, VoiceOver and read-aloud have no cap.
- **Find ceilings by rendering trials** at several sizes; first guesses were too high.
- **Tap-to-page** (interactive widget button, iOS 17+) instead of silently dropping content: page number "1/5" alone in the bottom-right corner (no dots, no "More"), and content uses the space beside it. Page 1 is always the normal widget, warnings first.
- **Very large text layouts:** mixed case (narrower than capitals); small widget stacks the shape on its own line and the words below; medium fits two warnings per page, letting the second wrap beside the page number.
- **Warning times at very large text:** none if already in effect; start time if later today; start day if another day.
- **Let long names wrap** (`lineLimit(2)` + `fixedSize(horizontal: false, vertical: true)`) instead of truncating; avoid `minimumScaleFactor` below standard sizes.
- `ViewThatFits` silently drops content; pair it with paging so nothing is lost.

## Lessons from building tap-to-page (step 4)

- **Where layouts actually break** (rendered every size on the iPhone simulator): small and medium Beach from Largest standard, large from XXL. The very-large-text pages start there, not at Accessibility 3.
- **Plan pages from the setting, draw at the ceiling:** read `@Environment(\.dynamicTypeSize)` in the widget view *before* applying `.dynamicTypeSize(...ceiling)` to its content; the planner (`WidgetPlan`) uses the real setting.
- **`ViewThatFits` only checks the axis you give it.** A row that "drops the page number below" fits horizontally but pushes the number off the bottom; rows should wrap *beside* the number, and drop below only on pages with spare room (`mayDropBelow`). A `Text` with `lineLimit` truncates and still "fits", so to detect overflow test it with `.fixedSize(horizontal: true, vertical: false)`.
- **Single long words can't wrap** ("RESTRICTED"); give them room rather than shrinking.
- **At 100% text, shrink before paging (user's rule); page only above 100%.** `FitOrShrink` tries the layout, then the same layout scaled to 94/88/82% (`ScaledLayout` + `scaleEffect`), then the paged fallback. Smaller Dynamic Type sizes don't work for this: caption styles bottom out near 11 pt, so `.dynamicTypeSize(.xSmall)` barely shrinks anything.
- **`ViewThatFits` judges text by its one-line width**, so it rejected layouts that fit fine. `FirstFitting` (a `Layout`) measures each option at the widget's real size instead.
- **Mac renders can't judge fit.** Mac fonts measured 136 pt wide where the iPhone measured 143 pt: always check fit on the iOS simulator, and add a throwaway measuring test when an option is unexpectedly rejected.
- **Medium page 1 uses short names** ("Sneaker Waves until Sat 15:02") so two warnings fit; full names wrap on the overflow pages.
- **Interactive widget intents belong in the widget target**, not the Swift package; the package's views take a `WidgetPager` whose button closure the widget supplies (`Button(intent: NextPageIntent(…))`). App previews use `.first` (number only); the Apple TV Top Shelf uses `.disabled` because it can't be tapped.
- **Pages reset to page 1 after 10 minutes** (`SharedStore.pageResetAfter`), so warnings are what people see first; later timeline entries compute their page from the entry date.
- **Render-test pattern:** loop each page index with a static `WidgetPager(page: i)` at L, XL, Largest standard and AX5, compose a sheet per widget, and look at every page before sending.

## Lessons from checking the app (step 4)

- **Run the real app on the simulator with test data:** the Debug-only launch options `-seedLocation <lat> <lon> <name>` (adds and opens a location on a fresh install) and `-scrollTo <0…1>` (opens the page that far down) give screenshots of every section. Set sizes with `xcrun simctl ui <dev> content_size accessibility-extra-extra-extra-large` and Bold Text with `simctl spawn <dev> defaults write com.apple.Accessibility EnhancedTextLegibilityEnabled -bool true`; reset both afterward. Foreground `sleep` is blocked: wait with `end=$((SECONDS+5)); until [ $SECONDS -ge $end ]; do :; done`.
- **Name beside a time squeezes both** at accessibility sizes ("Advi-sory"): make them one run of text (`Text("\(Text(a)) \(Text(b))")`) so the time wraps after the name.
- **Label/value grids:** stack label above value when `dynamicTypeSize.isAccessibilitySize`.
- **Rounded text fields shrink long placeholders to fit:** put the name above the field and only a short example inside.
- **Multi-line `Link` text centers itself:** use `Link(destination:) { Text(v).multilineTextAlignment(.leading) }`; the modifier on the outside does nothing.
- **Widget previews in the app** use the device's real widget sizes (`WidgetMetrics`), or they spill off an iPhone SE.


## Lessons: Apple TV VoiceOver

- **VoiceOver on tvOS only stops on focusable views.** A focusable block (`.tvFocusable()`) must also be `.accessibilityElement(children: .combine)`, or it reads only one line of the block.
- **Text that isn't focusable is read late or skipped:** section headings, a "not shown on widget" note beside a title, a "PRECAUTIONARY/PREPAREDNESS ACTIONS" label above paragraphs. Make headings focusable, and put small labels inside the block they describe.
- **Widgets ignore an enlarged hit area** (`.padding().contentShape().padding(-n)`): only the button's own frame takes taps.
- **Floating controls on Apple TV need focus moved to them.** When read-aloud starts, focus stays on the page, so the remote's centre button and Play/Pause act on page blocks. Give the Pause button `@FocusState` + `.defaultFocus`, put `.focusSection()` and `.onPlayPauseCommand` on the controls, and also answer `MPRemoteCommandCenter` (speech playback makes the app "Now Playing"). Debounce toggles: one press can arrive twice.
- **Test tvOS state without a remote:** a Debug launch option that calls the action after a delay (`-pauseAfter 6`) separates "the action is broken" from "the button press never reaches it".

## Lessons at the end of the task list (steps 1–6 and read aloud, sessions 5–6)

- **Ask open questions one at a time**, each with a recommendation; the user answers fastest that way and often adds a refinement (e.g. "swimming impossible", not "fails").
- **Status words only when there's a danger.** A word that shows every day (cold northern seas) becomes a note instead.
- **Spoken text has its own approval loop:** show exact sentences, then pin them in `SpeechTests` word for word.
- **Page order is an accessibility decision:** read aloud goes top to bottom and people stop early, so everyday safety information comes first and technical detail last.
- **Read aloud** (`AVSpeechSynthesizer`): use `prefersAssistiveTechnologySettings` (the Spoken Content voice), share the page's own paragraph text (`PageText`, `BoatText`) so speech and screen never drift, hide it while VoiceOver runs, and scroll with `ScrollViewReader.scrollTo(part, anchor: UnitPoint(y: progress))` so long parts move along sentence by sentence.
- **Abbreviations:** speech engines misread units stuck to numbers ("20NM" → nanometers). Spell them out for listening only (`Speech.spokenAbbreviations`); NOAA's text stays verbatim on screen.
- **Document decisions where users read them:** the README (also the website) carries every final table, including the accessibility decisions.
