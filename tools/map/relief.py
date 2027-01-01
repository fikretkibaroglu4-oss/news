#!/usr/bin/env python3
"""Natural Earth I raster (public domain) -> two small textures in the game's projection.
land.webp: soft land cover with relief, land colour spread past the coast so no sea tint shows at the edges.
sea.webp:  sea floor brightness, grey. Usage: relief.py NE1_50M_SR_W.tif OUTDIR"""
import sys, numpy as np
from PIL import Image
Image.MAX_IMAGE_PIXELS = None
src = np.asarray(Image.open(sys.argv[1]).convert("RGB")); H, W = src.shape[:2]
SCALE, LON0, X1, Y1 = 637.1, 11.0, 1725.0, 840.0          # map units; the texture spans -X1..X1, -Y1..Y1
def project_back(w):
    h = int(round(w * Y1 / X1)); x = (np.arange(w) + .5) / w * 2 * X1 - X1; y = Y1 - (np.arange(h) + .5) / h * 2 * Y1
    A = (1.340264, -.081106, .000893, .003796); t = y / SCALE
    yy = t.copy()
    for _ in range(12):
        a = yy; f = a * (A[0] + A[1]*a**2 + A[2]*a**6 + A[3]*a**8) - t; d = A[0] + 3*A[1]*a**2 + 7*A[2]*a**6 + 9*A[3]*a**8
        yy = a - f / d
    yy = np.clip(yy, -np.pi/3, np.pi/3); lat = np.arcsin(np.clip(2 / 3**.5 * np.sin(yy), -1, 1))
    d = A[0] + 3*A[1]*yy**2 + 7*A[2]*yy**6 + 9*A[3]*yy**8
    global raw_lon
    raw_lon = np.degrees((x[None, :] / SCALE) * (3 * d / (2 * 3**.5 * np.cos(yy)))[:, None])
    lon = raw_lon + LON0
    lon = (np.clip(lon, LON0 - 180, LON0 + 180) + 180) % 360 - 180
    u = np.clip(((lon + 180) / 360 * W).astype(int), 0, W - 1); v = np.clip(((90 - np.degrees(lat)) / 180 * H).astype(int), 0, H - 1)
    return u, np.broadcast_to(v[:, None], u.shape)
def box(a, r):                                              # blurred mean, wide
    for ax in (0, 1):
        q = np.pad(a.astype(np.float64), [(r + 1, r) if i == ax else (0, 0) for i in (0, 1)], mode="edge").cumsum(ax); n = a.shape[ax]
        a = (np.take(q, range(2*r+1, n + 2*r+1), ax) - np.take(q, range(n), ax)) / (2*r + 1)
    return a.astype(np.float32)
def spread(img, ok):
    out = img.copy(); hole = ~ok
    for r in (2, 6, 20, 80):
        w = box(ok.astype(np.float32), r); fill = np.stack([box(np.where(ok, img[..., c], 0), r) for c in range(img.shape[2])], -1) / np.maximum(w, 1e-4)[..., None]
        put = hole & (w > .002); out[put] = fill[put]; hole &= ~put
    out[hole] = (238, 236, 228)[:img.shape[2]] if img.shape[2] == 3 else 200
    return out
u, v = project_back(4096); p = src[v, u].astype(np.float32)
sea = (p[..., 2] > p[..., 0] + 14) & (p[..., 2] > p[..., 1] + 2)
land = spread(p, ~sea)
# Calm palette: keep hue differences, lift brightness, cut saturation, keep gentle relief.
lum = land @ np.array([.299, .587, .114], np.float32); wide = box(lum, 24); relief = np.clip((lum - wide) / 255, -.25, .25)
green = np.clip((land[..., 1] - land[..., 0]) / 24 + .45, 0, 1)[..., None]; dry = np.clip((land[..., 0] - land[..., 2] - 42) / 46, 0, 1)[..., None]; ice = np.clip((lum - 226) / 20, 0, 1)[..., None]
base = np.array([243, 240, 229.]); tone = base * (1 - green) + np.array([214, 232, 200.]) * green; tone = tone * (1 - dry * .8) + np.array([245, 234, 207.]) * dry * .8; tone = tone * (1 - ice) + np.array([250, 251, 252.]) * ice
soft = np.stack([box(tone[..., c], 3) for c in range(3)], -1)
out = np.clip(soft * (1 + relief[..., None] * .62), 0, 255).astype(np.uint8)
Image.fromarray(out).save(sys.argv[2] + "/land.webp", quality=82, method=6)
g = spread((p @ np.array([.299, .587, .114], np.float32))[..., None], sea & (v < H * .97))[..., 0]; lo, hi = np.percentile(g[sea], (4, 97))
n = np.clip((g - lo) / (hi - lo), 0, 1) * 255
# Outside the globe's outline: fade to the mean, so the map can continue as plain sea.
inside = (np.abs(raw_lon) <= 180) ; w = np.clip(box(inside.astype(np.float32), 70) * 2 - 1, 0, 1); rows = np.arange(n.shape[0])[:, None]; w = w * np.clip(rows / 90, 0, 1) * np.clip((n.shape[0] - 1 - rows) / 90, 0, 1); n = np.where(inside, n, 100) * w + 100 * (1 - w)
Image.fromarray(box(n, 2).astype(np.uint8)).resize((2048, n.shape[0] // 2), Image.LANCZOS).save(sys.argv[2] + "/sea.webp", quality=80, method=6)
print("sea share %.2f" % sea.mean(), out.shape)
