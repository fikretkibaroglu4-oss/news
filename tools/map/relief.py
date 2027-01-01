#!/usr/bin/env python3
"""Natural Earth I raster (public domain) -> three textures that wrap around the globe.
ground.webp: land colour only, very smooth.  relief.jpg: hill shading only, grey, 128 = flat.
sea.webp:    shelf and deep water, grey, very smooth.      Usage: relief.py NE1_50M_SR_W.tif OUTDIR"""
import sys, numpy as np
from PIL import Image
Image.MAX_IMAGE_PIXELS = None
src = np.asarray(Image.open(sys.argv[1]).convert("RGB")); H, W = src.shape[:2]
def sample(w):
    """Longitude and latitude stay as they are: the game wraps the textures around a sphere."""
    img = Image.fromarray(src).resize((w, w // 2), Image.LANCZOS); return np.asarray(img).astype(np.float32)
def box(a, r):
    """Blurred mean. Wraps around the world from side to side."""
    for ax in (0, 1):
        q = np.pad(a.astype(np.float64), [(r + 1, r) if i == ax else (0, 0) for i in (0, 1)], mode="wrap" if ax else "edge").cumsum(ax); n = a.shape[ax]
        a = (np.take(q, range(2*r+1, n + 2*r+1), ax) - np.take(q, range(n), ax)) / (2*r + 1)
    return a.astype(np.float32)
def soft(a, r): return box(box(box(a, r), r), r)            # three box blurs are close to a Gaussian
def spread(img, ok):
    """Carries values past the coast, so that no sea colour shows at the edge of the land, or the reverse."""
    out = img.copy(); hole = ~ok
    for r in (2, 6, 20, 80, 300):
        w = box(ok.astype(np.float32), r); fill = box(np.where(ok, img, 0), r) / np.maximum(w, 1e-4)
        put = hole & (w > .002); out[put] = fill[put]; hole &= ~put
    out[hole] = img[ok].mean(); return out
def grey(p): return p @ np.array([.299, .587, .114], np.float32)
p = sample(6144)
sea = (p[..., 2] > p[..., 0] + 14) & (p[..., 2] > p[..., 1] + 2)
# Hill shading: fine detail of the brightness, without the broad differences of colour.
lum = spread(grey(p), ~sea); shade = np.clip((box(lum, 1) - soft(lum, 14)) / 255, -.2, .2)
Image.fromarray(np.clip(128 + shade * 127 / .2, 0, 255).astype(np.uint8), "L").save(sys.argv[2] + "/relief.jpg", quality=84)
# Ground colour: four calm tones, mixed by how green, dry or icy the land is.
q, s = p[::4, ::4], sea[::4, ::4]; land = np.stack([spread(q[..., c], ~s) for c in range(3)], -1); L = grey(land)
green = np.clip((land[..., 1] - land[..., 0]) / 24 + .5, 0, 1); dry = np.clip((land[..., 0] - land[..., 2] - 42) / 46, 0, 1); ice = np.clip((L - 226) / 20, 0, 1)
green, dry, ice = soft(green, 4)[..., None], soft(dry, 4)[..., None], soft(ice, 2)[..., None]
lat = 90 - (np.arange(ice.shape[0]) + .5) / ice.shape[0] * 180; ice = np.maximum(ice, (lat < -60)[:, None, None])   # Antarctica is all ice
tone = np.array([240, 236, 210.]) * (1 - green) + np.array([178, 214, 150.]) * green
tone = tone * (1 - dry * .85) + np.array([244, 228, 188.]) * dry * .85; tone = tone * (1 - ice) + np.array([253, 254, 255.]) * ice
Image.fromarray(np.clip(tone, 0, 255).astype(np.uint8)).save(sys.argv[2] + "/ground.webp", quality=92, method=6)
# Sea: broad depth, and a light rim along the coasts.
g = spread(grey(q), s); lo, hi = np.percentile(g[s], (4, 97)); depth = soft(np.clip((g - lo) / (hi - lo), 0, 1), 5)
n = np.clip(depth * .75 + soft((~s).astype(np.float32), 5) * .7, 0, 1) * 255
Image.fromarray(n.astype(np.uint8)).convert("RGB").save(sys.argv[2] + "/sea.webp", quality=92, method=6)
print("sea share %.2f" % sea.mean(), p.shape)
