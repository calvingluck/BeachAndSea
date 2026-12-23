# Tester feedback: to-do list

Started December 22, 2026, from TestFlight tester feedback. Items 1, 2 and 4 to 7 go into 1.1, item 3 into 1.0.1; all after 1.0: no new uploads before
1.0 (builds 6/5/7 are final). Per the project rule, **show mockups and spoken-text samples and get approval
before coding any visible or spoken change.** Questions A–H were answered on December 22, 2026 (listed at the end).

## 1. "Right now": a ">" on every row that opens a detail screen

Today `RightNowRows` (`Sea/StationSections.swift`) shows the alert names (`AlertTitles`), then Seas, Sea
temperature, Tide and Wind, with no way to go deeper.

- [ ] Add a trailing chevron ">" to every row and make the whole row tappable. Each row opens its own screen.
  The detail screen lists what it covers first and ends with **a detailed explanation at the bottom**.
- [ ] **Alert rows** (e.g. "Gale Warning"): open that alert's full contents, the same text as its block in
  Active alerts (NWS text verbatim), plus the "Notifications on for this location" line. Explanation at the
  bottom: what the alert type means and where it sits in the warning order (README › Beach-safety warnings).
  Two alerts with one headline (Hazardous Seas Warning + Small Craft Advisory) each get their own row and screen.
- [ ] **Bar restricted or closed:** the bar report, the same as in Active alerts.
- [ ] **Seas:** wave height, dominant and average period, the DPD÷WVHT ratio and ROUGH badge, swell and wind
  waves, the Waves graph, forecast peak. Explanation: the ROUGH rule, the ratio, the sneaker-wave run-up
  index, "it measures risk to boats, not people on the beach".
- [ ] **Sea temperature:** the reading and its buoy, the 24 h graph. Explanation: the sea-temperature table
  (gasp risk, cold water, cold shock, severe cold shock) and why it's a note, not a warning.
- [ ] **Tide:** the tide chart, the next four tides, Tide Pool Planning. Explanation: MLLW, minus tides
  (≤ −2.0 ft in daylight), the tide station and how it was chosen.
- [ ] **Wind:** speed, gusts, direction, the wind station, the Wind graph, the 24 h forecast peak gust and
  the REEF / LOWER SAILS / DANGER levels for the chosen boat. Explanation: the gust rule of thumb, buoy wind
  (~4 m) vs forecast wind (10 m).
- [ ] Accessibility: each row one VoiceOver stop with its current spoken sentence plus "button" and a hint
  ("Opens details."); Voice Control names ("Seas", "Tide", "Wind", "Sea temperature", the alert name); a
  heading at the top of each detail screen; works at accessibility text sizes (chevron stays visible, value
  wraps); Apple TV focus and the remote's Select; Mac keyboard and pointer.
- [ ] Read aloud: a 🔊 button on each detail screen (decided, question C).
- [ ] README: describe the detail screens in "The app"; keep the page-order table in step.

## 2. Widget previews: new order, and "... more details and descriptions >" under each widget

Today `WidgetPreviews` (`Sea/StationDetailView.swift`) shows "Beach Widgets" large, medium, small, then
"Sea Widgets": combined large, then the topic widgets in `SeaGraph` order (waves, wind, weather) large, then
medium, then small. No extra-large preview on iPad or Mac.

- [ ] **New order:** largest to smallest, in the kind order **Beach, Sea (combined waves, wind, weather),
  Sea Weather, Sea Wind, Sea Waves**, grouped **by size** (decided, question A): all large, then all medium, then all small. Extra-large Beach and Sea lead on iPad and Mac; Beach Glance
  and Beach Value sit behind a "... more widgets >" link (decided, question B).
