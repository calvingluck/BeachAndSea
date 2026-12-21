"""Test (not app code): every run, in daylight, saves one frame from each beach webcam and logs the buoy,
the tide and Tools/breaking_distance.py's estimate for that beach, to compare later with where the waves
are seen breaking (user's idea, December 18, 2026).

Frames belong to the camera owners: they stay in images/ (gitignored), never in the repo, app or website.
Needs yt-dlp (finds YouTube streams) and ffmpeg (saves one frame); snapshot cameras need neither.
Run by the launchd agent cc.gluck.sea.webcams every 30 minutes; by hand:
  <venv>/bin/python3 -I Tools/webcam_breaks.py [--force]   (--force: also at night)
Output: images/webcams/<camera>/YYYY-MM-DD_HHMM.jpg and images/webcams/log.csv
"""
import csv, datetime, importlib.util, json, math, os, subprocess, sys, time, urllib.request
from pathlib import Path

sys.dont_write_bytecode = True  # no __pycache__ in Tools/
ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "images" / "webcams"
spec = importlib.util.spec_from_file_location("bd", ROOT / "Tools" / "breaking_distance.py")
bd = importlib.util.module_from_spec(spec); spec.loader.exec_module(bd)

CAMERAS = [  # id, source, lat, beach start lon (above the tide), azimuth out to sea, buoy, tide station
    # source: video = YouTube live id; hls = .m3u8 stream; snapshot = still-image URL (redirects followed)
    dict(id="chinook_winds", video="XzT1aQ-YLeg", lat=44.9935, lon=-124.0130, az=270, buoy="46050", tide="9435380"),
    # Seaside (YouTube 0gkDCyID4qg) dropped December 20, 2026: it looks south along the beach (user).
    dict(id="spanish_head", hls="https://d237lhmlzpreh2.cloudfront.net/KATUB/CoastSkyCam/m3u8/KATUB-CoastSkyCam_live.m3u8",
         lat=44.9478, lon=-124.0235, az=270, buoy="46050", tide="9435380"),
    dict(id="otter_crest_1", snapshot="https://g1.ipcamlive.com/player/snapshot.php?alias=iaoccamera1",
         lat=44.7525, lon=-124.0649, az=270, buoy="46050", tide="9435380"),
    dict(id="otter_crest_2", snapshot="https://g1.ipcamlive.com/player/snapshot.php?alias=iaoccamera2",
         lat=44.7525, lon=-124.0649, az=270, buoy="46050", tide="9435380"),
]
YT_DLP = os.environ.get("YT_DLP") or str(Path(sys.executable).parent / "yt-dlp")
FFMPEG = "/opt/homebrew/bin/ffmpeg"
FIELDS = ["time_utc", "camera", "frame", "buoy", "wvht_ft", "dpd_s", "buoy_time_utc", "tide_ft_mllw",
          "breakers_ft", "surf_zone_ft", "largest_surf_zone_ft", "textbook_ft", "reef_breaks_ft", "error"]

def sun_elevation(lat, lon, t):
    """Degrees above the horizon (NOAA's simple formula; good to a fraction of a degree)."""
    d = (t - datetime.datetime(2000, 1, 1, 12, tzinfo=datetime.timezone.utc)).total_seconds() / 86400
    g = math.radians((357.529 + 0.98560028 * d) % 360)
    q = (280.459 + 0.98564736 * d) % 360
    L = math.radians(q + 1.915 * math.sin(g) + 0.020 * math.sin(2 * g))
    e = math.radians(23.439 - 0.00000036 * d)
    dec = math.asin(math.sin(e) * math.sin(L))
    ra = math.degrees(math.atan2(math.cos(e) * math.sin(L), math.cos(L)))
    gmst = (18.697374558 + 24.06570982441908 * d) % 24
    ha = math.radians((gmst * 15 + lon - ra + 540) % 360 - 180)
    la = math.radians(lat)
    return math.degrees(math.asin(math.sin(la) * math.sin(dec) + math.cos(la) * math.cos(dec) * math.cos(ha)))

