# After App Store release

Things to do once Beach and Sea is on the App Store. Started November 29, 2026.
The pre-submission list is [checklist.md](checklist.md).

## Writing

- [ ] **Blog post: the personal information an ordinary iPhone app leaves on the device.** Use Beach and Sea as
  the worked example (the on-device storage draft, kept outside the repo, has the details):
  - what the app itself stores, and how little of it is personal;
  - what iOS and Apple's frameworks keep without the app asking: app-switcher snapshots, saved application
    state, the `URLSession` network cache, delivered notifications, Siri's list of entity names, widget
    configuration and last pictures, keyboard learning;
  - which of those go into backups and which disappear when the app is deleted;
  - what a developer can do about each (cover the screen before the snapshot, turn off the network cache, log
    IDs instead of names, delete exports after sharing), and which reductions were chosen and why;
  - why "Data Not Collected" on the App Store is still true when all of this stays on the device.
  Check each claim against Apple's current documentation before publishing.
- [ ] **Blog post or podcast episode: the December 10, 2026 session** (user's request). The story of one
  evening's debugging:
  - a Hazardous Seas Warning shown "twice": really two alerts sharing one NWS headline, which led to
    dropping NWS messages that newer ones replace;
  - the Apple TV top row showing only the app icon for days: tvOS stopping the Top Shelf extension silently,
    with no crash or memory report, and tracking it down with timestamps on files and a memory log;
  - a test that put every reading in 2057: 1970 (Unix time) vs January 1, 2001 (Apple's reference date,
    inherited from NeXT's OpenStep), 31 years apart.
  The session log and the tool-call log (if kept) have the details.

## Watching the release

- [ ] Xcode Organizer: crashes, hangs, energy and terminations from users who share analytics.
- [ ] App Store reviews and support email (BeachAndSea@gluck.cc).
- [ ] NOAA service changes (the bar-report page may go away; ERDDAP datasets move).

## Later

- [ ] **Optional "Hide screen in app switcher" switch** (decided November 30, 2026: not in 1.0). About 40–50
  lines in 3 files: a switch in About (off by default; show the wording first), a cover view (icon and
  "Beach and Sea", hidden from VoiceOver) drawn when the scene stops being active, one stored setting, one sentence
  in `privacy.md`. iPhone, iPad and Apple TV; not needed on the Mac. Tradeoff: the cover flashes briefly
  when Control Center, Notification Center, Face ID or a call banner appears. Widgets, Lock Screen and
  notifications still show location names.
- [ ] **Research: Coast Guard 47 ft Motor Lifeboat limits vs NOAA data** (user's request, November 30, 2026).
  Search studies and publications (USCG 47 MLB Operator's Handbook COMDTINST M16114.25, R&D Center test
  reports, seakeeping and surf-zone studies, rescue case reports) for vessel limits that could be compared
  with what NOAA provides (WVHT, DPD, steepness, breaking surf, wind and gusts, bar reports). Goal: a widget
  that shows how conditions compare with the limits of 47s that may be out saving lives right now.
- [ ] **Coast Guard 47 content in the app and widgets** (user's request, November 30, 2026): a "47 ft Motor
  Lifeboat (US Coast Guard)" boat preset, and widget and/or app content about the 47s. Figures: 47 ft 11 in,
  14 ft beam, about 40,000 lb (20 short tons); USCG rates it for 30 ft seas, 20 ft breaking surf and 50 kt
  winds; self-rights in under 10 s (uscg.mil asset page; Wikipedia citing USCG). The yacht checks don't fit it
  (they'd say CAUTION at ~8 ft seas, DANGER at ~16 ft, and "REEF" at 23 kt). Open question A, recommended:
  judge the 47 against the USCG limits with no sail words; Boat guide line "47 ft Motor Lifeboat (US Coast
  Guard): rated for 30 ft seas, 20 ft surf and 50 kt winds. The yacht figures below don't apply to this
  self-righting boat." Then ask where CAUTION and DANGER start. Builds on the research item above.
- [ ] **Breaking distance: how far out waves break** (user, December 18, 2026). Test script
  `Tools/breaking_distance.py`: breaker height from the buoy's WVHT and DPD (Komar and Gaughan), breaking
  depth = height ÷ 0.78, then distance from the waterline at the current tide, (A) from a textbook sandy-beach
  profile (Dean, 0.2 mm sand) and (B) from NOAA's CUDEM seabed map (~3 m). Newport results: A and B agree within
  ~20–30%; 6 ft at 12 s breaks ~800–1,000 ft out, the 15 ft 21 s swell of December 18 ~2,600 ft; offshore reefs
  (Yaquina Reef) break separately and are reported as such. First: compare the estimates with what's seen
  from shore or on webcams over the winter. If it holds up: per-beach profiles built ahead of time (like
  `coast.json`), "EXPERIMENTAL AND NOT OFFICIAL", never bar-crossing advice, and show the wording first. Not
  included yet: wave angle (refraction), shelter by headlands and jetties, today's sandbars (the map's are from
  its survey date). The same beach slopes would allow the Stockdon (2006) run-up in feet. **Webcam check** (user's idea,
  December 18, 2026): `Tools/webcam_breaks.py`, run every 30 minutes in daylight by the launchd agent
  `cc.gluck.sea.webcams`, saves a frame from the Chinook Winds (Lincoln City) and Seaside YouTube cameras with
  the buoy, tide and estimate in `images/webcams/log.csv` (frames stay private). Next: calibrate each camera
  (height, zoom, horizon row) from landmarks, then compare.
- [ ] Tip jar (In-App Purchase) if people ask how to support the app; GitHub Sponsors first.
- [ ] Compare the run-up log with NWS sneaker-wave alerts over the 2026–27 winter.
- [ ] Android, Google TV and Android Auto (phase 3).
- [ ] **iCloud sync of locations and boat** (decided December 5, 2026: after release): add a location or change the boat once, on every device. Needs the iCloud capability, conflict handling, and a privacy policy update.
- [ ] **Keep the screen awake during read aloud** (user, December 11, 2026; low priority: on the Apple TV the Back button returns from the screensaver without stopping read aloud). A setting, **on by default**, that prevents the screensaver (and auto-lock) while read aloud is playing or paused (`UIApplication.shared.isIdleTimerDisabled` from `ReadAloud.start` until `stop`). **Apple TV only** (user, December 18, 2026). Open: where the switch goes and its wording (show first).
- [ ] **About screen: "vibe-coded"** (user, December 11, 2026: not worth a new upload before 1.0). `AboutView.intro` still says "a free, open-source app"; change it to "a free, vibe-coded, open-source app" in the first update.
- [ ] **Diagnostic log file name with date and time** (user, December 12, 2026): start the shared file's name with `YYYYMMDD_HHMM` (e.g. "20261212_1344 Beach and Sea diagnostic log.txt") so saving it doesn't ask to overwrite the last one and the files are easy to tell apart. `DiagnosticLog.exportURL` (TideKit) builds the name; the shared copy is deleted when About closes, so a new name each share is fine.
- [ ] **Bar notifications by status only** (found in the iPhone log, December 12, 2026; user approved option A): the same Depoe Bay restriction notified 3 times because the Coast Guard reworded the limit ("30'", "30ft", "30 feet") and the notifier's bar key includes `w.detail` (`AlertNotifier.items`, `v3|bar|<title>|<detail>`). Key it on the bar's name and "Restricted"/"Closed" only: a changed or reworded size limit doesn't notify again; restricted ↔ closed does. Mind the first-check rule (a key-format change must not cause a burst) and add a test.
- [ ] **Boat on the waves: a to-scale wave animation** (user's idea, December 18, 2026). The current sea (swell and wind waves from the buoy, each spread over nearby periods with random timing) drawn to true scale in both directions, with the chosen boat's outline riding it: heave from the average surface under the hull, pitch (or heel, side on) from its slope; heading into, with, or side on to the waves; a "largest likely wave" group (1.86 × WVHT) on request. Shows why long swell lifts a boat gently and short steep seas pitch it hard, and backs up the Boat guide's CAUTION/DANGER. Mockup on today's Newport buoy (46050) and the 30 ft cruiser: https://claude.ai/artifact/UrfjjJodN9UG3LgxHrJ6N6. User, December 18, 2026: "feels very realistic and the motion matches my experience at sea." Mockup 2 (same link) rebuilds the sea from the buoy's measured spectrum (NDBC `.data_spec`), adds whitecaps from the wind (Beaufort) and foam on crests steeper than 1 in 17 (set so about 1 in 10 waves break in steep wind seas, as Banner, Babanin and Young 2000 measured; swell never does), keeps sea level in the middle, and uses the widgets' label colors and weights. If wanted: in the app's Boat guide (and the Apple TV), "EXPERIMENTAL AND NOT OFFICIAL", not for navigation; a still picture with Reduce Motion; a VoiceOver and read-aloud description (show the wording first). Limits to state: no hull shape, speed, sails or breaking crests; near shore and over bars the waves are shorter and steeper than the offshore buoy shows. Widgets can't animate (a still frame at most).
