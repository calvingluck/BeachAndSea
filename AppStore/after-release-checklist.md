# After App Store release

Things to do once Beach & Sea is on the App Store. Started November 29, 2026.
The pre-submission list is [checklist.md](checklist.md).

## Writing

- [ ] **Blog post: the personal information an ordinary iPhone app leaves on the device.** Use Beach & Sea as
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

## Watching the release

- [ ] Xcode Organizer: crashes, hangs, energy and terminations from users who share analytics.
- [ ] App Store reviews and support email (BeachAndSea@gluck.cc).
- [ ] NOAA service changes (the bar-report page may go away; ERDDAP datasets move).

## Later

- [ ] **Optional "Hide screen in app switcher" switch** (decided November 30, 2026: not in 1.0). About 40–50
  lines in 3 files: a switch in About (off by default; show the wording first), a cover view (icon and
  "Beach & Sea", hidden from VoiceOver) drawn when the scene stops being active, one stored setting, one sentence
  in `privacy.md`. iPhone, iPad and Apple TV; not needed on the Mac. Tradeoff: the cover flashes briefly
  when Control Center, Notification Center, Face ID or a call banner appears. Widgets, Lock Screen and
  notifications still show location names.
- [ ] Tip jar (In-App Purchase) if people ask how to support the app; GitHub Sponsors first.
- [ ] Compare the run-up log with NWS sneaker-wave alerts over the 2026–27 winter.
- [ ] Android, Google TV and Android Auto (phase 3).
