"""Draws the Beach and Sea app icons: a red sailboat on blue waves with tan sand in the foreground, and a person
walking on the sand to the left of the boat, facing right (session 13, user's request).

Writes into Sea/Assets.xcassets:
  AppIcon.appiconset                         iPhone/iPad (1024) and Mac (16–1024, rounded-square shape)
  App Icon & Top Shelf Image.brandassets     Apple TV layered icon (back: sky and sea, middle: waves and
                                             sand, front: sailboat) and the Top Shelf banners (with the name)
Needs Pillow:  python3 Tools/make_icons.py
"""
import json, math, os
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.join(os.path.dirname(__file__), "..", "Sea", "Assets.xcassets")
INFO = {"author": "xcode", "version": 1}
TITLE = "Beach and Sea"
SS = 4  # supersampling for smooth edges

SKY_TOP, SKY_BOTTOM = (120, 200, 240), (175, 225, 248)
SEA_FAR, SEA_NEAR = (24, 96, 168), (40, 128, 200)
WAVE, FOAM = (70, 160, 222), (235, 248, 255)
SAND, SAND_EDGE, WET_SAND = (232, 205, 160), (214, 182, 132), (205, 178, 135)
RED, RED_DARK, RED_LIGHT = (214, 40, 57), (160, 24, 40), (236, 78, 88)
MAST = (70, 50, 45)
WALKER = (52, 44, 58)


def dump(path, obj):
    os.makedirs(path, exist_ok=True)
    with open(os.path.join(path, "Contents.json"), "w") as f:
        json.dump(obj, f, indent=2)


def font(size):
    for p in ["/System/Library/Fonts/SFNSRounded.ttf", "/System/Library/Fonts/SFNS.ttf", "/System/Library/Fonts/Helvetica.ttc"]:
        if os.path.exists(p):
            try:
                return ImageFont.truetype(p, size)
            except OSError:
                pass
    return ImageFont.load_default()


def gradient(d, box, top, bottom):
    x0, y0, x1, y1 = box
    for y in range(int(y0), int(y1)):
        t = (y - y0) / max(1, y1 - y0 - 1)
        d.line([(x0, y), (x1, y)], fill=tuple(round(a + (b - a) * t) for a, b in zip(top, bottom)))


def wave_band(d, w, base, amp, wavelength, phase, color, bottom):
    pts = [(x, base + amp * math.sin(2 * math.pi * x / wavelength + phase)) for x in range(0, w + 8, 4)]
    d.polygon(pts + [(w, bottom), (0, bottom)], fill=color)


def layout(w, h):
    """Positions as fractions; the wide formats move the boat right to leave room for the name."""
    wide = w / h > 1.4
    return dict(horizon=0.42 * h, water=0.62 * h, sand=0.80 * h,
                boat_x=(0.66 if w / h > 2 else 0.5) * w, boat_s=min(w, h) * (0.6 if wide else 0.62))


def draw_back(w, h):
    """Sky and open sea."""
    img = Image.new("RGBA", (w, h))
    d = ImageDraw.Draw(img)
    L = layout(w, h)
    gradient(d, (0, 0, w, L["horizon"]), SKY_TOP, SKY_BOTTOM)
    gradient(d, (0, L["horizon"], w, h), SEA_FAR, SEA_NEAR)
    return img


def draw_middle(w, h):
    """Waves in front of the boat and the sand foreground."""
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    L = layout(w, h)
    s = min(w, h)
    wave_band(d, w, L["water"] + 0.008 * s, 0.018 * s, 0.42 * w, 0.6, WAVE, h)
    wave_band(d, w, L["water"] + 0.075 * s, 0.022 * s, 0.55 * w, 2.2, SEA_NEAR, h)
    # Foam line where the waves meet the beach, then wet and dry sand.
    wave_band(d, w, L["sand"] - 0.03 * s, 0.02 * s, 0.6 * w, 1.3, FOAM, h)
    wave_band(d, w, L["sand"] - 0.012 * s, 0.02 * s, 0.6 * w, 1.3, WET_SAND, h)
    wave_band(d, w, L["sand"] + 0.01 * s, 0.025 * s, 0.9 * w, 0.4, SAND, h)
    wave_band(d, w, L["sand"] + 0.09 * s, 0.015 * s, 0.7 * w, 2.9, SAND_EDGE, h)
    wave_band(d, w, L["sand"] + 0.105 * s, 0.015 * s, 0.7 * w, 2.9, SAND, h)
    return img