def grab(cam, path):
    path.parent.mkdir(parents=True, exist_ok=True)
    if "snapshot" in cam:
        req = urllib.request.Request(cam["snapshot"], headers={"User-Agent": "Mozilla/5.0"})
        with urllib.request.urlopen(req, timeout=60) as r:
            data = r.read()
        if not data.startswith(b"\xff\xd8"):
            raise RuntimeError("snapshot is not a JPEG (camera offline?)")
        path.write_bytes(data)
        return
    if "hls" in cam:
        src = cam["hls"]
    else:
        url = subprocess.run([YT_DLP, "-g", "-f", "best[height<=1080]", f"https://www.youtube.com/watch?v={cam['video']}"],
                             capture_output=True, text=True, timeout=120).stdout.strip().splitlines()
        if not url:
            raise RuntimeError("no stream address (camera offline, or yt-dlp needs an update)")
        src = url[0]
    subprocess.run([FFMPEG, "-loglevel", "error", "-y", "-i", src, "-frames:v", "1", "-q:v", "3", str(path)],
                   check=True, timeout=120)

def cached_profile(cam):
    """The seabed line doesn't change: fetch it from NOAA once and keep it."""
    f = OUT / f"profile_{cam['id']}.json"
    if f.exists():
        return json.loads(f.read_text())
    prof, _ = bd.profile(cam["lat"], cam["lon"], cam["az"])
    OUT.mkdir(parents=True, exist_ok=True)
    f.write_text(json.dumps(prof))
    return prof

def estimate(cam, row):
    r = bd.buoy(cam["buoy"])
    if not r:
        raise RuntimeError(f"buoy {cam['buoy']} has no recent wave reading")
    h0, t, when = r
    mllw, water, _ = bd.tide_navd88(cam["tide"])
    hb, db = bd.breaker(h0, t)
    _, hb2db = bd.breaker(1.86 * h0, t)
    shore, dist = bd.map_estimate(cached_profile(cam), water)
    surf, reefs = dist(db)
    surf2, _ = dist(hb2db)
    A = 0.21 * 0.2 ** 0.48
    ft = lambda m: "" if m is None else round(m * bd.FT)
    row.update(wvht_ft=round(h0 * bd.FT, 1), dpd_s=t, buoy_time_utc=f"{when:%Y-%m-%d %H:%M}",
               tide_ft_mllw=round(mllw * bd.FT, 1), breakers_ft=round(hb * bd.FT, 1), surf_zone_ft=ft(surf),
               largest_surf_zone_ft=ft(surf2), textbook_ft=ft((db / A) ** 1.5),
               reef_breaks_ft=" ".join(str(ft(x)) for x in reefs[:2]))

def main():
    force = "--force" in sys.argv
    now = datetime.datetime.now(datetime.timezone.utc)
    log = OUT / "log.csv"
    OUT.mkdir(parents=True, exist_ok=True)
    new = not log.exists()
    with log.open("a", newline="") as fh:
        w = csv.DictWriter(fh, FIELDS)
        if new:
            w.writeheader()
        for cam in CAMERAS:
            if not force and sun_elevation(cam["lat"], cam["lon"], now) < 2:
                continue
            row = dict(time_utc=f"{now:%Y-%m-%d %H:%M}", camera=cam["id"], buoy=cam["buoy"], error="")
            local = now.astimezone()
            frame = OUT / cam["id"] / f"{local:%Y-%m-%d_%H%M}.jpg"
            errors = []
            try:
                grab(cam, frame)
                row["frame"] = str(frame.relative_to(OUT))
            except Exception as e:
                errors.append(f"frame: {e}")
            try:
                estimate(cam, row)
            except Exception as e:
                errors.append(f"estimate: {e}")
            row["error"] = "; ".join(errors)
            w.writerow(row)
            print(row)

if __name__ == "__main__":
    main()
