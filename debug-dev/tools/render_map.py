"""Render an RPG Maker VX Ace map (exported by map_export.rb) to PNG, using the
game's own tilesets, character sprites and parallaxes. tools/map.rb runs this.

Usage: python tools/render_map.py out/maps/mapNNN.json out.png [annotations.json]
Annotations: {"crop": [x0,y0,x1,y1] in tiles (optional), "scale": 1.0,
              "markers": [{"x":..,"y":..,"label":"..","color":"#rrggbb"}],
              "arrows": [{"from":[x,y],"to":[x,y],"color":"#rrggbb"}],
              "title": "..."}
"""
import json, sys, os
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "emu"))
import paths
GFX = paths.GFX
PAR = os.path.join(GFX, "Parallaxes")
T = 32
H = 16

FLOOR = [
 [[2,4],[1,4],[2,3],[1,3]],[[2,0],[1,4],[2,3],[1,3]],[[2,4],[3,0],[2,3],[1,3]],[[2,0],[3,0],[2,3],[1,3]],
 [[2,4],[1,4],[2,3],[3,1]],[[2,0],[1,4],[2,3],[3,1]],[[2,4],[3,0],[2,3],[3,1]],[[2,0],[3,0],[2,3],[3,1]],
 [[2,4],[1,4],[2,1],[1,3]],[[2,0],[1,4],[2,1],[1,3]],[[2,4],[3,0],[2,1],[1,3]],[[2,0],[3,0],[2,1],[1,3]],
 [[2,4],[1,4],[2,1],[3,1]],[[2,0],[1,4],[2,1],[3,1]],[[2,4],[3,0],[2,1],[3,1]],[[2,0],[3,0],[2,1],[3,1]],
 [[0,4],[1,4],[0,3],[1,3]],[[0,4],[3,0],[0,3],[1,3]],[[0,4],[1,4],[0,3],[3,1]],[[0,4],[3,0],[0,3],[3,1]],
 [[2,2],[1,2],[2,3],[1,3]],[[2,2],[1,2],[2,3],[3,1]],[[2,2],[1,2],[2,1],[1,3]],[[2,2],[1,2],[2,1],[3,1]],
 [[2,4],[3,4],[2,3],[3,3]],[[2,4],[3,4],[2,1],[3,3]],[[2,0],[3,4],[2,3],[3,3]],[[2,0],[3,4],[2,1],[3,3]],
 [[2,4],[1,4],[2,5],[1,5]],[[2,0],[1,4],[2,5],[1,5]],[[2,4],[3,0],[2,5],[1,5]],[[2,0],[3,0],[2,5],[1,5]],
 [[0,4],[3,4],[0,3],[3,3]],[[2,2],[1,2],[2,5],[1,5]],[[0,2],[1,2],[0,3],[1,3]],[[0,2],[1,2],[0,3],[3,1]],
 [[2,2],[3,2],[2,3],[3,3]],[[2,2],[3,2],[2,1],[3,3]],[[2,4],[3,4],[2,5],[3,5]],[[2,0],[3,4],[2,5],[3,5]],
 [[0,4],[1,4],[0,5],[1,5]],[[0,4],[3,0],[0,5],[1,5]],[[0,2],[3,2],[0,3],[3,3]],[[0,2],[1,2],[0,5],[1,5]],
 [[0,4],[3,4],[0,5],[3,5]],[[2,2],[3,2],[2,5],[3,5]],[[0,2],[3,2],[0,5],[3,5]],[[0,0],[1,0],[0,1],[1,1]],
]
WALL = [
 [[2,2],[1,2],[2,1],[1,1]],[[0,2],[1,2],[0,1],[1,1]],[[2,0],[1,0],[2,1],[1,1]],[[0,0],[1,0],[0,1],[1,1]],
 [[2,2],[3,2],[2,1],[3,1]],[[0,2],[3,2],[0,1],[3,1]],[[2,0],[3,0],[2,1],[3,1]],[[0,0],[3,0],[0,1],[3,1]],
 [[2,2],[1,2],[2,3],[1,3]],[[0,2],[1,2],[0,3],[1,3]],[[2,0],[1,0],[2,3],[1,3]],[[0,0],[1,0],[0,3],[1,3]],
 [[2,2],[3,2],[2,3],[3,3]],[[0,2],[3,2],[0,3],[3,3]],[[2,0],[3,0],[2,3],[3,3]],[[0,0],[3,0],[0,3],[3,3]],
]
WATERFALL = [
 [[2,0],[1,0],[2,1],[1,1]],[[0,0],[1,0],[0,1],[1,1]],[[2,0],[3,0],[2,1],[3,1]],[[0,0],[3,0],[0,1],[3,1]],
]

