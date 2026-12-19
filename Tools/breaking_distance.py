"""Test (not app code): estimate how far from the waterline waves break, near Newport, Oregon.

Inputs, all live NOAA data:
  - waves: NDBC buoy WVHT and DPD (latest reading that has them), or --height/--period for a what-if
  - tide:  CO-OPS 9435380 South Beach water level (MLLW), converted to NAVD88 with the station's datums
  - seabed: NOAA NCEI CUDEM 1/9 arc-second (~3 m) elevation map, NAVD88, sampled along a line straight out to sea

Method:
  breaker height  Hb = 0.39 g^(1/5) (T H0^2)^(2/5)          (Komar and Gaughan 1972)
  breaking depth  hb = Hb / 0.78                            (McCowan)
  A) simple:      textbook sandy-beach profile h = A x^(2/3), A = 0.21 d^0.48 (Dean 1991; d = grain size, mm)
  B) map:         walk in from offshore along the CUDEM profile; waves start breaking where depth <= hb
Usage: python3 -I Tools/breaking_distance.py [--buoy 46050] [--height 2.0 --period 12] [--grain 0.2] [--chart out.png]  (the chart needs Pillow)
"""
import json, math, sys, urllib.request, urllib.parse, argparse, datetime

UA = {"User-Agent": "BeachAndSea-breaking-test"}
G = 9.81
GAMMA = 0.78
FT = 3.28084

BEACHES = [  # name, lat, start lon (on the beach above the tide), azimuth of the line out to sea
    ("Agate Beach", 44.6600, -124.0540, 270),
    ("Nye Beach", 44.6400, -124.0600, 270),
    ("South Beach State Park", 44.5950, -124.0600, 270),
]

def get(url, form=None):
    data = urllib.parse.urlencode(form).encode() if form else None
    req = urllib.request.Request(url, data=data, headers=UA)
    with urllib.request.urlopen(req, timeout=60) as r:
        return r.read().decode()

def buoy(station):
    lines = get(f"https://www.ndbc.noaa.gov/data/realtime2/{station}.txt").splitlines()
    head = lines[0].lstrip("#").split()
    for line in lines[2:]:
        f = dict(zip(head, line.split()))
        if f["WVHT"] != "MM" and f["DPD"] != "MM":
            t = datetime.datetime(int(f["YY"]), int(f["MM"]), int(f["DD"]), int(f["hh"]), int(f["mm"]), tzinfo=datetime.timezone.utc)
            return float(f["WVHT"]), float(f["DPD"]), t
    return None

def tide_navd88(station="9435380"):
    q = urllib.parse.urlencode(dict(product="water_level", date="latest", station=station, datum="MLLW",
                                    units="metric", time_zone="gmt", format="json", application="BeachAndSea_test"))
    d = json.loads(get("https://api.tidesandcurrents.noaa.gov/api/prod/datagetter?" + q))
    mllw = float(d["data"][-1]["v"])
    dat = json.loads(get(f"https://api.tidesandcurrents.noaa.gov/mdapi/prod/webapi/stations/{station}/datums.json?units=metric"))
    v = {x["name"]: x["value"] for x in dat["datums"]}
    return mllw, mllw - (v["NAVD88"] - v["MLLW"]), d["data"][-1]["t"]

