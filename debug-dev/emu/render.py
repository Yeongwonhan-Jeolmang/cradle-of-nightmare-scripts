"""Render the drawing calls recorded by run.rb the way RGSS would draw them."""
import json, sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter

import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import paths
FONT = paths.font()
W, H = 667, 487
_imgs = {}
_fonts = {}

def font(sz):
    if sz not in _fonts: _fonts[sz] = ImageFont.truetype(FONT, sz)
    return _fonts[sz]

def src_image(b):
    if b['file']:
        if b['file'] not in _imgs: _imgs[b['file']] = Image.open(b['file']).convert('RGBA')
        return _imgs[b['file']]
    return None

def draw_text(canvas, op):
    _, x, y, w, h, t, al, size, col, outline, ocol, tw = op
    if not t: return
    def fix(c, d):
        out = []
        for i, v in enumerate((list(c) + list(d))[:4] if len(c) < 4 else c[:4]):
            try: out.append(max(0, min(255, int(float(v)))))
            except Exception: out.append(d[i])
        return tuple(out)
    col = fix(col, (255, 255, 255, 255)); ocol = fix(ocol, (0, 0, 0, 128))
    size = int(size) if str(size).isdigit() else 19
    f = font(size)
    # render text into its own layer, then squeeze horizontally if wider than the rect (RGSS does this)
    asc, desc = f.getmetrics()
    th = asc + desc
    real_w = int(f.getlength(t)) + 4
    layer = Image.new('RGBA', (real_w, th + 4), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    if outline:
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                if dx or dy: d.text((2 + dx, 2 + dy), t, font=f, fill=tuple(ocol))
    d.text((2, 2), t, font=f, fill=tuple(col))
    if real_w - 4 > w and w > 0:
        layer = layer.resize((w + 4, layer.height), Image.LANCZOS)
        real_w = w + 4
    tx = x if al == 0 else (x + (w - (real_w - 4)) // 2 if al == 1 else x + w - (real_w - 4))
    ty = y + (h - th) // 2
    canvas.alpha_composite(layer, (int(tx) - 2, int(ty) - 2))

def paint(bitmaps, b):
    """Draw one bitmap's ops onto a fresh RGBA canvas."""
    base = src_image(b)
    canvas = base.copy() if base is not None else Image.new('RGBA', (b['w'], b['h']), (0, 0, 0, 0))
    d = ImageDraw.Draw(canvas)
    for op in b['ops']:
        k = op[0]
        if k == 'fill':
            _, x, y, w, h, c = op
            if w > 0 and h > 0:
                layer = Image.new('RGBA', canvas.size, (0, 0, 0, 0))
                ImageDraw.Draw(layer).rectangle([x, y, x + w - 1, y + h - 1], fill=tuple(c))
                canvas.alpha_composite(layer)
        elif k == 'grad':
            _, x, y, w, h, c1, c2 = op
            if w > 0 and h > 0:
                layer = Image.new('RGBA', canvas.size, (0, 0, 0, 0))
                ld = ImageDraw.Draw(layer)
                for i in range(int(w)):
                    t = i / max(1, w - 1)
                    c = tuple(int(c1[j] + (c2[j] - c1[j]) * t) for j in range(4))
                    ld.line([(x + i, y), (x + i, y + h - 1)], fill=c)
                canvas.alpha_composite(layer)
        elif k == 'blt':
            _, x, y, sid, r, opa = op
            src = src_image(bitmaps[sid]) if bitmaps[sid]['file'] else paint(bitmaps, bitmaps[sid])
            rx, ry, rw, rh = r
            if rw <= 0 or rh <= 0: continue
            piece = src.crop((rx, ry, rx + rw, ry + rh))
            if opa < 255:
                a = piece.getchannel('A').point(lambda v: v * opa // 255); piece.putalpha(a)
            canvas.alpha_composite(piece, (int(x), int(y)))
        elif k == 'sblt':
            _, dr, sid, sr, opa = op
            src = src_image(bitmaps[sid]) if bitmaps[sid]['file'] else paint(bitmaps, bitmaps[sid])
            dx, dy, dw, dh = dr; sx, sy, sw, sh = sr
            if dw <= 0 or dh <= 0 or sw <= 0 or sh <= 0: continue
            piece = src.crop((sx, sy, sx + sw, sy + sh)).resize((int(dw), int(dh)), Image.BILINEAR)
            canvas.alpha_composite(piece, (int(dx), int(dy)))
        elif k == 'clear':
            _, x, y, w, h = op
            if w > 0 and h > 0:
                canvas.paste((0, 0, 0, 0), (int(x), int(y), int(x + w), int(y + h)))
        elif k == 'text':
            draw_text(canvas, op)
    return canvas

def render(path, out, title):
    D = json.load(open(path))
    bm = {b['id']: b for b in D['bitmaps']}
    # backdrop: dark battle floor + grey stand-ins for the enemies
    scr = Image.new('RGBA', (W, H), (24, 22, 26, 255))
    g = ImageDraw.Draw(scr)
    for i in range(H):
        v = int(24 + 30 * i / H); g.line([(0, i), (W, i)], fill=(v, v - 2, v + 4, 255))
    for e in D['enemies']:
        x, y = e['x'], e['y']; w = 80 if not e['boss'] else 120; h = 130 if not e['boss'] else 180
        col = (92, 84, 90, 255) if not e['boss'] else (110, 70, 72, 255)
        g.rounded_rectangle([x - w // 2, y - h, x + w // 2, y], radius=18, fill=col)
        g.text((x, y - h // 2), e['name'], font=font(13), fill=(200, 190, 190), anchor='mm')
    for s in sorted(D['sprites'], key=lambda s: s['z']):
        img = paint(bm, bm[s['b']])
        if s['opacity'] < 255:
            a = img.getchannel('A').point(lambda v: v * s['opacity'] // 255); img.putalpha(a)
        scr.alpha_composite(img, (int(s['x']), int(s['y'])))
    scr = scr.convert('RGB')
    scr.save(out)
    return scr

if __name__ == '__main__':
    render(sys.argv[1], sys.argv[2], '')
