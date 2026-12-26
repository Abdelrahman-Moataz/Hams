"""Paint closed-eye versions of the two narrator paintings.

The blink in the player used to be a dark oval laid over the eye, which reads
as a black thing coming down. Instead the eye region is repainted as a closed
eye - skin over the eyeball, the lid line where the lids meet, a soft crease
above it, lashes on the outer corner - and the player crossfades just that
patch between the open painting and this one.

Run: python3 tool/closed_eyes.py [outdir]
Writes <outdir>/<face>-eyes-open.png, <face>-eyes-closed.png (5x inspection
strips) and assets/storyteller/eyes/<face>-closed.webp (the patch shipped).
"""

import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SRC = 'assets/storyteller'
OUT = 'assets/storyteller/eyes'

# Eye centres and the patch that is shipped, in painting pixels (640x640).
FACES = {
    'man': {
        'file': 'narrator-man.webp',
        'eyes': [(262, 214, 27, 11.5, -14), (363, 187, 27, 12, -14)],
        'patch': (205, 150, 395, 250),
        'lash': 2.6,
        'line_dark': 0.62,
    },
    'woman': {
        'file': 'narrator-woman.webp',
        'eyes': [(309, 260, 38, 16.5, -8), (388, 228, 36, 16, -8)],
        'patch': (215, 190, 415, 300),
        'lash': 3.4,
        'line_dark': 0.74,
    },
}


def eye_mask(a, cx, cy, half_w=27, half_h=15):
    """The almond of one eye: the bright sclera plus the dark iris and lashes."""
    x0, x1 = cx - half_w, cx + half_w
    y0, y1 = cy - half_h, cy + half_h
    win = a[y0:y1, x0:x1]
    lum = win.mean(2)
    mask = (lum > 178) | (lum < 112)
    img = Image.fromarray((mask * 255).astype(np.uint8), 'L')
    img = img.filter(ImageFilter.MedianFilter(3)).filter(ImageFilter.MaxFilter(3))
    m = np.asarray(img) > 127
    seed = (half_h, half_w)
    if not m[seed]:
        ys, xs = np.where(m)
        if len(xs) == 0:
            return m, (x0, y0)
        k = np.argmin((xs - half_w) ** 2 + (ys - half_h) ** 2)
        seed = (ys[k], xs[k])
    keep = np.zeros_like(m)
    stack = [seed]
    while stack:
        y, x = stack.pop()
        if keep[y, x] or not m[y, x]:
            continue
        keep[y, x] = True
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                ny, nx = y + dy, x + dx
                if 0 <= ny < m.shape[0] and 0 <= nx < m.shape[1]:
                    stack.append((ny, nx))
    return keep, (x0, y0)


def ellipse_fit(mask, ox, oy):
    """Centre, axes and tilt of the almond, from its second moments."""
    ys, xs = np.where(mask)
    xs = xs.astype(float) + ox
    ys = ys.astype(float) + oy
    cx, cy = float(xs.mean()), float(ys.mean())
    x, y = xs - cx, ys - cy
    cov = np.array([[np.mean(x * x), np.mean(x * y)], [np.mean(x * y), np.mean(y * y)]])
    vals, vecs = np.linalg.eigh(cov)
    order = vals.argsort()[::-1]
    vals, vecs = vals[order], vecs[:, order]
    # 2 sigma of a uniform ellipse is its radius
    ra, rb = float(2.0 * np.sqrt(vals[0])), float(2.0 * np.sqrt(vals[1]))
    ang = float(np.degrees(np.arctan2(vecs[1, 0], vecs[0, 0])))
    return cx, cy, ra, rb, ang


def skin_ring(a, cx, cy, ra, rb, ang, grow=1.35, width=6):
    """Skin sampled in a ring just outside the almond: (above, below) colours."""
    t = np.radians(ang)
    up, dn = [], []
    for k in range(72):
        th = 2 * np.pi * k / 72
        for grow_k, bucket in ((grow, 'edge'),):
            ex = np.cos(th) * ra * grow_k
            ey = np.sin(th) * rb * grow_k
            for d in range(width):
                px = cx + ex * np.cos(t) - ey * np.sin(t) + np.cos(th) * d
                py = cy + ex * np.sin(t) + ey * np.cos(t) + np.sin(th) * d
                if 0 <= px < a.shape[1] and 0 <= py < a.shape[0]:
                    c = a[int(py), int(px)]
                    if c.mean() < 120:
                        continue
                    (up if py < cy else dn).append(c)
    up = np.array(up).mean(0) if up else np.array([190, 110, 55])
    dn = np.array(dn).mean(0) if dn else np.array([170, 95, 45])
    return up, dn