def draw_front(w, h):
    """The red sailboat and the walker."""
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    L = layout(w, h)
    S, cx, wl = L["boat_s"], L["boat_x"], L["water"] + 0.02 * min(w, h)
    hull_w, hull_h = 0.62 * S, 0.11 * S
    mast_x, mast_top = cx - 0.02 * S, wl - 0.78 * S
    deck = wl - hull_h * 0.55
    # Sails: a tall mainsail behind the mast and a jib forward of it, two shades of red.
    d.polygon([(mast_x - 0.015 * S, mast_top + 0.03 * S), (mast_x - 0.015 * S, deck - 0.03 * S), (cx - 0.33 * S, deck - 0.03 * S)], fill=RED)
    d.polygon([(mast_x + 0.015 * S, mast_top + 0.06 * S), (mast_x + 0.015 * S, deck - 0.03 * S), (cx + 0.27 * S, deck - 0.03 * S)], fill=RED_LIGHT)
    # Mast.
    d.rectangle([mast_x - 0.012 * S, mast_top, mast_x + 0.012 * S, deck], fill=MAST)
    # Hull: deck line, raked bow and stern, dark boot stripe at the waterline.
    hull = [(cx - hull_w / 2, deck), (cx + hull_w / 2 + 0.04 * S, deck - 0.01 * S),
            (cx + hull_w / 2 - 0.08 * S, wl + 0.02 * S), (cx - hull_w / 2 + 0.06 * S, wl + 0.02 * S)]
    d.polygon(hull, fill=RED)
    d.polygon([(cx - hull_w / 2 + 0.035 * S, wl - 0.02 * S), (cx + hull_w / 2 - 0.055 * S, wl - 0.02 * S),
               (cx + hull_w / 2 - 0.08 * S, wl + 0.02 * S), (cx - hull_w / 2 + 0.06 * S, wl + 0.02 * S)], fill=RED_DARK)
    # The walker, on the dry sand to the left of the boat.
    s = min(w, h)
    draw_walker(d, cx - 0.28 * s, 0.905 * h, 0.22 * s)
    return img


def draw_walker(d, fx, fy, H):
    """A person walking right, as a silhouette: feet at (fx, fy), height H."""
    P = lambda x, y: (fx + x * H, fy + y * H)

    def limb(pts, width):
        pts = [P(*p) for p in pts]
        d.line(pts, fill=WALKER, width=max(1, int(width * H)), joint="curve")
        r = width * H / 2
        for x, y in pts:
            d.ellipse([x - r, y - r, x + r, y + r], fill=WALKER)

    limb([(0.0, -0.46), (-0.07, -0.24), (-0.16, -0.05)], 0.075)   # back leg
    limb([(-0.16, -0.05), (-0.13, -0.02)], 0.06)                   # back toe
    limb([(-0.02, -0.76), (-0.08, -0.61), (-0.12, -0.48)], 0.06)  # back arm
    limb([(0.03, -0.76), (0.0, -0.46)], 0.13)                      # body
    limb([(0.0, -0.46), (0.09, -0.25), (0.15, -0.03)], 0.075)     # front leg
    limb([(0.15, -0.03), (0.21, -0.03)], 0.06)                     # front foot
    limb([(0.03, -0.76), (0.10, -0.62), (0.16, -0.51)], 0.06)     # front arm
    cx, cy, r = *P(0.05, -0.89), 0.075 * H
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=WALKER)                  # head


def scene(w, h, layers=("back", "middle", "front")):
    big = (w * SS, h * SS)
    img = Image.new("RGBA", big, (0, 0, 0, 0))
    for name in layers:
        img.alpha_composite({"back": draw_back, "middle": draw_middle, "front": draw_front}[name](*big))
    return img.resize((w, h), Image.LANCZOS)