_img_cache = {}
def load(path):
    if path not in _img_cache:
        _img_cache[path] = Image.open(path).convert("RGBA") if os.path.exists(path) else None
    return _img_cache[path]

def tileset_img(names, n):
    if n >= len(names) or not names[n]:
        return None
    return load(os.path.join(GFX, "Tilesets", names[n] + ".png"))

def is_a1(t): return 2048 <= t < 2816
def is_a2(t): return 2816 <= t < 4352
def is_a3(t): return 4352 <= t < 5888
def is_a4(t): return 5888 <= t < 8192
def is_a5(t): return 1536 <= t < 1664
def is_auto(t): return t >= 2048

def draw_autotile(canvas, names, tid, dx, dy):
    kind = (tid - 2048) // 48
    shape = (tid - 2048) % 48
    tx, ty = kind % 8, kind // 8
    table = FLOOR
    if is_a1(tid):
        setn = 0
        if kind == 0: bx, by = 0, 0
        elif kind == 1: bx, by = 0, 3
        elif kind == 2: bx, by = 6, 0
        elif kind == 3: bx, by = 6, 3
        else:
            bx = (tx // 4) * 8
            by = ty * 6 + (tx // 2) % 2 * 3
            if kind % 2 == 1:
                bx += 6
                table = WATERFALL
    elif is_a2(tid):
        setn = 1; bx, by = tx * 2, (ty - 2) * 3
    elif is_a3(tid):
        setn = 2; bx, by = tx * 2, (ty - 6) * 2; table = WALL
    else:
        setn = 3
        bx = tx * 2
        by = int((ty - 10) * 2.5 + (0.5 if ty % 2 == 1 else 0))
        if ty % 2 == 1:
            table = WALL
    img = tileset_img(names, setn)
    if img is None:
        return
    q = table[shape % len(table)]
    for i in range(4):
        qsx, qsy = q[i]
        sx, sy = (bx * 2 + qsx) * H, (by * 2 + qsy) * H
        part = img.crop((sx, sy, sx + H, sy + H))
        canvas.alpha_composite(part, (dx + (i % 2) * H, dy + (i // 2) * H))

def draw_normal(canvas, names, tid, dx, dy):
    setn = 4 if is_a5(tid) else 5 + tid // 256
    img = tileset_img(names, setn)
    if img is None:
        return
    sx = ((tid // 128) % 2 * 8 + tid % 8) * T
    sy = ((tid % 256) // 8) % 16 * T
    canvas.alpha_composite(img.crop((sx, sy, sx + T, sy + T)), (dx, dy))

def draw_tile(canvas, names, tid, dx, dy):
    if tid <= 0:
        return
    if is_auto(tid):
        draw_autotile(canvas, names, tid, dx, dy)
    else:
        draw_normal(canvas, names, tid, dx, dy)

def draw_character(canvas, names, ev):
    x, y = ev["x"] * T, ev["y"] * T
    if ev["tile"] > 0:
        draw_tile(canvas, names, ev["tile"], x, y)
        return
    name = ev["char"]
    if not name:
        return
    img = load(os.path.join(GFX, "Characters", name + ".png"))
    if img is None:
        return
    base = name.lstrip("!")
    single = base.startswith("$")
    if single:
        cw, ch = img.width // 3, img.height // 4
        ox, oy = 0, 0
    else:
        cw, ch = img.width // 12, img.height // 8
        idx = ev["index"]
        ox, oy = (idx % 4) * 3 * cw, (idx // 4) * 4 * ch
    row = max(0, (ev["dir"] - 2) // 2)
    col = max(0, min(2, ev["pattern"]))
    sprite = img.crop((ox + col * cw, oy + row * ch, ox + (col + 1) * cw, oy + (row + 1) * ch))
    shift = 0 if name.startswith("!") else 4
    canvas.alpha_composite(sprite, (x + T // 2 - cw // 2, y + T - ch - shift))

def render(m):
    w, h, zs = m["w"], m["h"], m["z"]
    data, names, flags = m["data"], m["tilesets"], m["flags"]
    canvas = Image.new("RGBA", (w * T, h * T), (0, 0, 0, 255))
    if m.get("parallax"):
        p = load(os.path.join(PAR, m["parallax"] + ".png"))
        if p:
            for yy in range(0, h * T, p.height):
                for xx in range(0, w * T, p.width):
                    canvas.alpha_composite(p, (xx, yy))
    def tid(x, y, z): return data[x + y * w + z * w * h]
    upper = []
    for z in range(3):
        for y in range(h):
            for x in range(w):
                t = tid(x, y, z)
                if t <= 0:
                    continue
                if not is_auto(t) and t < len(flags) and flags[t] & 0x10:
                    upper.append((t, x, y))
                    continue
                draw_tile(canvas, names, t, x * T, y * T)
        if z == 1 and zs > 3:
            shade = Image.new("RGBA", (H, H), (0, 0, 0, 120))
            for y in range(h):
                for x in range(w):
                    s = tid(x, y, 3) & 0x0F
                    for b in range(4):
                        if s & (1 << b):
                            canvas.alpha_composite(shade, (x * T + (b % 2) * H, y * T + (b // 2) * H))
    evs = sorted(m["events"], key=lambda e: (e["priority"], e["y"]))
    for e in evs:
        if e["priority"] != 2:
            draw_character(canvas, names, e)
    for t, x, y in upper:
        draw_tile(canvas, names, t, x * T, y * T)
    for e in evs:
        if e["priority"] == 2:
            draw_character(canvas, names, e)
    return canvas

def font(size):
    try:
        return ImageFont.truetype(paths.font(), size)   # the game's own font
    except (SystemExit, OSError):
        pass
    for f in ["C:/Windows/Fonts/arialbd.ttf", "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
              "/System/Library/Fonts/Supplemental/Arial Bold.ttf"]:
        if os.path.exists(f):
            return ImageFont.truetype(f, size)
    return ImageFont.load_default()

def annotate(img, ann):
    d = ImageDraw.Draw(img)
    f = font(22)
    for a in ann.get("arrows", []):
        (x0, y0), (x1, y1) = a["from"], a["to"]
        p0 = (x0 * T + 16, y0 * T + 16); p1 = (x1 * T + 16, y1 * T + 16)
        col = a.get("color", "#ffd84a")
        d.line([p0, p1], fill="black", width=9)
        d.line([p0, p1], fill=col, width=5)
        import math
        ang = math.atan2(p1[1] - p0[1], p1[0] - p0[0])
        for s in (2.6, -2.6):
            q = (p1[0] - 22 * math.cos(ang + s * 0.2), p1[1] - 22 * math.sin(ang + s * 0.2))
            d.line([p1, q], fill="black", width=9)
            d.line([p1, q], fill=col, width=5)
    placed = []
    def clash(b):
        return any(b[0] < q[2] and q[0] < b[2] and b[1] < q[3] and q[1] < b[3] for q in placed)
    for mk in ann.get("markers", []):
        cx, cy = mk["x"] * T + 16, mk["y"] * T + 16
        col = mk.get("color", "#ff4040")
        r = mk.get("r", 24)
        d.ellipse([cx - r, cy - r, cx + r, cy + r], outline="black", width=8)
        d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=col, width=4)
        if mk.get("label"):
            tx, ty = cx + r + 6, cy - 14
            bbox = d.textbbox((tx, ty), mk["label"], font=f)
            if bbox[2] > img.width - 4:
                tx = cx - r - 6 - (bbox[2] - bbox[0]); bbox = d.textbbox((tx, ty), mk["label"], font=f)
            if clash(bbox):
                alt_tx = cx - r - 6 - (bbox[2] - bbox[0])
                alt = d.textbbox((alt_tx, ty), mk["label"], font=f)
                if alt[0] >= 4 and not clash(alt):
                    tx, bbox = alt_tx, alt
                else:
                    while clash(bbox):
                        ty += 30; bbox = d.textbbox((tx, ty), mk["label"], font=f)
            placed.append((bbox[0] - 6, bbox[1] - 4, bbox[2] + 6, bbox[3] + 4))
            d.rectangle([bbox[0] - 6, bbox[1] - 4, bbox[2] + 6, bbox[3] + 4], fill=(0, 0, 0, 200))
            d.text((tx, ty), mk["label"], font=f, fill=col)
    return img

if __name__ == "__main__":
    m = json.load(open(sys.argv[1]))
    img = render(m)
    ann = json.load(open(sys.argv[3])) if len(sys.argv) > 3 else {}
    img = annotate(img, ann)
    if "crop" in ann:
        x0, y0, x1, y1 = ann["crop"]
        img = img.crop((x0 * T, y0 * T, x1 * T, y1 * T))
    if ann.get("title"):
        f = font(26)
        bar = Image.new("RGBA", (img.width, 44), (12, 12, 16, 255))
        ImageDraw.Draw(bar).text((12, 8), ann["title"], font=f, fill="#f0e6c8")
        full = Image.new("RGBA", (img.width, img.height + 44))
        full.paste(bar, (0, 0)); full.paste(img, (0, 44)); img = full
    s = ann.get("scale", 1.0)
    if s != 1.0:
        img = img.resize((int(img.width * s), int(img.height * s)), Image.LANCZOS)
    img.convert("RGB").save(sys.argv[2])
    print(sys.argv[2], img.size)