- [ ] **Under each widget, a link "... more details and descriptions >"** that opens a new screen:
  - the widget **pinned at the top** (doesn't scroll), the same size as in the preview;
  - **a scrolling section below** with, in this order:
    1. **Details for that widget's topic:**
       - Beach: Active alerts, the tide chart and next tides, Tide Pool Planning, the sneaker-wave run-up index;
       - Sea (combined): the Detailed Marine Forecast and Detailed Beach Forecast, the buoy readings, the Boat guide;
       - Sea Weather: the **Detailed Beach Forecast** (NWS point forecast);
       - Sea Wind: the **Detailed Marine Forecast**, the gust levels for the boat;
       - Sea Waves: the **Detailed Marine Forecast**, the DPD÷WVHT ratio, the Boat guide.
    2. **Descriptions from the website** for that widget: what each line, value, symbol and graph line
       means (README › Widgets › Beach widget / Sea widgets, Rules the app uses, the key symbols).
    3. **The introduction last, at the very bottom:** what the widget is for, how to add it to the Home
       Screen, which sizes exist. Once someone has learned it, they never scroll past it.
  - The pinned widget can take most of an iPhone screen (large is ~364 × 382 pt) and grows with larger
    text: decided, question D.
- [ ] **One source for the description text.** The app would repeat the README's widget descriptions;
  keep them in step (CLAUDE.md: "Keep README and code in sync"): either a shared text file bundled in the
  app and read by a test that compares it with the README, or app strings plus a test that each README
  sentence appears in the app. Decided (question E): one text file per widget kind.
- [ ] NOAA text stays verbatim; our descriptions say "Sea" ("Sea temperature").
- [ ] Accessibility: the link is one VoiceOver stop, "More details and descriptions for the Sea Wind widget,
  button" (sample to approve); the pinned widget keeps its existing VoiceOver summary; headings for each part
  of the scrolling section; check at 100–135% and accessibility sizes, with and without Bold Text.
- [ ] Apple TV: the Top Shelf card previews get the same link (decided, question F); no "... more widgets".
- [ ] README: update "The app" page-order table row 4 and describe the new screens.

## 3. Spell out NDBC (and other acronyms) on first use, on the website and in the app

- [ ] **Website (`README.md`):** the first "NDBC" is in "Your boat" ("The app's Boat guide adds NDBC's wave
  steepness", line ~194), before the Data sources line that spells it out (~302). Make the first use
  "the National Data Buoy Center's (NDBC) wave steepness" or similar. Check `privacy.md` and `AppStore/metadata.md`
  (no "NDBC" found today).
- [ ] **App:** in page order, the first "NDBC" a reader meets is the Boat guide ("NDBC steepness: …", and
  the link "NDBC wave steepness definitions", `Sea/BoatViews.swift`), before Buoy readings ("NDBC station
  46050", `StationSections.swift`) and About › Data sources (which already spells it out). Spell it out at
  the Boat guide's first use.
- [ ] **The new detail screens are separate pages:** spell NDBC out on the first use within each screen
  that mentions it (Seas, Wind, Sea temperature, the widget screens), not only on the main page.
- [ ] Spoken text: the Boat guide's spoken version (`BoatText`) says "NDBC steepness"; make read aloud and
  VoiceOver say "National Data Buoy Center" the first time (sample to approve), and check
  `Speech.spokenAbbreviations` for how "NDBC" is spoken elsewhere.
- [ ] Widgets: none show "NDBC" today; keep it that way.

### Other acronyms not spelled out at first use (checked December 22, 2026)

Website (`README.md`, `privacy.md`; the "For developers" part left out):

| Acronym | First use | Spelled out | Fix at first use |
|---|---|---|---|
| NOAA | line 3 (first paragraph); privacy.md line 12 | never | National Oceanic and Atmospheric Administration (NOAA) |
| NWS | line 30 ("the NWS beach and marine forecasts") | line 26 has "National Weather Service" without "(NWS)"; privacy.md the same | add "(NWS)" at line 26 |
| DPD, WVHT | line 42 (widget table: "DPD÷WVHT ratio graph") | line 79 | spell out at line 42, or say "the wave period ÷ height ratio" there |
| GFS | line 95 ("NOAA's GFS model") | never | Global Forecast System (GFS) |
| MWD | line 103 | never | mean wave direction (MWD) |
| NDBC | line 194 | line 302 | (item 3 above) |
| IMO | line 194 ("IMO following-sea band") | never | International Maritime Organization (IMO); "MSC.1/Circ.1228" is a document number, can stay |
| SNAME | line 194 | never | Society of Naval Architects and Marine Engineers (SNAME) |
| ERDDAP | line 315 | never | a product name; optional: "ERDDAP data server" |
| PacIOOS | line 315; privacy.md line 14 | never | Pacific Islands Ocean Observing System (PacIOOS) |
| hPa | line 33 | line 374 (spoken-text table) | hectopascals (hPa) |
| nm | line 158 | line 369 | nautical miles (nm) |
| kt | line 89 | "knots" at line 33, without "(kt)" | knots (kt) at line 33 |
| HT | line 89 (small Sea Waves "HT 5.2 ft") | never | say "HT = wave height" there |

Already fine: MLLW, CO-OPS, APD, WSPD, GST, WDIR, PRES (spelled at first use), RU (introduced with the run-up
index). Left alone as everyday or names: US, TV, ZIP, AM/PM, ID, iPhone SE, MIT (license), IP (address), OR
(in a place name), BD Outdoors (company), WaveWatch III, KONP and other station or zone IDs.

App (visible text in page order; spoken text already says the long forms):

- [ ] **NOAA:** first in Data sources rows ("NOAA tide predictions for …") and About's intro; never spelled
  out anywhere. Spell it out in About's intro and Data sources' first row.
- [ ] **NWS:** first in Right now's safety note ("Always check NWS alerts…") and Active alerts ("No active
  NWS alerts for …"); spelled out only in About › Data sources. Spell it out in the safety note (also on the
  About screen; wording to approve) or in the Active alerts line.
- [ ] **WVHT, DPD, SwH, SwP:** first in prose in the run-up section ("Swell (SwP × √SwH)", "Whole sea
  (DPD × √WVHT)") and the ratio heading "DPD÷WVHT ratio"; spelled out only further down in Buoy readings
  ("Wave Height (WVHT)"). Spell them out in the run-up rows and the ratio explanation's first sentence.
  The widgets themselves keep the short codes (no room); the new widget description screens (item 2) explain them.
- [ ] **NDBC, IMO, MSC:** Boat guide (item 3 above; "IMO MSC.1/Circ.1228 (2007)" link: spell out IMO).
- [ ] **GFS, ERDDAP, PacIOOS:** Data sources › Model forecasts row: spell out GFS and PacIOOS.
- [ ] **nm, kt, hPa:** visible in Right now (kt), Data sources (nm) and widgets (hPa); spelled only in
  speech. Optional: a units line in Data sources or the new description screens ("ft feet · kt knots ·
  nm nautical miles · hPa hectopascals · s seconds").
- [ ] **CSV:** "Export log (CSV)" in the run-up log: common in computing; optional "(comma-separated values)".
- [ ] **App Store text** (`AppStore/metadata.md`): "NOAA" is never spelled out. The 1.0 pages are final;
  fix it with the next version's text.
- [ ] NOAA text stays verbatim: abbreviations inside alert and forecast text (e.g. "KT", "NM" in marine
  forecasts) are NOAA's and are not changed on screen (read aloud already spells them out).


## 4. Boat wave simulator (1.1, user, December 22, 2026)

The boat-on-the-waves mockup (https://claude.ai/artifact/UrfjjJodN9UG3LgxHrJ6N6; details in
`after-release-checklist.md` and CLAUDE.md › Product decisions › Boat on the waves) goes **inside the Boat
guide (sailing yachts)**, as first planned in session 25 (user confirmed December 22, 2026, after briefly
choosing a separate section between the DPD÷WVHT ratio and the Boat guide). The page order stays as it is.

- [ ] **Placed right after the findings, before the caveat** (user, December 22, 2026): boat and Edit →
  findings (largest wave vs length, forecast peak, NDBC steepness) → **the simulator** → caveat (extended to
  cover the simulator's limits) → source links. Read aloud reads its description in that spot.
- [ ] A subheading inside the Boat guide (wording to approve; e.g. "Your boat on today's waves"); the Boat
  guide's "EXPERIMENTAL AND NOT OFFICIAL! Please share feedback." note already covers it; "not for navigation".
- [ ] SwiftUI version of the mockup (`Canvas` + `TimelineView`): the sea from the buoy's NDBC `.data_spec`
  spectrum (a new TideKit fetch, 30 min like the buoys), the chosen boat (My boat), heading, zoom, "largest
  likely wave", breaking crests (1 in 17) and Beaufort whitecaps; the mockup's layout, colors and labels.
  Keep the motion as in the mockup (user: it matches their experience at sea).
- [ ] Limits stated under it: no hull shape, speed or sails; near shore and over bars waves are shorter and
  steeper than the offshore buoy shows.
- [ ] Accessibility: a still frame with Reduce Motion (and a Pause button for everyone); a VoiceOver and
  read-aloud description of the sea and the boat's motion (**samples to approve first**: the open question
  from session 25); controls with Voice Control names; checked at large text sizes.
- [ ] Apple TV and Mac: the same section (TV: remote focus on the controls; animation performance checked).
- [ ] Performance: battery and CPU while it runs; pause it when scrolled off screen.
- [ ] Data missing (no spectrum from the buoy): fall back to the mockup's wind-sea + swell model from WVHT,
  DPD, swell and wind waves, and say so.
- [ ] Tick the boat-on-the-waves entry in `after-release-checklist.md` when it ships.

## 5. Recheck acronyms after the 1.1 reorganization (1.1, user, December 23, 2026)

1.0.1 spells out each acronym where a reader first meets it in the 1.0 page order. Items 1, 2 and 4 change that
order and add new screens, so the first use can move.

- [ ] Once the new structure and flow are final, verify that the **first occurrence of each acronym is spelled
  out**: on the main page in its new order, on every detail screen by itself (each can be opened first), in
  About, and on the website (`README.md`, `privacy.md`). Use the tables in item 3 as the checklist, plus any
  acronym that 1.1 adds.
- [ ] Check that new sentences of our own go through `Speech.ownText` (`OwnText` on screen), so read aloud and
  VoiceOver say the full names; NOAA's text stays verbatim.

## 6. Widgets: show when the tide height is old (1.1, user, December 23, 2026)

iOS sometimes doesn't reload the widgets for hours (iPhone log: 5 h 54 min and 5 h 2 min overnight, December
21-23), and the last tide height then stays on screen as if it were current. The timeline stays at 45 minutes
(4 entries): 75 minutes would cut the stale time by only about 13%, and widget memory already peaks at 28 MB of
about 30.

- [ ] When a widget hasn't been reloaded for over an hour, show the time of its tide height (e.g. "3.1 ft at
  1:45 AM") instead of a height that looks current. Mockups and VoiceOver wording to approve first.
- [ ] Measure widget memory: this may need one more timeline entry.

## 7. Slow and satellite connections, safety alerts first (1.1, user, December 23, 2026)

1.0.1 has the first two steps: NDBC's 5-day buoy files, and the open location loading first. Measured for
Southbeach, a half-hourly refresh was about 194 KB; about 64 KB expected with the small files. Alerts are about
3 KB and the bar report under 2 KB.

- [ ] **C. Show and save each piece as it arrives:** alerts first, then tide, buoys, forecasts. Today nothing
  is shown or saved until the slowest download ends.
- [ ] **D. Store two weeks of exact tides,** so the tide height works offline (today it ends after about 2 days).
  Check widget memory and snapshot size.
- [ ] **E. On carrier satellite** (`NWPath.isUltraConstrained`, iOS 26.1): refresh only the open location, skip
  the extras (10 m and 20 m winds), wait longer between retries.
- [ ] **F. Apple's satellite entitlements:** `carrier-constrained.appcategory`, and `app-optimized` only after E
  is done and tested on a real satellite connection.
- [ ] **G. Alerts-first mode in Low Data Mode** (`isConstrained`): a boat's Iridium or Inmarsat hotspot looks like
  ordinary Wi-Fi to iOS, but people can turn on Low Data Mode for that network.
- [ ] **H. "Other ways to get warnings":** NOAA Weather Radio, NAVTEX, Coast Guard broadcasts. Wording to approve;
  check which broadcasts still run (NWS proposed ending HF radiofax in June 2026).
- [ ] **I. Clear alert age:** say plainly when alerts couldn't be checked recently; "No active alerts" never comes
  from an old check. Wording (screen and spoken) to approve.

## Decisions (December 22, 2026)

- **A. Widget order: decided (user, December 22, 2026): by size.** All large widgets (Beach, Sea, Sea
  Weather, Sea Wind, Sea Waves), then all medium (Beach, Sea Weather, Sea Wind, Sea Waves; the combined Sea
  widget has no medium), then all small (same). Each size's "more details" link opens its own kind's screen
  with that size pinned.
- **B. Other widgets: decided (user, December 22, 2026).** The main list adds the **extra-large** Beach and
  Sea widgets on iPad and Mac (first row there, by size). Beach Glance (small and Lock Screen) and Beach Value
  (Lock Screen) go behind a **"... more widgets >"** link at the end of the widget previews, which opens a
  screen listing them (examples: `images/2026-12-22_widget_previews_option2_glance_value.png`).
- **Later: can tapping a widget preview add it to the Home Screen?** Checked December 22, 2026: the iOS 27.3
  SDK's WidgetKit has no API for an app to add or offer to add a widget (Android has
  `requestPinAppWidget`, so the Android version could). On Apple devices the preview could instead open a
  short "How to add this widget" sheet (touch and hold the Home Screen › Edit › Add Widget › Beach and Sea ›
  this widget's size). Recheck with each new iOS SDK.
- **C. Read aloud on the new screens: decided (user, December 22, 2026): yes.** Each detail screen (Right
  now rows, widget screens, "more widgets") gets its own 🔊 button that reads that screen top to bottom
  (details first, introduction last), reusing the main page's read-aloud engine, outlines, scrolling and
  Back/Pause/Stop/Forward controls. Spoken headings and wording to be shown as samples first.
- **D. Pinned widget: decided (user, December 22, 2026).** Large and extra-large widgets stay pinned at the
  top up to 100% text; above 100%, or with the iPhone sideways, they scroll away with the rest. Medium and
  small widgets always stay pinned.
- **E. Description source: decided (user, December 22, 2026): one text file per widget kind** (Beach, Sea,
  Sea Weather, Sea Wind, Sea Waves, Beach Glance, Beach Value), bundled in the app and used for both; a test
  checks that the README's widget descriptions and the files still match.
- **F. Apple TV: decided (user, December 22, 2026).** Right now detail screens on the TV too (the remote's
  Select opens them); each Top Shelf card preview gets its kind's (Beach or Sea) "more details and
  descriptions" screen; no "... more widgets" link on the TV (no Glance or Value there).
- **G. "New window": decided (user, December 22, 2026): option 1.** Every detail screen is a pushed screen
  with Back, in the same window, on every device (iPhone, iPad, Mac, Apple TV), so the code and read aloud
  stay one. No separate Mac windows.
- **H. Which release: decided (user, December 22, 2026).** Item 3 (spell out NDBC) goes into **1.0.1**
  (branch `1.0.1`; the README part publishes on the website when pushed, so show it first). Items 1 and 2
  (Right now detail screens, widget screens) go into **1.1**.
