# Beach & Sea

Beach & Sea is a free, open-source app to plan your beach and sea activities by viewing available data and warnings from the NOAA related to the nearest shore zone, marine zone, wave buoys and wind stations and display in widgets and apps for Apple devices.

The app is **Beach & Sea** on the device. In Xcode the project, scheme and most targets are still named `Sea`. The GitHub repository is `BeachAndSea`.

Runs on iPhone, iPad and Mac (iOS/iPadOS 17+, macOS 14+) with Home Screen widgets, and on Apple TV (tvOS 18+). Apple TV has no widgets, so it gets a **Top Shelf**: a card for each location when Beach & Sea is in the top row of the Home Screen.

Widgets (extra-large is iPad and Mac only):

| Widget | Sizes |
|---|---|
| **Beach** | small, medium, large, extra-large |
| **Sea Waves**, **Sea Wind**, **Sea Weather** | small, medium |
| **Sea** (all three graphs + boat check) | large, extra-large |

The Apple TV Top Shelf has a Beach row and a Sea row.

**Beach** shows:

- **Tide**: current height (ft, MLLW) and trend, next highs/lows; the large size has a 36-hour curve.
- **Buoy**: WVHT, DPD, GST plus every other sensor the nearest NDBC stations report, with each reading's age.
- **ROUGH** badge: `DPD (s) ÷ WVHT (ft) < 2` **or** `WVHT > 8 ft`. This is the BD Outdoors rule of thumb. Wind gusts never trigger it.
- **Beach-safety warnings**, most important first: Tsunami → Sneaker waves → Beach Hazards → Coastal Flood Warning → High Surf Warning → Hurricane-force/Storm/Gale → High Wind → nearest bar restricted or closed (within 40 nm) → Rip Current → Coastal Flood Advisory → High Surf Advisory → Coastal Flood Watch → Coastal Flood Statement.
- **Daylight minus tide**: the next time within 3 months the tide is **≤ −2.0 ft while the sun is above the horizon**. It only appears when there are no warnings.

**Sea** graphs 24 hours measured (solid) and 24 hours of NWS forecast (dashed). Sea Waves, Sea Wind and Sea Weather show one graph each; Sea (large and extra-large) shows all three:

- **Waves**: WVHT, DPD, APD.
- **Wind**: WSPD and GST, direction arrows (pointing downwind), and WSPD10M/WSPD20M on medium and up.
- **Weather**: water and air temperature, pressure.
- **My boat** check, set once in the app for all locations (typical sizes from a 12 ft dinghy to an 80 ft yacht, or exact length, beam and displacement):
  - Largest wave ≈ 1.86 × WVHT (the biggest of about 1,000 waves).
  - Southampton model tests (Claughton & Handley 1984): a breaking wave 30% of a yacht's length capsized some of the boats tested, and 60% capsized all of them. So the widget shows **OK** below 30%, **CAUTION** from 30% and **DANGER** from 60%, by height alone, and "need ≥ N ft" (largest wave ÷ 0.3).
  - The app's Boat guide adds NDBC steepness (whether breaking is likely), the forecast peak, the IMO following-sea band (MSC.1/Circ.1228: wave length 0.6–2.3 × boat length) and the capsize screening formula (USYRU/SNAME 1985), with links to the sources.

Website, support and privacy policy: <https://calvingluck.github.io/BeachAndSea/> (published from `docs/`). App Store listing text: `AppStore/metadata.md`. Icons: `python3 Tools/make_icons.py` (needs Pillow).

## Setup

1. Open `Sea.xcodeproj` in Xcode 16 or later.
2. Xcode → Settings → Accounts → **+** → Apple ID. A free account works; you'll get a "Personal Team".
3. For **both** targets (Sea, SeaWidgetExtension): Signing & Capabilities → Team → your Personal Team.

IDs: the app is `cc.gluck.sea`, the widget is `cc.gluck.sea.widget`, and the App Group is `group.cc.gluck.sea`. The group is set in `Config/*.entitlements` and in `SharedStore.appGroup`. The app and widget share favorites and cached data through this group; without it, the widget can't see your favorites. On macOS 14, the group must be Team-ID-prefixed instead (`ABCDE12345.cc.gluck.sea`); macOS 15+ accepts `group.` IDs.

With a free account, apps on iPhone stop launching after 7 days. Reconnect the phone and press Run again to renew.
4. Run the **Sea** scheme on an iPhone, an iPad or "My Mac". Add a location (GPS, or city/state/ZIP), then add any of the Beach & Sea widgets and pick the location via *Edit Widget*.

## Layout

```
Sea/                    App: favorites, location search, previews, source overrides
SeaWidget/              Widget extension (iPhone, iPad, Mac): App Intent location picker, timeline provider
TopShelf/               Apple TV Top Shelf extension: renders the extra-large layout as a card per location
Config/                 Entitlements (per platform) and widget Info.plist
Packages/TideKit/
  Sources/TideKit/      Data layer (no UI): API clients, parsers, rules
  Sources/TideUI/       SwiftUI views for the three widget sizes (shared with the app)
  Tests/
```

## Data sources

| What | Source | Refresh |
|---|---|---|
| Tide predictions | NOAA CO-OPS `api.tidesandcurrents.noaa.gov` (hi/lo; 6-minute for reference stations, cosine-interpolated hi/lo for subordinate stations) | 12 h |
| Buoys | NDBC `realtime2/{id}.txt` + `.spec` (swell/wind-wave split) + `derived2/{id}.dmv` (WSPD10, WSPD20); 48 h kept for graphs | 30 min |
| Sea forecast | NWS grid forecast `api.weather.gov/gridpoints/…` at the wave buoy's position: wave height and period, wind, gusts, direction, air temperature (no APD, pressure or water temperature forecast) | 1 h |
| Nearest buoys | NDBC `activestations.xml`. The wave buoy is the nearest one with WVHT+DPD in the last 6 h; the wind station is the nearest with WSPD/GST. | daily |
| Alerts | NWS `api.weather.gov/alerts/active` for the marine zone **and** the shore zone (beach alerts are issued for land zones). The app, but not the widgets, also shows county and fire-zone alerts | 30 min |
| Bar status | `weather.gov/source/pqr/barcams/AllBars.xml` (behind weather.gov/pqr/allbars). It covers WA to central CA only, and NWS says it may go away. | 30 min |

Every source can be overridden per station in the app (wave buoy, wind station, marine zone, shore zone).

## Tests

```sh
cd Packages/TideKit
swift test                                   # offline, uses recorded fixtures
LIVE=1 swift test --filter LiveTests         # hits the real services
RENDER_DIR=/tmp/render swift test --filter RenderTests   # PNGs of each widget size
```