def profile(lat, lon0, az, length=3000, step=5):
    """Elevations (m, NAVD88) every `step` m along the line."""
    pts = []
    for i in range(0, length // step + 1):
        d = i * step
        dlat = d * math.cos(math.radians(az)) / 111_320
        dlon = d * math.sin(math.radians(az)) / (111_320 * math.cos(math.radians(lat)))
        pts.append((lon0 + dlon, lat + dlat))
    out = []
    for k in range(0, len(pts), 200):
        chunk = pts[k:k + 200]
        geom = json.dumps({"points": [[x, y] for x, y in chunk], "spatialReference": {"wkid": 4326}})
        q = dict(geometry=geom, geometryType="esriGeometryMultipoint", returnFirstValueOnly="true", outFields="Name", f="json")
        d = json.loads(get("https://gis.ngdc.noaa.gov/arcgis/rest/services/DEM_mosaics/DEM_all/ImageServer/getSamples", q))
        vals = {s["locationId"]: float(s["value"]) for s in d["samples"] if s.get("value") not in (None, "NoData")}
        out += [vals.get(j) for j in range(len(chunk))]
    names = {s["attributes"]["Name"] for s in d["samples"] if s.get("attributes")}
    return [(i * step, z) for i, z in enumerate(out)], names

def breaker(h0, t):
    hb = 0.39 * G ** 0.2 * (t * h0 * h0) ** 0.4
    return hb, hb / GAMMA

def map_estimate(prof, water, run=150):
    """Shoreline = first point going seaward below the water. For a breaking depth hb returns
    (surf, shoals): surf = where the beach's surf zone starts (going seaward, the first point after which
    the water stays deeper than hb for `run` m; bar troughs inside the surf zone don't end it);
    shoals = offshore reefs or shoals farther out where the seabed rises to within hb again (their
    seaward edge, where those waves first break)."""
    shore = next((x for x, z in prof if z is not None and z < water), None)
    def dist(hbreak):
        seg = [(x - shore, water - z) for x, z in prof if z is not None and x >= shore]
        surf, i = None, 0
        while i < len(seg):
            if seg[i][1] > hbreak:
                j = i
                while j < len(seg) and seg[j][1] > hbreak:
                    j += 1
                if j == len(seg) or seg[j][0] - seg[i][0] >= run:
                    surf = seg[i][0]; break
                i = j
            i += 1
        shoals, inside = [], False
        for x, d in seg:
            if surf is None or x <= surf:
                continue
            if d <= hbreak and not inside:
                inside, start = True, x
            elif d > hbreak and inside:
                inside = False; shoals.append(x)  # seaward edge
        return surf, shoals
    return shore, dist

def bars(prof, water, shore, within=600):
    """Sandbar crests within `within` m of the waterline: depth minima at least 0.3 m shallower than
    the deepest point in the 150 m landward of them, merged when closer than 100 m."""
    seg = [(x - shore, water - z) for x, z in prof if z is not None and shore <= x <= shore + within]
    out = []
    for i in range(2, len(seg) - 2):
        x, d = seg[i]
        if x > 20 and d == min(s[1] for s in seg[i - 2:i + 3]) and max(s[1] for s in seg[max(0, i - 30):i]) - d >= 0.3:
            if out and x - out[-1][0] < 100:
                if d < out[-1][1]: out[-1] = (x, d)
            else:
                out.append((x, d))
    return out

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--buoy", default="46050")
    ap.add_argument("--height", type=float, help="what-if wave height, m")
    ap.add_argument("--period", type=float, help="what-if period, s")
    ap.add_argument("--grain", type=float, default=0.2, help="sand grain size, mm (Oregon beaches ~0.2)")
    ap.add_argument("--chart")
    a = ap.parse_args()

    if a.height and a.period:
        h0, t, src = a.height, a.period, "what-if"
    else:
        r = buoy(a.buoy)
        if not r:
            sys.exit(f"Buoy {a.buoy} has no recent wave reading; try --buoy 46097 or --height/--period")
        h0, t, when = r
        src = f"buoy {a.buoy}, {when:%b %d %H:%M} UTC"
    mllw, water, tt = tide_navd88()
    A = 0.21 * a.grain ** 0.48

    print(f"Waves: WVHT {h0:.1f} m ({h0*FT:.1f} ft), DPD {t:.0f} s  [{src}]")
    print(f"Tide:  {mllw*FT:.1f} ft MLLW at {tt} UTC (= {water:+.2f} m NAVD88)")
    rows = []
    for label, h in (("typical (WVHT)", h0), ("largest (1.86 x WVHT)", 1.86 * h0)):
        hb, db = breaker(h, t)
        rows.append((label, hb, db, (db / A) ** 1.5))
    print(f"\nA) Simple: textbook sand profile, grain {a.grain} mm (A = {A:.3f})")
    for label, hb, db, x in rows:
        print(f"   {label:22s} breakers {hb*FT:4.1f} ft, break in {db*FT:4.1f} ft of water, ~{x*FT:5.0f} ft out")

    print("\nB) NOAA seabed map (CUDEM), line straight out to sea")
    charts = []
    for name, lat, lon, az in BEACHES:
        prof, tiles = profile(lat, lon, az)
        shore, dist = map_estimate(prof, water)
        if shore is None:
            print(f"   {name}: no waterline found on the line"); continue
        print(f"   {name} ({lat:.3f}):")
        for label, hb, db, x in rows:
            surf, shoals = dist(db)
            st = f"~{surf*FT:,.0f} ft out" if surf is not None else "beyond the map line"
            sh = "".join(f"; offshore reef/shoal breaks ~{x*FT:,.0f} ft out" for x in shoals[:2])
            print(f"      {label:22s} surf zone starts {st}{sh}")
        b = bars(prof, water, shore)
        bt = ", ".join(f"{x*FT:,.0f} ft out ({d*FT:.0f} ft deep)" for x, d in b) or "none on the map"
        print(f"      sandbar crests (map's survey date, not today): {bt}")
        charts.append((name, prof, shore))
    print("   map tiles:", ", ".join(sorted(tiles)))
    if a.chart:
        draw(a.chart, charts, water, rows, A)

def draw(path, charts, water, rows, A):
    from PIL import Image, ImageDraw, ImageFont
    W, H, L, R, T, B = 1400, 300 * len(charts) + 40, 90, 30, 40, 50
    img = Image.new("RGB", (W, H), "white"); dr = ImageDraw.Draw(img)
    try: font = ImageFont.truetype("/System/Library/Fonts/Helvetica.ttc", 20)
    except Exception: font = ImageFont.load_default()
    xmax_ft, zmin_ft = 9000, -80
    for k, (name, prof, shore) in enumerate(charts):
        y0 = T + k * 300; ph = 230
        X = lambda xf: L + (xf / xmax_ft) * (W - L - R)
        Y = lambda zf: y0 + (10 - zf) / (10 - zmin_ft) * ph
        dr.text((L, y0 - 28), f"{name}: seabed (brown), textbook profile (gray), water (blue)", fill="black", font=font)
        for zf in (0, -20, -40, -60):
            dr.line([(L, Y(zf)), (W - R, Y(zf))], fill="#ddd"); dr.text((10, Y(zf) - 10), f"{zf} ft", fill="#555", font=font)
        wl = water * FT
        dr.line([(L, Y(wl)), (W - R, Y(wl))], fill="#3a7bd5", width=2)
        pts = [(X((x - shore) * FT), Y(z * FT)) for x, z in prof if z is not None and -100 <= (x - shore) * FT <= xmax_ft]
        dr.line(pts, fill="#8b5a2b", width=3)
        dean = [(X(xf), Y(wl - A * (xf / FT) ** (2 / 3) * FT)) for xf in range(0, xmax_ft, 20)]
        dr.line(dean, fill="#999", width=2)
        for (label, hb, db, x), col in zip(rows, ("#d62728", "#ff7f0e")):
            dr.line([(L, Y(wl - db * FT)), (W - R, Y(wl - db * FT))], fill=col, width=2)
        for xf in range(0, xmax_ft + 1, 2000):
            dr.text((X(xf) - 20, y0 + ph + 4), f"{xf:,} ft", fill="#555", font=font)
    dr.text((L, H - 30), "Red/orange lines: breaking depth for typical/largest waves. Waves break where the seabed first rises above them.", fill="black", font=font)
    img.save(path)

if __name__ == "__main__":
    main()
