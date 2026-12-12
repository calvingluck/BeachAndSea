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
- [ ] Tip jar (In-App Purchase) if people ask how to support the app; GitHub Sponsors first.
- [ ] Compare the run-up log with NWS sneaker-wave alerts over the 2026–27 winter.
- [ ] Android, Google TV and Android Auto (phase 3).
- [ ] **iCloud sync of locations and boat** (decided December 5, 2026: after release): add a location or change the boat once, on every device. Needs the iCloud capability, conflict handling, and a privacy policy update.
- [ ] **Keep the screen awake during read aloud** (user, December 11, 2026; low priority: on the Apple TV the Back button returns from the screensaver without stopping read aloud). A setting, **on by default**, that prevents the screensaver (and auto-lock) while read aloud is playing or paused (`UIApplication.shared.isIdleTimerDisabled` from `ReadAloud.start` until `stop`). Open: on iPhone/iPad too, or Apple TV only (I recommended all three); where the switch goes and its wording (show first).
- [ ] **About screen: "vibe-coded"** (user, December 11, 2026: not worth a new upload before 1.0). `AboutView.intro` still says "a free, open-source app"; change it to "a free, vibe-coded, open-source app" in the first update.
- [ ] **Diagnostic log file name with date and time** (user, December 12, 2026): start the shared file's name with `YYYYMMDD_HHMM` (e.g. "20261212_1344 Beach and Sea diagnostic log.txt") so saving it doesn't ask to overwrite the last one and the files are easy to tell apart. `DiagnosticLog.exportURL` (TideKit) builds the name; the shared copy is deleted when About closes, so a new name each share is fine.
- [ ] **Bar notifications by status only** (found in the iPhone log, December 12, 2026; user approved option A): the same Depoe Bay restriction notified 3 times because the Coast Guard reworded the limit ("30'", "30ft", "30 feet") and the notifier's bar key includes `w.detail` (`AlertNotifier.items`, `v3|bar|<title>|<detail>`). Key it on the bar's name and "Restricted"/"Closed" only: a changed or reworded size limit doesn't notify again; restricted ↔ closed does. Mind the first-check rule (a key-format change must not cause a burst) and add a test.
