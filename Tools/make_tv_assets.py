"""Generates placeholder Apple TV brand assets (app icon layers and Top Shelf images) into
Sea/Assets.xcassets/App Icon & Top Shelf Image.brandassets. Needs Pillow.

    python3 Tools/make_tv_assets.py
"""
import json, math, os
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.join(os.path.dirname(__file__), "..", "Sea", "Assets.xcassets")
BRAND = os.path.join(ROOT, "App Icon & Top Shelf Image.brandassets")
INFO = {"author": "xcode", "version": 1}

def dump(path, obj):
    os.makedirs(path, exist_ok=True)
    with open(os.path.join(path, "Contents.json"), "w") as f:
        json.dump(obj, f, indent=2)

def font(size):
    for p in ["/System/Library/Fonts/SFNSRounded.ttf", "/System/Library/Fonts/SFNS.ttf",
              "/System/Library/Fonts/Helvetica.ttc"]:
        if os.path.exists(p):
            try:
                return ImageFont.truetype(p, size)
            except OSError:
                pass
    return ImageFont.load_default()

def back(w, h):
    """Sky to deep-ocean gradient."""
    img = Image.new("RGB", (w, h))
    top, bottom = (24, 92, 140), (6, 30, 60)
    px = img.load()
    for y in range(h):
        t = y / (h - 1)
        c = tuple(round(a + (b - a) * t) for a, b in zip(top, bottom))
        for x in range(w):
            px[x, y] = c
    return img

def waves(w, h, alpha=255):
    """Transparent layer with a sun and three wave bands."""
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    r = h * 0.12
    d.ellipse([w * 0.84 - r, h * 0.46 - r, w * 0.84 + r, h * 0.46 + r], fill=(255, 200, 90, alpha))
    for i, (base, color) in enumerate([(0.58, (80, 200, 210)), (0.70, (40, 160, 190)), (0.82, (255, 255, 255))]):
        amp, wl = h * 0.035, w / 2.2
        pts = [(x, h * base + amp * math.sin(2 * math.pi * x / wl + i)) for x in range(0, w + 1, 4)]
        d.polygon(pts + [(w, h), (0, h)], fill=color + (alpha if i < 2 else 235,))
    return img

TITLE = "Beach & Sea"

def text_layer(w, h, size):
    """The app name, shrunk until it fits 88% of the width."""
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    while True:
        f = font(size)
        box = d.textbbox((0, 0), TITLE, font=f)
        if box[2] - box[0] <= w * 0.88 or size <= 8:
            break
        size = int(size * 0.92)
    d.text(((w - (box[2] - box[0])) / 2, h * 0.08), TITLE, font=f, fill=(255, 255, 255, 255))
    return img

def imageset(path, images):
    """images: list of (scale, PIL image)."""
    entries = []
    os.makedirs(path, exist_ok=True)
    for scale, img in images:
        name = f"image@{scale}.png"
        img.save(os.path.join(path, name))
        entries.append({"idiom": "tv", "scale": scale, "filename": name})
    dump(path, {"images": entries, "info": INFO})

def imagestack(path, w, h, scales):
    """Layered tvOS icon: Back (gradient), Middle (waves), Front (title)."""
    layers = [("Front", lambda W, H: text_layer(W, H, int(H * 0.22))),
              ("Middle", waves),
              ("Back", back)]
    dump(path, {"info": INFO, "layers": [{"filename": f"{n}.imagestacklayer"} for n, _ in layers]})
    for name, make in layers:
        layer = os.path.join(path, f"{name}.imagestacklayer")
        dump(layer, {"info": INFO})
        imageset(os.path.join(layer, "Content.imageset"),
                 [(f"{s}x", make(w * s, h * s)) for s in scales])

def shelf(w, h):
    img = back(w, h).convert("RGBA")
    img.alpha_composite(waves(w, h))
    img.alpha_composite(text_layer(w, h, int(h * 0.16)))
    return img.convert("RGB")

dump(ROOT, {"info": INFO})
dump(BRAND, {"assets": [
    {"filename": "App Icon - App Store.imagestack", "idiom": "tv", "role": "primary-app-icon", "size": "1280x768"},
    {"filename": "App Icon.imagestack", "idiom": "tv", "role": "primary-app-icon", "size": "400x240"},
    {"filename": "Top Shelf Image Wide.imageset", "idiom": "tv", "role": "top-shelf-image-wide", "size": "2320x720"},
    {"filename": "Top Shelf Image.imageset", "idiom": "tv", "role": "top-shelf-image", "size": "1920x720"},
], "info": INFO})
imagestack(os.path.join(BRAND, "App Icon - App Store.imagestack"), 1280, 768, [1])
imagestack(os.path.join(BRAND, "App Icon.imagestack"), 400, 240, [1, 2])
imageset(os.path.join(BRAND, "Top Shelf Image.imageset"), [("1x", shelf(1920, 720)), ("2x", shelf(3840, 1440))])
imageset(os.path.join(BRAND, "Top Shelf Image Wide.imageset"), [("1x", shelf(2320, 720)), ("2x", shelf(4640, 1440))])
print("wrote", BRAND)
