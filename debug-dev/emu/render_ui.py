"""Render windows recorded by ui_scenes.rb with the game's Window.png skin."""
import json, sys
from PIL import Image, ImageFilter, ImageEnhance
import os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import paths
from render import paint

SKIN = Image.open(os.path.join(paths.GFX, 'System', 'Window_congwsbn.png')).convert('RGBA')
W, H = 667, 487

def with_alpha(img, a):
    if a >= 255: return img
    img = img.copy(); img.putalpha(img.getchannel('A').point(lambda v: v * a // 255)); return img

def draw_window(scr, w, bitmaps):
    x, y, ww, hh = int(w['x']), int(w['y']), int(w['w']), int(w['h'])
    if ww <= 0 or hh <= 0: return
    layer = Image.new('RGBA', (ww, hh), (0, 0, 0, 0))
    # background: stretched part + tiled pattern
    bg = SKIN.crop((0, 0, 64, 64)).resize((max(ww - 4, 1), max(hh - 4, 1)), Image.BILINEAR)
    tile = SKIN.crop((0, 64, 64, 128))
    pat = Image.new('RGBA', bg.size)
    for ty in range(0, bg.size[1], 64):
        for tx in range(0, bg.size[0], 64):
            pat.alpha_composite(tile, (tx, ty))
    bg.alpha_composite(pat)
    layer.alpha_composite(with_alpha(bg, w['back'] * w['opacity'] // 255), (2, 2))
    # frame
    fr = SKIN.crop((64, 0, 128, 64))
    frame = Image.new('RGBA', (ww, hh), (0, 0, 0, 0))
    c = 16
    if ww >= 2 * c and hh >= 2 * c:
        frame.alpha_composite(fr.crop((0, 0, c, c)), (0, 0))
        frame.alpha_composite(fr.crop((64 - c, 0, 64, c)), (ww - c, 0))
        frame.alpha_composite(fr.crop((0, 64 - c, c, 64)), (0, hh - c))
        frame.alpha_composite(fr.crop((64 - c, 64 - c, 64, 64)), (ww - c, hh - c))
        frame.alpha_composite(fr.crop((c, 0, 64 - c, c)).resize((ww - 2 * c, c)), (c, 0))
        frame.alpha_composite(fr.crop((c, 64 - c, 64 - c, 64)).resize((ww - 2 * c, c)), (c, hh - c))
        frame.alpha_composite(fr.crop((0, c, c, 64 - c)).resize((c, hh - 2 * c)), (0, c))
        frame.alpha_composite(fr.crop((64 - c, c, 64, 64 - c)).resize((c, hh - 2 * c)), (ww - c, c))
    layer.alpha_composite(with_alpha(frame, w['opacity']))
    pad = w['pad']
    inner = (pad, pad, ww - pad, hh - pad)
    # cursor
    cx, cy, cw, ch = w['cursor']
    if cw > 0 and ch > 0:
        cur = SKIN.crop((64, 64, 96, 96))
        b = 8
        cimg = Image.new('RGBA', (cw, ch), (0, 0, 0, 0))
        cimg.alpha_composite(cur.crop((b, b, 32 - b, 32 - b)).resize((max(cw - 2 * b, 1), max(ch - 2 * b, 1))), (b, b))
        for (sx, sy, dx, dy) in [(0, 0, 0, 0), (32 - b, 0, cw - b, 0), (0, 32 - b, 0, ch - b), (32 - b, 32 - b, cw - b, ch - b)]:
            cimg.alpha_composite(cur.crop((sx, sy, sx + b, sy + b)), (dx, dy))
        cimg.alpha_composite(cur.crop((b, 0, 32 - b, b)).resize((max(cw - 2 * b, 1), b)), (b, 0))
        cimg.alpha_composite(cur.crop((b, 32 - b, 32 - b, 32)).resize((max(cw - 2 * b, 1), b)), (b, ch - b))
        cimg.alpha_composite(cur.crop((0, b, b, 32 - b)).resize((b, max(ch - 2 * b, 1))), (0, b))
        cimg.alpha_composite(cur.crop((32 - b, b, 32, 32 - b)).resize((b, max(ch - 2 * b, 1))), (cw - b, b))
        layer.alpha_composite(cimg, (pad + cx - w['ox'], pad + cy - w['oy']))
    # contents, clipped to the inner area
    if w['contents'] is not None:
        cont = paint(bitmaps, bitmaps[w['contents']])
        if w.get('copacity', 255) < 255:
            cont = with_alpha(cont, w['copacity'])
        clip = Image.new('RGBA', (inner[2] - inner[0], inner[3] - inner[1]), (0, 0, 0, 0))
        ox, oy = max(0, min(w['ox'], cont.size[0] - 1)), max(0, min(w['oy'], cont.size[1] - 1))
        clip.alpha_composite(cont, (0, 0), (ox, oy) if (ox or oy) else (0, 0))
        layer.alpha_composite(clip, (pad, pad))
    scr.alpha_composite(layer, (x, y))

def render(path, out):
    D = json.load(open(path))
    bitmaps = {b['id']: b for b in D['bitmaps']}
    bgp = D['background']
    if bgp == 'map':
        m = Image.open(os.path.join(paths.GFX, 'Parallaxes', '!大地图-背景.png')).convert('RGBA').crop((300, 200, 300 + W, 200 + H))
        scr = ImageEnhance.Brightness(m.filter(ImageFilter.GaussianBlur(4))).enhance(0.55).convert('RGBA')
    else:
        scr = Image.open(bgp).convert('RGBA').resize((W, H))
    for w in sorted(D['windows'], key=lambda w: w['z']):
        draw_window(scr, w, bitmaps)
    for s in sorted(D.get('sprites', []), key=lambda s: s['z']):
        img = paint(bitmaps, bitmaps[s['b']])
        scr.alpha_composite(img, (int(s['x']), int(s['y'])))
    scr.convert('RGB').save(out)

if __name__ == '__main__':
    render(sys.argv[1], sys.argv[2])