def fit_eye(a, cx, cy, half_w=22, half_h=13):
    """Find one eye's almond from the painting, relative to the skin around it."""
    h, w = a.shape[:2]
    x0, x1 = max(0, cx - half_w), min(w, cx + half_w)
    y0, y1 = max(0, cy - half_h), min(h, cy + half_h)
    win = a[y0:y1, x0:x1]
    lum = win.mean(2)
    border = np.concatenate([lum[0], lum[-1], lum[:, 0], lum[:, -1]])
    med = float(np.median(border))
    mask = (lum > med * 1.30) | (lum < med * .45)
    img = Image.fromarray((mask * 255).astype(np.uint8), 'L')
    img = img.filter(ImageFilter.MedianFilter(3)).filter(ImageFilter.MaxFilter(3))
    img = img.filter(ImageFilter.MinFilter(3))
    m = np.asarray(img) > 127
    sh, sw = m.shape
    seen = np.zeros_like(m)
    best = []
    for yy in range(sh):
        for xx in range(sw):
            if not m[yy, xx] or seen[yy, xx]:
                continue
            st = [(yy, xx)]
            cells = []
            while st:
                py, px = st.pop()
                if not (0 <= py < sh and 0 <= px < sw) or seen[py, px] or not m[py, px]:
                    continue
                seen[py, px] = True
                cells.append((py, px))
                st += [(py + 1, px), (py - 1, px), (py, px + 1), (py, px - 1)]
            best.append(cells)
    if not best:
        return None
    cells = min(best, key=lambda c: (np.mean([p[1] for p in c]) - sw / 2) ** 2 +
                (np.mean([p[0] for p in c]) - sh / 2) ** 2)
    ys = np.array([p[0] for p in cells], dtype=float) + y0
    xs = np.array([p[1] for p in cells], dtype=float) + x0
    mx, my = xs.mean(), ys.mean()
    X, Y = xs - mx, ys - my
    cov = np.array([[np.mean(X * X), np.mean(X * Y)], [np.mean(X * Y), np.mean(Y * Y)]])
    vals, vecs = np.linalg.eigh(cov)
    order = vals.argsort()[::-1]
    vals, vecs = vals[order], vecs[:, order]
    ra = float(1.9 * np.sqrt(vals[0]))
    rb = float(1.9 * np.sqrt(vals[1]))
    tilt = float(np.degrees(np.arctan2(vecs[1, 0], vecs[0, 0])))
    return float(mx), float(my), ra * 1.30, min(rb * 1.45, ra * .66), tilt


def lens_polygon(cx, cy, W, H, tilt, n=80, upper=.92, lower=1.0):
    """The eye's own almond: a lens, wider than tall, tilted with the face."""
    pts = []
    for k in range(n + 1):
        t = -1 + 2 * k / n
        pts.append((cx + t * W, cy - H * upper * (1 - t * t) ** .72))
    for k in range(n + 1):
        t = 1 - 2 * k / n
        pts.append((cx + t * W, cy + H * lower * (1 - t * t) ** .8))
    a = np.radians(tilt)
    ca, sa = np.cos(a), np.sin(a)
    return [((x - cx) * ca - (y - cy) * sa + cx,
             (x - cx) * sa + (y - cy) * ca + cy) for x, y in pts]