def with_title(img):
    """Top Shelf banners: the name on the left, over the sky."""
    w, h = img.size
    d = ImageDraw.Draw(img)
    size = int(h * 0.16)
    f = font(size)
    while d.textbbox((0, 0), TITLE, font=f)[2] > h * 1920 / 720 * 0.45 and size > 10:
        size = int(size * 0.92)
        f = font(size)
    # tvOS shows the middle 1920 × 720 (scaled) of the wide banner and crops its sides, so the name starts
    # 6% inside that visible part (session 13: at 6% of the full width the "B" was cut off).
    visible = h * 1920 / 720
    d.text(((w - visible) / 2 + visible * 0.06, h * 0.12), TITLE, font=f, fill=(255, 255, 255, 255), stroke_width=max(1, size // 30), stroke_fill=(30, 80, 130, 255))
    return img


def mac_icon(size):
    """macOS icons draw their own shape: a rounded square 824/1024 of the canvas with a soft shadow."""
    canvas = 1024 * SS // 4
    body = int(canvas * 824 / 1024)
    art = scene(body, body).resize((body, body), Image.LANCZOS)
    mask = Image.new("L", (body, body), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, body - 1, body - 1], radius=int(body * 0.225), fill=255)
    out = Image.new("RGBA", (canvas, canvas), (0, 0, 0, 0))
    shadow = Image.new("RGBA", (canvas, canvas), (0, 0, 0, 0))
    off = (canvas - body) // 2
    shadow.paste((0, 0, 0, 90), (off, off + canvas // 80), mask)
    out.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(canvas / 100)))
    out.paste(art, (off, off), mask)
    return out.resize((size, size), Image.LANCZOS)


def imageset(path, images):
    os.makedirs(path, exist_ok=True)
    entries = []
    for scale, img in images:
        name = f"image@{scale}.png"
        img.save(os.path.join(path, name))
        entries.append({"idiom": "tv", "scale": scale, "filename": name})
    dump(path, {"images": entries, "info": INFO})


def imagestack(path, w, h, scales):
    layers = [("Front", ("front",)), ("Middle", ("middle",)), ("Back", ("back",))]
    dump(path, {"info": INFO, "layers": [{"filename": f"{n}.imagestacklayer"} for n, _ in layers]})
    for name, parts in layers:
        layer = os.path.join(path, f"{name}.imagestacklayer")
        dump(layer, {"info": INFO})
        imageset(os.path.join(layer, "Content.imageset"), [(f"{s}x", scene(w * s, h * s, parts)) for s in scales])


# iPhone, iPad and Mac
appicon = os.path.join(ROOT, "AppIcon.appiconset")
os.makedirs(appicon, exist_ok=True)
ios = scene(1024, 1024).convert("RGB")  # iOS icons must be opaque; the system rounds the corners
ios.save(os.path.join(appicon, "ios-1024.png"))
images = [{"filename": "ios-1024.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"}]
for pt in [16, 32, 128, 256, 512]:
    for scale in [1, 2]:
        px = pt * scale
        name = f"mac-{pt}@{scale}x.png"
        mac_icon(px).save(os.path.join(appicon, name))
        images.append({"filename": name, "idiom": "mac", "scale": f"{scale}x", "size": f"{pt}x{pt}"})
dump(appicon, {"images": images, "info": INFO})

# Apple TV
brand = os.path.join(ROOT, "App Icon & Top Shelf Image.brandassets")
dump(brand, {"assets": [
    {"filename": "App Icon - App Store.imagestack", "idiom": "tv", "role": "primary-app-icon", "size": "1280x768"},
    {"filename": "App Icon.imagestack", "idiom": "tv", "role": "primary-app-icon", "size": "400x240"},
    {"filename": "Top Shelf Image Wide.imageset", "idiom": "tv", "role": "top-shelf-image-wide", "size": "2320x720"},
    {"filename": "Top Shelf Image.imageset", "idiom": "tv", "role": "top-shelf-image", "size": "1920x720"},
], "info": INFO})
imagestack(os.path.join(brand, "App Icon - App Store.imagestack"), 1280, 768, [1])
imagestack(os.path.join(brand, "App Icon.imagestack"), 400, 240, [1, 2])
imageset(os.path.join(brand, "Top Shelf Image.imageset"), [(f"{s}x", with_title(scene(1920 * s, 720 * s)).convert("RGB")) for s in [1, 2]])
imageset(os.path.join(brand, "Top Shelf Image Wide.imageset"), [(f"{s}x", with_title(scene(2320 * s, 720 * s)).convert("RGB")) for s in [1, 2]])
print("wrote", appicon, "and", brand)
