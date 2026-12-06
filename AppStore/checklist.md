# Before App Store submission

A checklist of what's left before Beach and Sea goes to TestFlight and App Review. Started November 29, 2026.
Listing text and review notes are in [metadata.md](metadata.md).

## App changes

- [x] **Run-up index log: off by default, handled like the diagnostic log.** Done (November 29, 2026): switch in About › Diagnostics (also on Apple TV); devices that already had run-up logs start with it on. Today every refresh appends to
  `logs/runup-<id>.csv` (app and widgets). Make it a switch (off by default) next to "Diagnostic logging" in
  About; turning it off deletes the run-up logs; the existing per-location share button stays. Show the wording
  for approval first. Update `privacy.md` and the About privacy text to match.
- [x] **Privacy manifests.** Done (November 30, 2026): the diagnostic log now gets its size from
  `FileHandle.seekToEnd()` instead of `attributesOfItem`, so nothing reads file timestamps. A search found no
  other required-reason APIs. The app's manifest adds UserDefaults reason `CA92.1` for its own defaults (the
  new-alert sound and haptic switch), next to `1C8F.1` for the App Group.
- [x] **Review the on-device storage draft** (kept outside the repo): decide
  whether it goes into `privacy.md`, check its backup statement, and decide on the reductions it lists
  (diagnostic log with IDs instead of names, no network cache, delete the exported log after sharing).
  **Reductions decided (November 30, 2026):** the diagnostic log names locations "Location N" (About footer
  and `privacy.md` updated); NOAA requests save no network cache or cookies; the shared log copy is deleted
  when About closes, logging is turned off, or at launch; the app-switcher picture stays (an optional cover is
  on the after-release list). Privacy wording added to `privacy.md` ("Stored on your device", "Kept by your device's system") and a line in About.
- [x] **`Documents/DeviceLogs` copy: Debug builds only** Done (November 30, 2026); Release builds delete a leftover copy. (`DiagnosticLog.mirrorForDevelopment()`): it exists
  for copies of the logs during development (on the developer's own devices) and shouldn't run in App Store builds.
- [x] **Remove the Top Shelf `Logger` lines.** Done (November 30, 2026): removed; start and finish go to the optional diagnostic log as counts only. No other `Logger`/`print`/`NSLog` in the code.
- [x] **Debug-only code stays out of Release:** confirm the launch options (`-seedLocation`, `-readAloud`, …)
  are inside `#if DEBUG`, and build and run a **Release** build on the devices.
  Checked November 30, 2026: all five options are inside `#if DEBUG`; Release builds for iOS, tvOS and
  macOS succeed and contain none of that code (`nm`: no `seedForTesting`). Release builds run on the iPhone,
  iPad mini and Apple TV since December 1–5; the Mac waits for Xcode to be signed in (see Testing).
- [x] **Widget memory, Beach widgets:** the small and medium Beach widgets now draw their tide chart once (chart
  slots, as the Sea widgets), down from 2 (small) and 4 (medium, per page) per draw. Renders unchanged (December 1).
  Still to confirm on the devices with the diagnostic log.
- [x] **Sea Waves widgets: run-up removed** (user's request, November 30, 2026; done December 1). Small and
  medium show "r1.44" / "Ratio 1.44" in its place, with no lane (user: too crowded). The large Sea Waves widget's ratio
  lane took the run-up lane's room; the combined Sea widgets have no lane. VoiceOver and Siri's Waves and Sea reports
  no longer read the run-up. The run-up stays on the Beach widgets and in the app.
- [x] **Large Sea widget at 120% and larger text:** two pages at 120–135% (done December 1); the extra-large Sea
  widget got two pages at 110% and three at 120–135%.
- [x] **Every other widget at 110–135% text:** done December 5 (session 13): graph page first with the alert symbol,
  warnings last with "+N more"; small Sea 2–3 pages, medium Sea 3, small Beach 3–4.
  Original request: the same evaluation as the Sea widgets (user's request, December 1):
  render each widget and size at 100/110/120/135%, look for sparse pages, squashed graphs and cut-off text, and
  reduce the page count where it can be. Mockups first. Covers the Beach widgets (small, medium, large, extra-large),
  the small and medium Sea topic widgets, the large Sea Waves/Wind/Weather, Beach Glance and the Lock Screen widgets.
- [x] **Decide or drop the open questions:** inHg or hPa; fallback stations for 46097; iCloud sync of locations
  and boat; full location name on the TV card; "midnight" in spoken times.
  Decided December 5: hPa stays; the wind buoy is the nearest reporting both wind speed and gusts (NWPO3 near
  Newport), APD stays "—"; iCloud sync after release; the TV card name stays as it is (the full name
  shows under a selected card); spoken times keep "12:00 AM" ("midnight" is ambiguous about which day).
- [x] **App icon:** final icon (the current one is the `make_icons.py` draft; Icon Composer is an option).
  Decided December 5: keep the draft, with a person walking on the sand left of the boat, facing right.

## Testing on devices

- [ ] Beach Glance in a car (CarPlay).
- [ ] Whether a notification posted by a widget arrives as Time Sensitive (if not, have the app post them).
- [x] iPad mini: everything since the last install, including the smallest widgets. Done December 5 (user), with read aloud and the Apple TV.
- [x] Read aloud on the Mac. Works (user, December 5); also Back/Forward, per-alert sections and place names on the iPhone.
- [x] The "Please share feedback." link. Works on the iPhone (user, December 5).
- [x] Diagnostic log on iPad and Mac (share sheet, turning it off deletes it). Done December 5 (Mac: the log folder was gone after turning it off).
- [ ] A week of normal use with diagnostic logging on: no widget memory kills, no empty widgets.

## App Store Connect

- [ ] Create the app record and reserve the name "Beach and Sea" (bundle ID `cc.gluck.sea`, SKU, primary language).
- [ ] Category Weather; price Free; availability (US-only data; decide which storefronts).
- [ ] **App Privacy:** "Data Not Collected". Confirm the optional, user-shared diagnostic and run-up logs still fit
  Apple's definition (sent only when the person chooses to share).
- [ ] Age rating questionnaire.
- [ ] **Accessibility labels** on the product page (VoiceOver, Larger Text, Sufficient Contrast, Differentiate
  Without Color, …), matching what the README's Accessibility section claims.
- [ ] Export compliance: `ITSAppUsesNonExemptEncryption` is set; confirm the answer (HTTPS only).
- [ ] Support URL, privacy policy URL, marketing URL, copyright line.
- [ ] Description, keywords, promotional text, subtitle (from `metadata.md`; "open-source" in the first sentence).
- [ ] Screenshots: iPhone 6.9", iPad 13", Mac, Apple TV; widgets and Lock Screen included.
- [ ] Review notes: US-only data, try "Newport, OR"; location permission optional; how to add widgets; Top Shelf.

## Build and release

- [ ] Version 1.0, build number raised for each upload (`CURRENT_PROJECT_VERSION`, now 5).
- [ ] Archive in Xcode (Product › Archive), validate, upload.
- [ ] TestFlight: internal testing on the iPhone, iPad mini and Apple TV, then decide on external testers.
- [ ] Submit for review (iOS/iPadOS, macOS and tvOS).

## Website and support

- [ ] Donations: set up GitHub Sponsors (or similar) and link it from the README and maybe About.
- [ ] README and `privacy.md` match the shipped app.
- [ ] Later in the 2026–27 winter: compare the run-up log with NWS sneaker-wave alerts (not blocking).