def paint_closed(a, cx, cy, W, H, tilt, lash, line_dark):
    """Repaint one eye closed, inside its own almond only.

    The lid is the painting's own skin, mirrored: the upper lid is the skin
    just above the almond reflected down, the lower lid the skin just below it
    reflected up, so the closed eye keeps the painting's light and grain instead
    of a flat patch. Everything stays inside the almond.
    """
    h, w = a.shape[:2]
    poly = lens_polygon(cx, cy, W, H, tilt)
    mask_img = Image.new('L', (w, h), 0)
    ImageDraw.Draw(mask_img).polygon(poly, fill=255)
    mask_img = mask_img.filter(ImageFilter.GaussianBlur(2.2))
    m = np.asarray(mask_img, dtype=float) / 255.0
    hard = np.asarray(mask_img) > 127
    ys, xs = np.where(hard)
    if len(xs) == 0:
        return a
    y0, y1, x0, x1 = ys.min(), ys.max(), xs.min(), xs.max()

    # Per-column top and bottom of the almond, for the two mirrors.
    top = np.full(w, -1, dtype=int)
    bot = np.full(w, -1, dtype=int)
    for x in range(x0, x1 + 1):
        col = np.where(hard[:, x])[0]
        if len(col):
            top[x], bot[x] = col.min(), col.max()

    out = a.copy()
    yy, xx = np.mgrid[0:h, 0:w]
    tcol = np.zeros((h, w), dtype=float)
    for x in range(x0, x1 + 1):
        if top[x] < 0:
            continue
        tcol[:, x] = (yy[:, x] - top[x]) / max(1.0, bot[x] - top[x])

    up_mirror = np.zeros_like(a)
    dn_mirror = np.zeros_like(a)
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            if not hard[y, x]:
                continue
            ty, by = top[x], bot[x]
            uy = min(h - 1, max(0, 2 * ty - y + 1))
            dy = min(h - 1, max(0, 2 * by - y - 1))
            up_mirror[y, x] = a[uy, x]
            dn_mirror[y, x] = a[dy, x]
    wgt = np.clip(tcol, 0, 1)[:, :, None]
    lid = up_mirror * (1 - wgt) + dn_mirror * wgt
    # Brightness-match the lid to the skin around the eye: a lid that is even a
    # little lighter than the face reads as a patch stuck on it.
    ring = a[hard == False]
    ring_lum = float(np.median(ring.mean(1))) if len(ring) else float(lid[hard].mean())
    lid_lum = float(np.median(lid[hard].mean(1))) if hard.any() else ring_lum
    if lid_lum > 1:
        lid *= min(1.10, max(0.88, ring_lum / lid_lum))
    # A lid sits a shade under the light: darken it a touch and keep the top
    # of the almond a little brighter than the bottom.
    lid *= 0.94
    # A gentle dome so the eyeball still reads as round under the lid.
    dome = np.exp(-((xx - cx) ** 2) / (2 * (W * .55) ** 2)
                  - ((yy - (cy - H * .15)) ** 2) / (2 * (H * .85) ** 2))
    lid = lid * (1.0 + .05 * dome[:, :, None])
    out = out * (1 - m[:, :, None]) + lid * m[:, :, None]

    # A soft crease where the lid meets the skin, so the almond has an edge
    # without a drawn outline.
    edge = Image.fromarray(((m > .05) & (m < .95)).astype(np.uint8) * 255, 'L')
    edge = edge.filter(ImageFilter.GaussianBlur(2.4))
    em = np.asarray(edge, dtype=float) / 255.0
    out = out * (1 - em[:, :, None] * .16)

    # The seam where the lids meet, bowing up in the middle.
    def seam_pts():
        pts = []
        for k in range(61):
            u = -1 + 2 * k / 60
            px = cx + u * W * .97
            py = cy + H * (.10 - .20 * (1 - u * u) ** .8)
            ang = np.radians(tilt)
            pts.append((cx + (px - cx) * np.cos(ang) - (py - cy) * np.sin(ang),
                        cy + (px - cx) * np.sin(ang) + (py - cy) * np.cos(ang)))
        return pts

    pts = seam_pts()
    line = Image.new('L', (w, h), 0)
    d = ImageDraw.Draw(line)
    thick = max(1.0, H * .16)
    for k in range(len(pts) - 1):
        u = -1 + 2 * k / (len(pts) - 1)
        taper = max(0.0, 1 - u * u) ** .45
        d.line([pts[k], pts[k + 1]], fill=int(255 * min(1.0, taper)),
               width=max(1, int(round(thick * taper))))
    line = line.filter(ImageFilter.GaussianBlur(0.8))
    lm = np.asarray(line, dtype=float) / 255.0 * m
    dark = np.array([40, 21, 13], dtype=float)
    out = out * (1 - (lm * line_dark * .8)[:, :, None]) + dark * (lm * line_dark * .8)[:, :, None]

    # Lashes on the outer half of the seam.
    lash_img = Image.new('L', (w, h), 0)
    dl = ImageDraw.Draw(lash_img)
    for k in range(len(pts) // 2):
        u = -1 + 2 * k / (len(pts) - 1)
        taper = max(0.0, 1 - u * u) ** .45
        dl.line([pts[k], pts[k + 1]], fill=int(190 * min(1.0, taper)),
                width=max(1, int(round(lash * taper))))
    lash_img = lash_img.filter(ImageFilter.GaussianBlur(0.4))
    lashm = np.asarray(lash_img, dtype=float) / 255.0 * m
    out = out * (1 - (lashm * .5)[:, :, None]) + dark * (lashm * .5)[:, :, None]
    return out


def lens_polygon(cx, cy, W, H, tilt, n=80, upper=.92, lower=1.0):
    """The eye's own almond: a lens, wider than tall, tilted with the face."""
    pts = []
    for k in range(n + 1):
        t = -1 + 2 * k / n
        pts.append((cx + t * W, cy - H * upper * (1 - t * t) ** .72))
    for k in range(n + 1):
        t = 1 - 2 * k / n
        pts.append((cx + t * W, cy + H * lower * (1 - t * t) ** .8))
    a = np.radians(tilt)
    ca, sa = np.cos(a), np.sin(a)
    return [((x - cx) * ca - (y - cy) * sa + cx,
             (x - cx) * sa + (y - cy) * ca + cy) for x, y in pts]


def paint_closed(a, cx, cy, W, H, tilt, lash, line_dark):
    """Repaint one eye closed, inside its own almond only.

    Everything stays inside the almond: that is the whole point, after the old
    drawn lid spilled onto the skin and read as a black thing on the face.
    """
    h, w = a.shape[:2]
    poly = lens_polygon(cx, cy, W, H, tilt)
    mask_img = Image.new('L', (w, h), 0)
    ImageDraw.Draw(mask_img).polygon(poly, fill=255)
    mask_img = mask_img.filter(ImageFilter.GaussianBlur(0.8))
    m = np.asarray(mask_img, dtype=float) / 255.0

    # Skin just outside the almond, above and below, never a brow or a lash.
    ys, xs = np.where(np.asarray(mask_img) > 127)
    y0, y1, x0, x1 = ys.min(), ys.max(), xs.min(), xs.max()
    ring_up, ring_dn = [], []
    for y in range(max(0, y0 - 7), min(h, y1 + 8)):
        for x in range(max(0, x0 - 7), min(w, x1 + 8)):
            if m[y, x] > .05:
                continue
            near = (m[max(0, y - 2):y + 3, max(0, x - 2):x + 3] > .5).any()
            if not near:
                continue
            c = a[y, x]
            if c.mean() < 110:
                continue
            (ring_up if y < (y0 + y1) / 2 else ring_dn).append(c)
    up = np.array(ring_up).mean(0) if ring_up else np.array([170, 95, 45])
    dn = np.array(ring_dn).mean(0) if ring_dn else np.array([150, 82, 38])

    yy, xx = np.mgrid[0:h, 0:w]
    t = np.clip((yy - y0) / max(1.0, y1 - y0), 0, 1)
    lid = np.zeros((h, w, 3), dtype=float)
    for c in range(3):
        lid[:, :, c] = up[c] * (1 - t) + dn[c] * t
    dome = np.exp(-((xx - cx) ** 2) / (2 * (W * .55) ** 2)
                  - ((yy - (cy - H * .2)) ** 2) / (2 * (H * .8) ** 2))
    lid += (dome * 8)[:, :, None]
    out = a * (1 - m[:, :, None]) + lid * m[:, :, None]

    # The seam where the lids meet: a soft curve across the almond, bowing up
    # in the middle, running out into both corners.
    def seam_pts():
        pts = []
        for k in range(61):
            u = -1 + 2 * k / 60
            px = cx + u * W * .96
            py = cy + H * (.16 - .26 * (1 - u * u) ** .8)
            ang = np.radians(tilt)
            pts.append((cx + (px - cx) * np.cos(ang) - (py - cy) * np.sin(ang),
                        cy + (px - cx) * np.sin(ang) + (py - cy) * np.cos(ang)))
        return pts

    pts = seam_pts()
    line = Image.new('L', (w, h), 0)
    d = ImageDraw.Draw(line)
    thick = max(1.4, H * .30)
    for k in range(len(pts) - 1):
        u = -1 + 2 * k / (len(pts) - 1)
        taper = max(0.0, 1 - u * u) ** .45
        d.line([pts[k], pts[k + 1]], fill=int(255 * min(1.0, taper)),
               width=max(1, int(round(thick * taper))))
    line = line.filter(ImageFilter.GaussianBlur(0.55))
    lm = np.asarray(line, dtype=float) / 255.0 * m
    dark = np.array([40, 21, 13], dtype=float)
    out = out * (1 - (lm * line_dark * .8)[:, :, None]) + dark * (lm * line_dark * .8)[:, :, None]

    # Lashes: a darker run on the outer half of the seam.
    lash_img = Image.new('L', (w, h), 0)
    dl = ImageDraw.Draw(lash_img)
    for k in range(len(pts) // 2):
        u = -1 + 2 * k / (len(pts) - 1)
        taper = max(0.0, 1 - u * u) ** .45
        dl.line([pts[k], pts[k + 1]], fill=int(200 * min(1.0, taper)),
                width=max(1, int(round(lash * taper))))
    lash_img = lash_img.filter(ImageFilter.GaussianBlur(0.45))
    lashm = np.asarray(lash_img, dtype=float) / 255.0 * m
    out = out * (1 - (lashm * .55)[:, :, None]) + dark * (lashm * .55)[:, :, None]

    # A whisper of crease above the seam, so the lid is not a flat patch.
    crease = Image.new('L', (w, h), 0)
    dc = ImageDraw.Draw(crease)
    cp = [(x, y - H * .46) for x, y in pts]
    dc.line(cp, fill=90, width=max(1, int(round(H * .5))))
    crease = crease.filter(ImageFilter.GaussianBlur(max(0.6, H * .28)))
    cm = np.asarray(crease, dtype=float) / 255.0 * m
    out = out * (1 - cm[:, :, None] * .45) + (out * .80) * (cm[:, :, None] * .45)
    return out


def main():
    outdir = sys.argv[1] if len(sys.argv) > 1 else '/tmp/eyes'
    import os
    os.makedirs(outdir, exist_ok=True)
    os.makedirs(OUT, exist_ok=True)
    for name, spec in FACES.items():
        im = Image.open(f'{SRC}/{spec["file"]}').convert('RGB')
        a = np.asarray(im, dtype=float)
        closed = a.copy()
        for (cx, cy, W, H, tilt) in spec['eyes']:
            print(f'{name} eye at ({cx},{cy}) axes ({W},{H}) tilt {tilt}')
            closed = paint_closed(closed, cx, cy, W, H, tilt,
                                  spec['lash'], spec['line_dark'])
        out = Image.fromarray(np.clip(closed, 0, 255).astype(np.uint8), 'RGB')
        px0, py0, px1, py1 = spec['patch']
        out.crop((px0, py0, px1, py1)).save(
            f'{OUT}/{name}-closed.webp', 'WEBP', quality=92, method=6)
        # Inspection strips at 5x: open on the left, closed on the right.
        open_c = im.crop((px0, py0, px1, py1))
        closed_c = out.crop((px0, py0, px1, py1))
        w5 = (px1 - px0) * 4
        h5 = (py1 - py0) * 4
        strip = Image.new('RGB', (w5 * 2 + 12, h5), (20, 17, 15))
        strip.paste(open_c.resize((w5, h5), Image.LANCZOS), (0, 0))
        strip.paste(closed_c.resize((w5, h5), Image.LANCZOS), (w5 + 12, 0))
        strip.save(f'{outdir}/{name}-eyes-4x.png')
        print(name, 'patch', spec['patch'], 'bytes',
              os.path.getsize(f'{OUT}/{name}-closed.webp'))


if __name__ == '__main__':
    main()
