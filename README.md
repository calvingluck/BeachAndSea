# Beach and Sea

**Beach and Sea is a free, vibe-coded, open-source app** for iPhone, iPad, Mac and Apple TV that shows tides, buoy readings, forecasts and beach-safety warnings for US coasts, using public data from the National Oceanic and Atmospheric Administration (NOAA). It was built for three things: knowing the tide, planning tide-pool visits, and knowing when the sea is rough. **Beach-walking safety comes first.**

Add a location with your current position or a city, state or ZIP code. The app finds the nearest beach, then its tide station, the nearest wave buoy and wind station, the marine and shore forecast zones, and the nearest harbor bar.

- [What it shows](#what-it-shows)
- [Widgets](#widgets)
- [Beach-safety warnings](#beach-safety-warnings)
- [Rules the app uses](#rules-the-app-uses)
- [Your boat](#your-boat)
- [The app](#the-app)
- [Siri](#siri)
- [Alert notifications](#alert-notifications)
- [Apple TV](#apple-tv)
- [Data sources](#data-sources)
- [Support](#support)
- [Privacy](#privacy)
- [Disclaimers](#disclaimers)
- [Accessibility](#accessibility)
- [For developers](#for-developers)

## What it shows

- **Beach widgets:** the tide now and the next highs and lows, the nearest buoy's wave height and period, wind and gusts, beach-safety warnings and the next daylight minus tide.
- **Sea widgets:** 24 hours of measured waves, wind and weather from the nearest buoys beside the National Weather Service (NWS) forecast for the next 24 hours, with each topic's own alerts and a check of the conditions against your boat.
- **Beach Glance and Beach Value:** large text for CarPlay and quick looks, and Lock Screen widgets, including any single reading you choose.
- **Siri:** "Hey Siri, beach report in Beach and Sea" reads the report for the nearest beach; waves, wind, weather and sea reports too.
- **Alert notifications:** a notification when a new alert starts at one of your locations; warnings and bar closures are Time Sensitive.
- **The app:** a "Right now" summary with the current weather at the beach, a details screen for each of its lines and for each widget, the full text of every active alert, tide-pool planning, the NWS beach and marine forecasts, an experimental sneaker-wave run-up index, a boat guide based on published yacht-capsize research, and every buoy reading. It can read the whole page aloud.
- **Apple TV:** an app with the same information, and Top Shelf cards for each saved location.

Units are feet (tide heights above MLLW, mean lower low water), knots (kt), °F, and hectopascals (hPa) for pressure in the widgets.

## Widgets

Every widget is chosen and set to a location the same way: add it, then pick the location with *Edit Widget*. Extra-large sizes are for iPad and Mac only.

| Widget | Gallery name | Sizes | What it shows |
|---|---|---|---|
| Beach | Beach | small, medium, large, extra-large | Tide, waves, wind and beach-safety warnings |
| Sea Waves | Sea Waves | small, medium, large | Wave graph, wave alerts, your boat check; large adds the wave period ÷ height ratio graph |
| Sea Wind | Sea Wind | small, medium, large | Wind graph, wind alerts, gust check for your boat |
| Sea Weather | Sea Weather | small, medium, large | Air and sea temperature, pressure, feels like, chance of rain and fog; weather alerts |
| Sea | Sea | large, extra-large | All three graphs, a key and the boat check |
| Beach Glance | Beach Glance | small; Lock Screen inline, rectangular and circular | Large text for CarPlay and quick looks: the most important alert, waves and the next tide |
| Beach Value | Beach Value | Lock Screen circular and rectangular | One reading of your choice |

### What each widget shows

The app shows these same descriptions on each widget's details screen.

#### Beach

The tide graph shows 24 hours before now and 24 hours ahead, with a line for now. The next four high and low tides are listed with their times and heights.

The purple line is the sneaker-wave run-up index (RU), an experiment, with its own scale on the right. It is solid up to now, then dashed for the forecast. An up arrow after the number means it rose by more than 5 in the last 6 hours.

Warnings come most important first. A red octagon is a warning, an orange triangle an advisory, and a blue square a watch or statement. Sneaker waves have a red triangle. With no warnings, the large sizes show the next daylight minus tide.

The large sizes add the buoy readings: wave height (WVHT), dominant and average wave period (DPD, APD), mean wave direction (MWD), wind speed, gusts and direction (WSPD, GST, WDIR), air pressure (PRES) and its change in 3 hours, and air, sea and dew point temperatures. The number after "r" is the wave period divided by the wave height. It turns red when the sea is rough.

For walking on the beach and planning tide pools: the tide, the waves and any warnings at a glance.

Sizes: small, medium and large, and extra-large on iPad and Mac.

#### Sea

Three graphs share one time line: waves, wind and weather. Each shows 24 hours measured, then 24 hours of forecast in dashed lines, with a line for now.

Each value has the color of its line. The key names the lines: wave height, wave periods, wind speed, gusts, air and sea temperature, feels like, and air pressure.

The boat check compares the largest likely wave with the length of your boat: CAUTION from 30 percent of the length, DANGER from 60 percent. It is a rule of thumb for sailing yachts, not a safety rating.

For seeing waves, wind and weather change together, before a trip or a day at the coast.

Sizes: large, and extra-large on iPad and Mac.

#### Sea Weather

The graph shows 24 hours measured, then 24 hours of forecast, with a line for now. The lines are air temperature, sea temperature, feels like (magenta) and air pressure (PRES, dotted, with its own scale on the medium and large sizes).

On the forecast side, light-blue bars show the chance of rain. On the past side, a thin blue strip shows when it rained at the nearest airport. A gray band marks fog, when you can see less than 1 mile.

The arrow after the pressure shows its change in 3 hours. A fast fall often means that wind and rain are coming.

From 80°F, a word gives the National Weather Service's heat category: CAUTION, EXTREME CAUTION, DANGER or EXTREME DANGER. The note after the sea temperature describes the risk to someone who falls in without a survival suit.

For choosing clothes and timing: how warm it feels, when rain or fog may come, and how cold the sea is.

Sizes: small, medium and large.

#### Sea Wind

The graph shows 24 hours measured, then 24 hours of forecast in dashed lines, with a line for now. The arrows point the way the wind blows.

WSPD is the wind speed, GST the gusts (with triangle markers) and WDIR the direction the wind comes from. Dotted lines show the wind speed at 10 and 20 meters above the sea. Speeds are in knots.

The bottom line shows REEF, LOWER SAILS or DANGER when the strongest gust in the forecast is too much for your boat, then the wind alerts. With no alerts, it shows the strongest gust in the forecast.

For sailors, and for anyone who wants to know when the wind will rise.

Sizes: small, medium and large.

#### Sea Waves

The graph shows 24 hours measured, then 24 hours of forecast in dashed lines, with a line for now.

WVHT is the wave height in feet. DPD is the dominant wave period, the seconds between the strongest waves, with circle markers. APD is the average wave period, a dotted line.

The ratio is the dominant period divided by the wave height. Under 2, waves are high and close together, which is rough for boats. A high ratio does not mean the beach is safe: sneaker waves come with long periods.

The bottom line shows CAUTION or DANGER when the largest likely wave is high for the length of your boat, then the wave alerts. With no alerts, it shows the boat length these waves call for.

For boaters and surf watchers: how high the waves are and how far apart.

Sizes: small, medium and large.

#### Beach Glance

Four lines in large, bold text: the place, the most important alert and how many more there are, the waves, and the next tide with its height and time.

On a rough day the waves line turns red and says ROUGH.

For a quick look, and for CarPlay, which shows small widgets beside the map.

Sizes: small. On iPhone and iPad it also fits the Lock Screen in three shapes: one line beside the date, rectangular and circular.

To add it to the Lock Screen: touch and hold the Lock Screen, tap Customize, tap the widget area by the clock, and choose Beach and Sea. For the one-line shape, tap the date instead. Then tap the widget and choose a location.

#### Beach Value

One reading of your choice: waves, wind, weather, tide or the number of active alerts. Up to four circles fit side by side below the clock.

For the Lock Screen on iPhone and iPad, circular or rectangular. It is one widget: add it once for each value you want.

To add it: touch and hold the Lock Screen, tap Customize, tap the widget area by the clock, and choose Beach and Sea. Then tap the widget and choose a location and a value.

### Beach widget

| Size | Layout at 100% text |
|---|---|
| Small | Page 1: place name with the most important warning's symbol; tide height and trend with the run-up index ("RU 21↑", purple; left out when there's no room); the next tide times, two to a row (all four where they fit); the tide and run-up graph, reaching to 4 pt from the widget's edges with its scale numbers inside it. Page 2: the later tide times, waves ("6.2ft @ 9s") and wind ("G22 15kt NW"). Last page: the warnings, as many as fit, then "+2 more"; tapping the widget opens the app with all of them. |
| Medium | The tide and run-up graph on the left; the tide height and trend, the next four tide times and "◆ Run-up 33↑ exp." on the right; the most important warning and "Air 61° Sea 56°" across the bottom. |
| Large | The tide and run-up graph with the next four highs and lows, the buoy panel (a row with the buoy IDs and the ratio, "r1.44", then wave, swell, wind, pressure and temperature readings) and up to three warnings. |
| Extra-large | The large layout side by side: the graph on the left, buoy panel and up to six warnings on the right. The extra-large buoy panel (and the Apple TV cards) spells out every reading's full name, two to a row: "Wave Height 6.2 ft", "Dominant Wave Period 9 s", "Sea Level Pressure 1014 hPa ↓1.3", and "Ratio 1.44" (red when rough). |

**The tide graph** shows 24 hours before "now" and 24 hours ahead. On the same graph, with its own scale on the right, the purple line is the **sneaker-wave run-up index** measured by the buoy over the last 24 hours (see [Rules the app uses](#rules-the-app-uses)). It is solid up to "now" (◆), then dashed for the next 24 hours: a forecast from NOAA's WaveWatch III swell model (or the NWS wave forecast when it uses the whole sea). The forecast comes from a wave model and can miss a sudden jump in swell period. It uses the swell (swell period × √swell height) when the buoy reports swell, otherwise the whole sea (dominant wave period × √wave height), and the large sizes say which: "◆ run-up (swell, exp.)". An ↑ after the number means it rose by more than 5 in the last 6 hours, the kind of sudden jump in swell period that came before the sneaker waves of 16 January 2016 (an idea being tested, not a rule). The tide scale is labeled in feet so the two scales can be told apart without color.

On the large sizes, the ratio ("r1.44") is shown in red and bold when the sea is rough, grey otherwise. When there are no warnings, the bottom line shows the next daylight minus tide instead.

### Beach Glance and Lock Screen widgets

**Beach Glance** is the small widget for CarPlay (iOS 26 shows small widgets beside the map) and for a look at a glance: four lines of large bold text.

| Line | Example |
|---|---|
| Place | Southbeach |
| The most important alert and how many more, with its shape | ⛔ Sneaker waves +4, or "No warnings" |
| Waves | "Waves 3 ft 12 s"; on a rough day "6 ft 9 s ROUGH" in red ("Waves" is dropped so the line stays large) |
| Next tide, with its height | ▼ Low 2.8 ft 1:07 PM |

On the Lock Screen (iPhone and iPad), Beach Glance comes in three more sizes: **inline**, one line beside the date ("⛔ Sneaker waves +4 ▼2.8 ft": the top alert and the next tide's height), **rectangular** (the same four lines) and **circular** (the alert count with its shape, then the next tide's height and time).

**Beach Value** shows one reading of your choice, circular or rectangular; up to four circles fit side by side below the clock. It is one widget: add it once for each value you want. While customizing the Lock Screen, tap the widget and choose a location and a value:

| Group | Values (label on the widget) |
|---|---|
| Waves | Wave height (WVHT), dominant wave period (DPD), average wave period (APD), DPD÷WVHT ratio ("Ratio", with "rough"), run-up index ("RU", experimental), swell height (SwH), swell period (SwP) |
| Wind | Wind speed (WSPD), wind gust (GST), wind direction (WDIR, with degrees) |
| Weather | Air temperature, sea temperature, feels like, air pressure (PRES) |
| Tide | Tide now (with ↑/↓), next high tide, next low tide, next tide (each with its height and time) |
| Safety | Active alerts (the count) |

The Lock Screen draws widgets in one tint, so alerts keep their shapes and tides their ▲/▼. VoiceOver reads each value in words ("Southbeach, low tide 2.8 feet at 1:07 PM"); the active-alerts value reads every alert.

### Sea widgets

The graphs show 24 hours measured (solid line, from the buoy's history) and 24 hours of NWS forecast (dashed, whole hours), with a line for "now". Labels are colored to match their lines, wind arrows point downwind every 6 hours, and both axes have fixed widths so stacked graphs line up. The graph comes first: it is drawn as wide and tall as the text allows. The medium widgets have the place name and buoy across the top, the graph on the left and, beside it, a left-aligned key of values one to a line, only as wide as their largest possible values; the topic line ("Waves CAUTION") and its alerts run along the bottom. When it doesn't all fit, "┄ forecast" goes first, then the less important values. The small widgets show the place name, one line of values, the graph (reaching to 4 pt from the widget's edges, with its scale numbers drawn inside it) and the topic line: Waves "HT 5.2 ft DPD 12 s r1.44" (HT is wave height; r is the DPD÷WVHT ratio, red when rough; to fit the largest possible values, "DPD" becomes "P", then the units go; heights of 10 ft and more are shown in whole feet), Wind "WSPD 15 kt GST 22 kt", Weather "Air 50 °F Sea 57 °F Feels 54 °F" (if "Feels" doesn't fit, it moves to the bottom right when there are no weather alerts, and is left out otherwise). The small Weather graph has no pressure line, and the small Wind graph no direction arrows.

| Graph | Lines | Values beside the graph (medium, one to a line) |
|---|---|---|
| Waves | Wave height (WVHT), dominant period (DPD, ○ markers), average period (APD, dotted) | WVHT, DPD, "Ratio 1.44" (DPD÷WVHT, red when rough), Sea |
| Wind | Wind speed (WSPD), gusts (GST, ▲ markers), wind speed at 10 m and 20 m above sea level (dotted) | WSPD, GST, WDIR ("E 80°T") |
| Weather | Air temperature (○ markers), sea temperature, pressure (dotted; its forecast from NOAA's Global Forecast System (GFS) model, dashed); feels like (magenta, ▼ markers: solid in the past, computed from the buoy's air temperature, wind and dew point with the NWS wind-chill and heat-index formulas; dash-dot ahead, from the NWS forecast; buoy wind is about 4 m above the sea, so the past can read colder than on shore); on the past side, rain (a thin blue strip along the bottom) and fog (the "≡ fog" band, visibility under 1 mile) reported by the nearest airport weather station; on the forecast side, chance of rain (light-blue bars from the bottom, the highest labeled, e.g. "80%") and a "≡ fog" band where forecast visibility is under 1 mile | Sea, Air, Feels, PRES and its 3-hour change, "▮ rain 97% 10:00" (fog stays on the line below) |

When there isn't room for every value, "┄ forecast" goes first, then the least important values (feels like and rain, then sea temperature).

**Large sizes** (Sea Waves, Sea Wind, Sea Weather) show one topic with a bigger graph, its values two to a row, and up to two lines of alerts:

| Widget | Extra on the large size |
|---|---|
| Sea Waves | A lane under the waves graph, on the same time axis: **DPD÷WVHT** (■, measured then forecast, with the rough zone below 2 shaded red and a dashed line; "DPD÷WVHT 1.44", the number red when rough). Then swell, wind waves, steepness, mean wave direction (MWD), sea temperature, and the boat check. |
| Sea Wind | Peak gust and peak wind in the forecast, pressure, air temperature, and your boat's gust levels ("30 ft cruiser REEF 18 · LOWER SAILS 27 · DANGER 34 kt") with "Forecast peak gust 35 kt → DANGER". |
| Sea Weather | "Feels" (feels like now) appears once: in the top line if it fits, else beside "Dew", else in place of "Dew". Then the next 24 hours' range, "Feels like as low as 50°F", chance of rain, fog times, dew point, chance of thunder, and the sea-temperature sentence ("Sea 56°F cold shock: swimming impossible within minutes"). |

On the extra-large **Sea** widget and its Apple TV card, the buoy panel uses full names as on the Beach widget, each graph's heading names its two main lines in full ("▬ Wave Height ○ Dominant Wave Period"), and the rest of the key ("⋯ Average Wave Period", "⋯ Wind Speed at 10 m, 20 m", "▼ Feels Like", "⋯ Sea Level Pressure") sits under the boat section. On the extra-large Beach and Sea widgets and their Apple TV cards, the panel's labels (in medium weight) and the Sea key are as bright as the values, warning details are as bright as their titles, and each value is in its graph line's color (Wave Height teal, Dominant Wave Period indigo, Wind Speed cyan, Wind Gust and Air Temperature orange, Sea Temperature blue; darker shades in light mode); values with no line of their own stay white. The combined **Sea** widget has no lane, so the wind and weather graphs stay readable. The sneaker-wave run-up index is on the Beach widgets and in the app, not on the Sea widgets.

**The medium Sea widgets' bottom line** starts with the graph's name, then a status word only when something is dangerous, then that topic's alerts. On the iPhone 15 and larger, alerts can run onto a second line; on smaller phones the rest are counted ("+2"). With no alerts, it shows the topic's forecast instead:

| Widget | Status word | With alerts | With no alerts |
|---|---|---|---|
| Waves | CAUTION or DANGER from the boat check (nothing when OK) | `Waves DANGER ▲ Sneaker Waves ⬣ High Surf Warning` | `Waves DANGER need ≥39ft` |
| Wind | REEF, LOWER SAILS or DANGER from the forecast peak gust, for your boat | `Wind DANGER ⬣ Gale Warning 17:39 ▲ Small Craft Advisory` | `Wind REEF peak G 22 kt 16:39` |
| Weather | The NWS heat-index category, from 80°F | `Weather ▲ Dense Fog Advisory 13:26` | `Weather next 24 h 54–57°F` (fog is shown by the graph's fog band; the chance of rain is with the values beside the graph) |

**Which alerts go on which widget** (a tsunami alert goes on all three):

| Widget | Alerts |
|---|---|
| Waves | Sneaker waves, Beach Hazards, High Surf, Coastal Flood, bar restricted or closed, Rip Current, Hazardous Seas |
| Wind | Hurricane Force, Storm, Gale, High Wind, Small Craft Advisory, Wind Advisory, Special Marine Warning |
| Weather | Everything else, for example Dense Fog, Winter Storm, Heat, Freeze, Red Flag, Air Quality, Special Weather Statement, and Special Marine Warning |

**Heat index** (Weather widget). The word comes from the NWS heat-index categories ([weather.gov/ama/heatindex](https://www.weather.gov/ama/heatindex)), using the higher of the buoy's current heat index (from air temperature and dew point) and the NWS forecast heat index for the next 24 hours. Values are for shade; direct sun can add up to 15°F, which the widget does not add.

| Heat index | Word | NWS: effect with prolonged exposure or activity |
|---|---|---|
| under 80°F | none | — |
| 80–89°F | CAUTION | Fatigue possible |
| 90–102°F | EXTREME CAUTION | Heat stroke, heat cramps or heat exhaustion possible |
| 103–124°F | DANGER | Heat cramps or exhaustion likely; heat stroke possible |
| 125°F and up | EXTREME DANGER | Heat stroke highly likely |

**Sea-temperature risk.** The sea temperature carries a short note about the risk to someone who ends up in the water without a survival suit. It is a note, never a warning word: seas in the north are around 48–56°F all year, so a word would show every day and stop being noticed. The levels are our reading of the NWS cold-water page (gasping can start in water as warm as 77°F; cold shock at 50–60°F can be as dangerous as at 35°F) and the survival times in NOAA's U.S. Coast Pilot 7. The NWS has no official levels for sea temperature.

| Sea temperature | Note on the widget | Spoken |
|---|---|---|
| 77°F and up | none | "Sea temperature 78 degrees" |
| 70–76°F | gasp risk | "…, risk of gasping if you fall in" |
| 60–69°F | cold water | "…, cold water: risk of cold shock" |
| 50–59°F | cold shock | "…, cold shock: swimming impossible within minutes" |
| under 50°F | severe cold shock | "…, severe cold shock: swimming impossible within minutes" |

How widgets handle larger text sizes is described under [Larger text in widgets](#larger-text-in-widgets) in the Accessibility section.

## Beach-safety warnings

Widgets show warnings in this order, most important first. The app shows and reads every active alert, including the ones the widgets leave out.

| # | Warning | Shape |
|---|---|---|
| 1 | Tsunami Warning, Advisory, Watch | ⬣ ▲ ■ by type |
| 2 | Sneaker waves (found in the text of Beach Hazards Statements and other alerts; there is no "Sneaker Wave" alert type) | red ▲ |
| 3 | Beach Hazards Statement | ■ |
| 4 | Coastal Flood Warning, High Surf Warning | ⬣ |
| 5 | Hurricane Force Wind, Storm, Gale and High Wind Warnings | ⬣ |
| 6 | Harbor bar restricted or closed (bars within 40 nautical miles (nm), report under 24 hours old) | ⬣ closed, ▲ restricted |
| 7 | Rip Current Statement | ■ |
| 8 | Then advisories (Coastal Flood, High Surf), watches and statements | ▲ / ■ |

Small Craft Advisory, Hazardous Seas and every other alert type (including county and fire-weather-zone alerts) appear in the app and the spoken summaries, and Small Craft Advisory and Hazardous Seas also on the Sea widgets, but not on the Beach widget.

## Rules the app uses

| Rule | Definition | Notes |
|---|---|---|
| ROUGH | Dominant period (s) ÷ wave height (ft) **under 2**, or wave height **over 8 ft** | A boater's rule of thumb (BD Outdoors). It measures risk to boats, not to people on the beach. Wind gusts never trigger it. Shown on the Sea widgets and in "Right now", not on the Beach widgets (where the ratio turns red instead). |
| DPD÷WVHT ratio | Dominant period ÷ wave height | Low is rough. Sneaker waves come from the opposite condition (long-period swell, a high ratio), so a "good" ratio does not mean the beach is safe. |
| Daylight minus tide | A low tide of **−2.0 ft or lower while the sun is above the horizon**, searching 3 months ahead | For tide-pool planning. Shown when there are no warnings, and always in the app. |
| Old data | Readings **3 hours or more** old | Dimmed on widgets and said in words when spoken. Opening a location with old data announces it once. |
| Sneaker-wave run-up index | Period × √height, for the swell (from the swell buoy) and the whole sea | **Experimental and not official.** It rises with long-period swell, when sneaker waves happen. It has no thresholds yet and never replaces an NWS alert. With the run-up index log turned on in About (off by default), each refresh is logged on the device for comparison with NWS alerts. |

## Your boat

Set your boat once, in Add Location or in the Boat guide's "Change…"; it applies to every location and every widget. Choose a typical size or enter exact figures (editing any figure switches to Custom). It is stored on the device only.

| Preset | Length | Beam | Displacement |
|---|---|---|---|
| Dinghy / kayak | 12 ft | 4.5 ft | 250 lb |
| Daysailer | 20 ft | 7 ft | 2,000 lb |
| Cruiser | 30 ft | 10 ft | 9,000 lb |
| Bluewater cruiser | 45 ft | 13.5 ft | 28,000 lb |
| Large sailing yacht | 80 ft | 19 ft | 110,000 lb |

**Wave check** (Waves widgets and the Boat guide). The largest wave is about 1.86 × the significant wave height (WVHT): the biggest of roughly 1,000 waves, 2–3 hours at sea. In model tests at Southampton University after the 1979 Fastnet race (Claughton and Handley 1984), a breaking wave 30% of a yacht's length capsized some of the boats tested, and one 60% of the length capsized all of them.

| Largest wave as a share of your boat's length | Status |
|---|---|
| under 30% | OK |
| 30% to 59% | CAUTION |
| 60% and over | DANGER |

"need ≥ N ft" is the boat length at which the largest wave is 30%. The widgets use height alone, because waves can break near shore whatever the offshore buoy says. The app's Boat guide adds the National Data Buoy Center's (NDBC) wave steepness (whether breaking is likely), the forecast peak over 24 hours, the International Maritime Organization (IMO) following-sea band (MSC.1/Circ.1228: wave length 0.6–2.3 × boat length, wave length = 5.12 × period² ft) and the capsize screening value (beam ÷ (displacement ÷ 64)^⅓, 2.0 or less for offshore; US Sailing/Society of Naval Architects and Marine Engineers (SNAME) 1985), with links to the sources.

**Gust check** (Wind widgets). It is meant to help sailors decide, before setting out, how much sail to carry when the strongest forecast gust arrives:

| Word | Meaning | Sails |
|---|---|---|
| REEF | The gusts would overpower the boat under full sail. | Reef the mainsail (lower it partway and tie it down to make it smaller) and roll in part of the headsail (jib or genoa). |
| LOWER SAILS | The gusts are too strong even for a reefed mainsail. | Take the mainsail down and use only a small storm jib or a scrap of headsail, or motor. |
| DANGER | Gale force for a boat of this size. | Stay in port. If already out, head for shelter. |

There is no capsize research for wind like the Southampton tests for waves, so these are seamanship rules of thumb, anchored on a 30 ft cruiser reefing at about 18 kt, lowering sail at 27 kt and staying in port at gale force, 34 kt. Heeling force grows with gust² × length³ and stability with length⁴, so each limit scales with √(length ÷ 30); custom boats use the same formula. The word uses the forecast's highest gust in the next 24 hours.

| Boat | REEF from | LOWER SAILS from | DANGER from |
|---|---|---|---|
| Dinghy / kayak 12 ft | 11 kt | 17 kt | 22 kt |
| Daysailer 20 ft | 15 kt | 22 kt | 28 kt |
| Cruiser 30 ft | 18 kt | 27 kt | 34 kt |
| Bluewater cruiser 45 ft | 22 kt | 33 kt | 42 kt |
| Large sailing yacht 80 ft | 29 kt | 44 kt | 56 kt |

These are rules of thumb from research on sailing yachts, not a safety rating. Seamanship, boat design, crew and the bar report matter more.

## The app

Each location's page reads top to bottom, everyday information first and technical detail last:

| # | Section | What it shows | Read aloud |
|---|---|---|---|
| 1 | Right now | Alert names, then one line each for the beach's current weather, seas, sea temperature, tide and wind. Every row opens a screen with the details | Yes |
| 2 | Widgets | Every widget, as it looks on this device, largest sizes first (extra-large first on iPad and Mac; Top Shelf cards on Apple TV). A link under each opens its details screen, and "... more widgets" opens Beach Glance and Beach Value (not on Apple TV) | No (repeats Right now) |
| 3 | Boat guide (sailing yachts) | A line that opens its own screen: your boat's status and the research behind it (experimental) | On its own screen |
| 4 | Buoy readings | A line that opens its own screen: every reading from the wave buoy, wind station and swell buoy | On its own screen |
| 5 | Data sources | The stations, zones and bar used, with links | Yes |
| 6 | Override sources | Choose a different tide station, buoy or zone | No |
| 7 | Problems | Only when a data source failed | No |

**The screens behind "Right now".** Each has its own speaker button and ends with an explanation:

| Row | What its screen shows |
|---|---|
| An alert | The full NWS text, verbatim; this location's notifications; what the alert means (for some alert types) and where it ranks in the widgets' order |
| No active alerts | This location's notifications (not on Apple TV) |
| A restricted or closed bar | The Coast Guard's bar report, notifications, and what restricted and closed mean |
| Beach | The current temperature, wind and weather from the nearest airport weather station (checked whenever you open the location, and every 30 minutes while it stays open; a reading under 2 hours old, else "no current weather"), then the **Detailed Beach Forecast**: NWS's 7-day forecast for the location, verbatim (mph and °F), linked to its [forecast.weather.gov](https://forecast.weather.gov) page |
| Seas | The wave graph, the **Detailed Marine Forecast** (the marine zone's NWS forecast, verbatim), every wave reading, what ROUGH means, the DPD÷WVHT ratio and the sneaker-wave run-up index with its log (both experimental) |
| Sea | Sea temperature over the last 24 hours and what each note means |
| Tide | The tide graph, the next four tides, and **Tide Pool Planning**: each daylight minus tide in the next 3 months ("Ideal tides will be −2.2 ft during daylight hours on May 27, 2026 at 10:27", with the window it stays at −2 ft or lower with the sun up), or "No tides ≤ −2.0 ft during daylight within the next 3 months. Maybe consider dock fouling instead." |
| Wind | The wind graph, the strongest gust forecast, and when to reef, lower sails or stay in port for your boat |

**The screens behind the widgets.** Each shows the widget, its details, what the widget shows, and what it is for and how to add it, with its own speaker button. Small and medium widgets stay at the top while the details scroll; larger ones do too up to 100% text with the screen upright.

| Widget | Details on its screen |
|---|---|
| Beach | Every alert's full text; the tides with their dates (the previous high and low, the next ten, and the three lowest and three highest in the next 3 months); Tide Pool Planning, the sneaker-wave run-up index |
| Sea | Detailed Marine Forecast, Detailed Beach Forecast, buoy readings, boat guide |
| Sea Weather | Detailed Beach Forecast |
| Sea Wind | Detailed Marine Forecast, and your boat's gust levels |
| Sea Waves | Detailed Marine Forecast, the DPD÷WVHT ratio, boat guide |

**Right now** example:

| | |
|---|---|
| Beach | 48°, 8 mph, Clear |
| Seas | **ROUGH** 6.2 ft every 9 s |
| Sea | 56°F · cold shock |
| Tide | 5.9 ft falling · low 18:15, 2.8 ft |
| Wind | NW 15 kt, gusts 22 |

**NOAA's text is shown verbatim.** Alert, statement and forecast text and NDBC's field names are exactly as published; only formatting and color are changed.

**Read aloud.** The speaker button beside Refresh reads the page in the order above, using the voice and speed from Settings › Accessibility › Spoken Content. The part being read is outlined and the page scrolls with the words, through long sections too. An alert's full text is read from its own screen. Floating buttons appear: **⏮** back, **Pause** (it becomes **Resume**), **■** to stop and **⏭** forward. Forward skips to the next section (on a details screen, each box is a section); back returns to the start of the section, or to the one before when pressed in its first 3 seconds. On Apple TV, the remote's Play/Pause button starts, pauses and resumes it, and the screensaver stays off while reading or paused (a switch in About turns this off); headphone buttons, CarPlay, Control Center and the Lock Screen can pause, resume and skip too. The buttons are hidden while VoiceOver is on.

**Place names.** Read aloud and VoiceOver say Oregon place names the local way: Depoe Bay "DEE-poh", Yaquina "ya-KWINN-ah", Yachats "YAH-hots", Siletz "suh-LETS", Coquille "co-KEEL", Siuslaw "sigh-YEW-slaw" and others. Siri and notifications use the voice's own pronunciation.

**New-alert sound and vibration.** While the app is open, a refresh that finds an alert you haven't been told about gives this feedback once per alert and location (on by default; switch it off in About and Disclaimers):

| What happens | iPhone and iPad | Mac | Apple TV |
|---|---|---|---|
| New red alert (tsunami, sneaker waves, any Warning) or bar **closed** | Strong vibration and an alert sound | Alert sound | Nothing |
| New advisory, watch or statement, or bar **restricted** | One light vibration | Nothing | Nothing |

Silent mode is respected, and VoiceOver announces each new alert ("New alert: Gale Warning, from 17:00 until tomorrow at 11:00").

The **Boat guide**, **DPD÷WVHT ratio** and **sneaker-wave run-up index** sections are marked "EXPERIMENTAL AND NOT OFFICIAL! Please share feedback." — feedback is welcome through [Support](#support).

## Siri

Ask on iPhone, iPad, Mac, AirPods or in CarPlay. Siri answers out loud and shows the same words:

| Say | Report |
|---|---|
| "Hey Siri, beach report in Beach and Sea" | The Beach widget's report: every alert, seas, run-up index, ratio, wind, tide |
| "Hey Siri, waves report in Beach and Sea" | The Sea Waves report |
| "Hey Siri, wind report in Beach and Sea" | The Sea Wind report |
| "Hey Siri, weather report in Beach and Sea" | The Sea Weather report |
| "Hey Siri, sea report in Beach and Sea" | Every alert, then the Sea report (waves, wind and weather) |
| "Hey Siri, beach report for Southbeach in Beach and Sea" | The Beach report for a saved location by name |

**Which beach.** Siri uses your location to find the nearest beach, saved or not, and starts with it: "Nearest beach: Southbeach, 3 miles away." A beach that isn't saved yet is added to your locations, so its widgets can show it too. If your location isn't available, Siri uses the location you last opened ("Couldn't get your location. Southbeach, the last one you opened."). It loads fresh data first, waiting up to 12 seconds, then uses saved data.

## Alert notifications

When a refresh finds a new alert at one of your saved locations, Beach and Sea sends a notification: the location's name, then the alert in the same words as read aloud ("Sneaker waves, from a Beach Hazards Statement, until tomorrow at 2:55 PM."). Each alert notifies once. Alerts already in effect when you allow notifications or add a location don't notify; they're in the app, the widgets and Siri's report. Tapping a notification opens that location.

Choose which alerts notify in **Settings › Apps › Beach and Sea** on iPhone and iPad, or in **About and Disclaimers** on the Mac:

| Choice | Warnings (red alerts, sneaker waves, bar restricted or closed) | Advisories | Watches and statements |
|---|---|---|---|
| Warnings urgent, advisories quiet (default) | Time Sensitive, with sound | Quiet notification | None |
| Every alert urgent | Time Sensitive, with sound | Time Sensitive, with sound | Time Sensitive, with sound |
| Warnings only | Time Sensitive, with sound | None | None |

Time Sensitive notifications get through Focus modes, and Siri can announce them on AirPods and in CarPlay. Notifications come from your device; there's no server. They're checked when the widgets refresh (about every 30 minutes) and when iOS gives the app background time, so they can arrive some minutes after NWS posts an alert.

**One location at a time.** Press and hold an alert notification for **Pause Southbeach for 24 hours** or **Turn off Southbeach alerts**. A paused or turned-off location sends no notifications at all; the app and widgets still show its alerts, and alerts that began meanwhile don't notify when it resumes. The screen behind each alert in "Right now" (or behind "No active alerts") shows the location's state with a button: "Notifications on for this location" (Turn off), "Notifications paused until Tue 6:40 PM" (Resume) or "Notifications off for this location" (Turn on). iOS's own "Mute" options in the same menu mute the whole app.

## Apple TV

The Apple TV app has every section of the location page in the same order, with Top Shelf cards in place of the widgets, each with its own details screen. Each block can be selected with the remote, and VoiceOver reads each block in order. The **Top Shelf** row (when Beach and Sea is in the top row of the Home Screen) shows each location's Beach card and Sea card side by side ("Southbeach · Beach", "Southbeach · Sea"); select one to open that location. The Apple TV redraws the row when it chooses; highlighting Beach and Sea in the top row for a few seconds prompts it.

## Data sources

All data is public and comes from NOAA:

- **Tide predictions:** NOAA Center for Operational Oceanographic Products and Services (CO-OPS), [tidesandcurrents.noaa.gov](https://tidesandcurrents.noaa.gov)
- **Buoys and coastal stations:** NOAA National Data Buoy Center (NDBC), [ndbc.noaa.gov](https://www.ndbc.noaa.gov)
- **Alerts, forecast zones and forecasts:** NOAA National Weather Service, [weather.gov](https://www.weather.gov)
- **Bar reports:** NWS Portland and the US Coast Guard, [weather.gov/pqr/allbars](https://www.weather.gov/pqr/allbars)

| What | Source | Refresh |
|---|---|---|
| Tide predictions | CO-OPS (6-minute for reference stations; high and low only, cosine-interpolated, for subordinate stations); 36 hours back to 48 ahead kept for the graph | 12 h |
| Buoys | NDBC real-time readings, spectral data (swell and wind waves) and derived wind speed at 10 m and 20 m above sea level; 48 hours kept for graphs, including swell height and period for the run-up index | 30 min |
| Sea forecast | NWS grid forecast at the wave buoy's position: wave height and period, wind, gusts, direction, air temperature, heat index, apparent temperature (feels like), chance of rain and thunder, visibility and the weather type (for fog). The grid has no pressure or sea-temperature forecast. | 1 h |
| Weather station | NWS observations from the nearest airport weather station within 25 nm of the beach (e.g. Newport, KONP): whether it rained and the visibility, for past rain and fog on the Weather graph. Rain amounts are often missing, so only "rained" is shown. Also the current temperature, wind and weather in "Right now". | 1 h; current weather in the app 30 min and on opening |
| Nearest stations | NDBC active stations: the wave buoy is the nearest with wave height and period in the last 6 hours; the wind station the nearest reporting both wind and gusts, unless it is more than 20 nm farther than the nearest with wind alone (then the nearest with either) | 24 h |
| Alerts | NWS active alerts for the marine zone and the shore zone (beach alerts are issued for land zones); the app also checks county and fire-weather zones | 30 min |
| Marine forecast text | NWS zone forecast | 30 min |
| Model forecasts | NOAA GFS mean sea-level pressure (every 3 h) and WaveWatch III swell height and period (hourly) at the wave buoy, from NOAA CoastWatch ERDDAP (served by the Pacific Islands Ocean Observing System, PacIOOS) | 1 h |
| Beach forecast text | NWS 7-day forecast for the location's position (api.weather.gov/points), the same text as forecast.weather.gov's MapClick page | 30 min |
| Bar status | NWS Portland bar report (Washington to central California; NWS says it may go away) | 30 min |

The tide station is the nearest one, but each mile a station sits inland (up a river, where tides run late and small) counts as three more, to prioritize tide stations near the open ocean. Every source can be overridden per location in the app.

## Support

- Email: [BeachAndSea@gluck.cc](mailto:BeachAndSea@gluck.cc)
- Report a problem or suggest a feature: [GitHub issues](https://github.com/calvingluck/BeachAndSea/issues)
- Source code (MIT license): [github.com/calvingluck/BeachAndSea](https://github.com/calvingluck/BeachAndSea)

## Privacy

Beach and Sea collects nothing: no account, tracking, ads or analytics. Your locations and boat stay on your device. The optional diagnostic and run-up index logs (off unless you turn them on in About) stay on your device unless you share them. Read the [privacy policy](https://calvingluck.github.io/BeachAndSea/privacy.html).

## Disclaimers

- **Not official.** Beach and Sea is not affiliated with or endorsed by NOAA or the National Weather Service. It shows their public data; it is not a source of official warnings.
- **Not for navigation.** Tide times and heights are predictions. Conditions at your beach can differ from the nearest buoy, tide station or forecast point.
- **Data can be late, missing or wrong.** Buoy readings get only automated checks before they are published, and stations go offline.
- **Always check official sources.** Read the National Weather Service's alerts, obey beach signs and lifeguards, and check Coast Guard bar reports before crossing a bar. Never turn your back on the ocean.
- **Rules of thumb.** The DPD÷WVHT ratio, the run-up index, the boat guide, the gust words and the sea-temperature notes are rules of thumb from published research, not safety ratings.
- **US coasts only.**
- **No warranty.** The app is provided as is, without warranty of any kind. Use it at your own risk.

## Accessibility

Accessibility was built in before porting to other platforms, because a port copies the gaps. Every spoken word comes from one shared source (`Speech` in TideKit), so VoiceOver, read aloud, Siri, notifications and, later, Android say exactly the same thing, and tests check it word for word.

### Spoken text

| Decision | Example |
|---|---|
| Safety first | Warnings and the bar, then seas, wind, tide, data age |
| Every alert is read, never "and 2 more" | Including alerts the widgets leave out, so drivers and VoiceOver users never have to open the app |
| No acronyms; units in words | "Wave height, 6.2 feet", not "WVHT 6.2 ft" |
| A range says its unit once | "rose from 4.6 to 6.2 feet" |
| Exact times that follow the 12/24-hour setting | "at 18:05" or "at 6:05 PM" |
| Alert titles in plain words | "Sneaker waves, from a Beach Hazards Statement, until …" |
| The ratio in full | "Dominant wave period divided by wave height ratio, 1.44, rough" |
| The run-up index, marked experimental, with its 6-hour change | "Sneaker-wave run-up index, experimental, from swell: 36, up from 25 in the last 6 hours" |
| The run-up forecast | "Forecast run-up index: up to 42 tomorrow at 3:00 AM" |
| The forecast ratio (Waves) | "Forecast ratio: down to 0.9, rough, tomorrow at 1:00 AM" |
| Feels like, rain, fog, thunder (Weather) | "Feels like as low as 50 degrees tomorrow at 2:00 AM. Chance of rain up to 80 percent at 9:00 PM. Fog, visibility under 1 mile, tomorrow from 2:00 AM to 8:00 AM." ("Fog …" alone when the NWS forecast names fog; thunder from 10%) |
| Old data in words | "Buoy readings are 4 hours old and may be out of date" |

Two lengths are used: **full** (read aloud and VoiceOver in the app) and **brief** (widgets and Siri), which leaves out the second tide event, the minus tide and the age of fresh data.

Abbreviations that speech engines misread are spelled out for listening only; the screen still shows NOAA's text exactly:

| On screen | Spoken |
|---|---|
| kt, KT, 15kt | knots |
| nm, NM, 20NM | nautical miles |
| 51m ago, 3h ago | 51 minutes ago, 3 hours ago |
| WSW, NW, N … | west-southwest, northwest, north … |
| 13s, 9 s | 13 seconds |
| 250°T | 250 degrees true |
| hPa | hectopascals |
| mph (beach forecast) | miles per hour |
| NWS, NOAA, NDBC, IMO … in the app's own sentences (never in NOAA's text) | National Weather Service, and so on: the full name every time |

### VoiceOver

| Where | Behavior |
|---|---|
| Each widget | One VoiceOver stop. Beach: the brief summary. Each Sea widget: its own topic, its alerts first, then its status sentence (for example "For your 30 ft cruiser: danger, gusts up to 40 knots at 18:00" or "Heat index: extreme caution, up to 96 degrees at 15:00"). |
| Lock Screen | Beach Glance reads the brief summary; Beach Value reads its one value in words |
| Charts | Audio Graphs: the tide curve and the Sea graphs can be heard as tones |
| App sections | Each section title is a heading, so the rotor can jump between them |
| Right now | One stop per line, using the sentences above |
| New alerts | Announced once while the app is open |
| Apple TV | Every block, heading and label is selectable so VoiceOver reads it in order |

### Color is never the only signal

| Meaning | Shape or words as well as color |
|---|---|
| Warning | Red octagon ⬣ with a dark outline and white glyph |
| Advisory | Orange triangle ▲ |
| Watch or statement | Blue square ■ with "i" (a square, not a circle, so it can't be confused with the octagon) |
| Sneaker waves | Red triangle |
| Bar | Octagon when closed, triangle when restricted |
| High and low tide | ▲ and ▼, in tide lists and on the chart |
| Minus-tide line | Labeled "−2 ft" |
| Graph lines | ○ markers for DPD and air, ▲ for gusts, ▼ and dash-dot for feels like, ◆ for the run-up index, ■ for the ratio; dotted APD, wind speed at 10 m and 20 m above sea level, and pressure; dashed forecast; a key on the large Sea widgets |
| Two scales on one graph | The tide scale says "ft"; the run-up scale is plain numbers on the right |
| Rough ratio | The zone below 2 is shaded and also marked by a dashed line labeled "rough below 2" |
| Small-widget warnings | The type is in the words ("GALE WARNING", "RIP CURRENT STMT") |
| ROUGH, boat status, severity | Marked for tinted and clear Home Screens and StandBy |

Every shape has a dark outline so it survives red color filters, and light mode uses darker secondary text and a deeper teal for reading in sunlight.

### Text size

- The app has no text-size limit. At accessibility sizes, labels move above their values, names and times wrap instead of squeezing, and the "Right now" ROUGH badge sits above its numbers.
- Widgets are capped so text still fits: small widgets at the largest standard size, medium and larger at Accessibility 2. Within that, they shrink or page as described below.
- Widget previews in the app are drawn at the device's real widget sizes.

### Larger text in widgets

Widgets have a fixed size, so larger text can't simply make them taller. Above the default size, a widget that runs out of room splits into pages instead of cutting anything off: tap the page number ("1/2") in the bottom-right corner to see the next page. Widgets go back to page 1 after 10 minutes.

On the small widgets, and on the medium Sea widgets above the default size, page 1 is the graph with the symbol of the most important alert (the same shape and color as in the alert lists), so you can see at a glance that there is one. The alerts' names come on the last page: as many as fit, then "+2 more". The medium Beach widget names its most important warning on page 1. Tapping any widget opens the app, which lists every alert.

The widgets are designed for text sizes up to 135%, the largest size without Larger Accessibility Sizes. Above that they still show everything, a few values per page, but they aren't laid out for those sizes.

| Text size | Small and medium Beach | Large and extra-large Beach | Sea widgets |
|---|---|---|---|
| Default (100%) | Small: two pages, or three with warnings (see the small Beach widget above). Medium: one page; on narrow phones (iPhone SE) it's drawn up to 18% smaller rather than paging. | One page | One page |
| One and two sizes larger (about 110–120%) | Small: page 1 the graph with the warning symbol and the tide times that fit; then the other tide times; then waves and wind; then the warnings. Medium: page 1 the graph with the most important warning, "+N more" and the tide times that fit; page 2 the other tide times and Air and Sea. Warning names switch to mixed case, which is narrower. | One page at 110%. At 120%: page 1 tide chart, tide times and warnings; page 2 the buoy readings. The iPad mini's shorter widget uses two pages from 110% rather than squash the chart. | Small and medium: page 1 is the graph, as large as possible, with one row of values ("HT 6.2 ft DPD 9 s Ratio 1.44", as many as fit) and the alert symbol; page 2 the place name, the other values and, on the medium widgets, the buoy and the key; then the status word and the alerts. Small widgets take two or three pages, medium three; text is measured so nothing is cut off. The small Weather widget shows the range as "24 h 46–50°F". Large Sea: from 120%, two pages: the three graphs with their two main values, then the other values, the key and the boat check. Extra-large Sea (iPad): at 110%, two pages: the graphs with the readings, then the boat check and key. |
| Largest standard size (about 135%) | Small: as at 120%. Medium: the graph page, then the tide times and the seas on large-text pages | Two pages, as at 120% | Small and medium: as above. Large Sea: two pages, as at 120% (the key goes if it doesn't fit). Large Sea Waves, Wind and Weather, from 120%: page 1 the graph; page 2 the status word and every alert, then the boat or gust check and the values where they fit; a third page at 135% with three or more alerts (the check and values) or with more than four alerts. Extra-large Sea: from 120%, three pages: the three graphs side by side, the readings, then the boat check and key. Accessibility sizes: each graph's values, then its chart |
| Accessibility sizes | Large-text pages, capped as described above | Large-text pages | Small and medium: as above. Large: large-text pages |

On large-text pages, a warning already in effect shows no time; one starting later shows its start time today, or its start day.

### Other

| Feature | Decision |
|---|---|
| Voice Control | Buttons answer to their names and common alternatives: "Next page" or "More" (widget page number), "Reload" or "Update" (Refresh), "Add" (Add Location), "About", "Info" or "Disclaimers", "Change boat" or "Boat settings", "Apply overrides" or "Save", "Read aloud" |
| Read aloud | For listeners who don't use VoiceOver; hidden while VoiceOver is on |
| Sound and vibration | Distinct patterns for red alerts and bar closures versus advisories (see [The app](#the-app)) |
| Bold Text | Tested on the largest text size; layouts hold |

## For developers

The app is **Beach and Sea** on the device. In Xcode the project, scheme and most targets are named `Sea`; the Apple TV Top Shelf target is `BeachAndSeaTopShelf`, and the Top Shelf opens locations with `beachandsea://location?id=…` links. The GitHub repository is `BeachAndSea`.

Requirements: iOS and iPadOS 17+, macOS 14+, tvOS 18+. Xcode 16 or later.

### Setup

1. Open `Sea.xcodeproj` in Xcode.
2. Xcode → Settings → Accounts → **+** → Apple ID. A free account works; you'll get a "Personal Team".
3. For each target (Sea, SeaWidgetExtension, BeachAndSeaTopShelf): Signing & Capabilities → Team → your team.
4. Run the **Sea** scheme on an iPhone, an iPad, "My Mac" or an Apple TV. Add a location, then add the widgets and pick the location with *Edit Widget*.

IDs: the app is `cc.gluck.sea`, the widget `cc.gluck.sea.widget`, the Top Shelf `cc.gluck.sea.topshelf`, and the App Group `group.cc.gluck.sea`. The group is set in `Config/*.entitlements` and `SharedStore.appGroup`; the app, widgets and Top Shelf share locations and cached data through it. On macOS 14 the group must be Team-ID-prefixed (`ABCDE12345.cc.gluck.sea`); macOS 15+ accepts `group.` IDs. With a free account, apps on iPhone stop launching after 7 days; run again to renew.

### Layout

```
Sea/                    App: locations, Right now, sections, read aloud, alert feedback, boat guide, overrides,
                        Siri (BeachReport), alert notifications, Settings.bundle (the notification choice)
SeaWidget/              Widget extension: 7 widget kinds, timeline provider (one shared refresh per location),
                        location, value and next-page intents
TopShelf/               Apple TV Top Shelf extension: a Beach and a Sea card per location
Config/                 Entitlements (per platform) and Info.plists
Packages/TideKit/
  Sources/TideKit/      Data and rules, no UI: API clients, parsers, Speech (all spoken text), Topics,
                        warnings, boat math, shared store
  Sources/TideUI/       SwiftUI views shared by the widgets, the app previews and the Top Shelf
  Tests/                Offline tests (spoken text word for word), render tests and mockups
_config.yml, privacy.md  The website (GitHub Pages from the repo root): this README is its home page
AppStore/metadata.md    App Store listing text
Tools/                  make_coast.py (needs shapely), make_icons.py (needs Pillow)
.claude/skills/         The /accessibility skill: process and lessons learned
```

### Data endpoints

| What | Endpoint |
|---|---|
| Tides | `api.tidesandcurrents.noaa.gov/api/prod/datagetter` (retries once on a spurious "No Predictions data") |
| Buoys | NDBC `data/5day2/{id}_5day.txt` and `.spec` (the 45-day `data/realtime2/{id}.txt` and `.spec` when those are missing or empty), `data/derived2/{id}.dmv`, `activestations.xml` (`MM` means missing) |
| Forecast grid | `api.weather.gov/points/{lat},{lon}` → `forecastGridData`; `validTime` is an ISO start plus a duration |
| Alerts | `api.weather.gov/alerts/active` by zone |
| Bars | `weather.gov/source/pqr/barcams/AllBars.xml` (coordinates are hand-entered in `Bar.all`) |

NWS asks for a User-Agent with the app name and a contact; it is set in `HTTPClient.defaultUserAgent`. NOAA data is public domain; NOAA and NWS logos are trademarks and are not used.

### Tests

```sh
cd Packages/TideKit
swift test                                              # offline tests
LIVE=1 swift test --filter LiveTests                    # the real services
RENDER_DIR=/tmp/render swift test --filter RenderTests  # PNGs of every widget size (macOS ignores text size)
TEST_RUNNER_RENDER_DIR=/tmp/render xcodebuild test -scheme TideKit-Package \
  -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:TideUITests   # with Dynamic Type
```

Debug builds accept launch options for simulator testing: `-seedLocation <lat> <lon> <name>` adds and opens a location, `-scrollTo <0…1>` opens the page part way down, `-openBoatEditor` opens the boat dialog, `-readAloud` starts reading, `-pauseAfter <s>` presses Pause after that many seconds, and `-noPermissionPrompt` skips the notification permission request (for screenshots).

### Notes

- Raise `CURRENT_PROJECT_VERSION` whenever widget kinds or names change: the macOS widget gallery caches descriptions per build number.
- `BeachWarning.Kind` raw values are saved in cached data; never change one. Order comes from declaration order.
- Formatted times contain a narrow no-break space before AM/PM; `Speech` replaces it with a plain space so spoken text matches everywhere.

## License

MIT. See [LICENSE](LICENSE).
