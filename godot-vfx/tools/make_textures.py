"""Generates the painted-style VFX textures in vfx/textures/ (white/grey, tinted in the engine).

smoke_puff.png : a stylized cauliflower smoke puff with three-tone toon shading, 2x2 variants in one atlas
flare.png      : a hot centre with soft rays, for flashes and sparks (additive)
wisp.png       : a curling energy wisp (additive)
Run: python3 tools/make_textures.py
"""
import math
import os
import numpy as np
from PIL import Image, ImageFilter

OUT = os.path.join(os.path.dirname(__file__), "..", "vfx", "textures")
rng = np.random.default_rng(7)


def blur(a, r):
    im = Image.fromarray(np.clip(a * 255, 0, 255).astype(np.uint8))
    return np.asarray(im.filter(ImageFilter.GaussianBlur(r))).astype(np.float32) / 255.0


def noise(n, scale):
    small = rng.random((max(2, n // scale), max(2, n // scale))).astype(np.float32)
    im = Image.fromarray((small * 255).astype(np.uint8)).resize((n, n), Image.BICUBIC)
    return np.asarray(im).astype(np.float32) / 255.0


def puff(n=256):
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32) / n
    mask = np.zeros((n, n), np.float32)
    height = np.zeros((n, n), np.float32)
    # a cluster of round lobes, bigger in the middle
    lobes = [(0.5, 0.55, 0.26)]
    for _ in range(7):
        a = rng.uniform(0, math.tau)
        d = rng.uniform(0.12, 0.24)
        lobes.append((0.5 + math.cos(a) * d, 0.55 + math.sin(a) * d * 0.8, rng.uniform(0.12, 0.19)))
    for cx, cy, r in lobes:
        d2 = ((xx - cx) ** 2 + (yy - cy) ** 2) / (r * r)
        dome = np.sqrt(np.clip(1.0 - d2, 0, 1)) * r
        height = np.maximum(height, dome)
        mask = np.maximum(mask, (d2 < 1.0).astype(np.float32))
    height = blur(height / height.max(), 1.2)
    # light from the top left, quantised to three tones
    gy, gx = np.gradient(height)
    nx, ny = -gx * 75.0, -gy * 75.0
    nz = np.ones_like(nx)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz)
    light = (nx * -0.55 + ny * -0.65 + nz * 0.55) / ln
    light = np.clip(light * 0.5 + 0.5, 0, 1)
    tone = np.where(light > 0.66, 1.0, np.where(light > 0.5, 0.7, 0.42))
    tone = blur(tone, 1.0)
    edge = blur(mask, 3.0)
    breakup = noise(n, 16) * 0.5 + noise(n, 6) * 0.5
    alpha = np.clip((edge - 0.25) * 2.2 + (breakup - 0.5) * 0.4, 0, 1)
    rgb = np.stack([tone] * 3, -1)
    return np.dstack([rgb, alpha])


def flare(n=256):
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    x = (xx - n / 2) / (n / 2)
    y = (yy - n / 2) / (n / 2)
    r = np.sqrt(x * x + y * y) + 1e-4
    a = np.arctan2(y, x)
    core = np.exp(-r * 9.0)
    glow = np.exp(-r * 3.2) * 0.45
    rays = np.zeros_like(r)
    for k, (count, width, length) in enumerate([(4, 0.035, 0.9), (4, 0.025, 0.55), (12, 0.02, 0.35)]):
        off = k * math.pi / 4
        ang = np.abs(((a + off) * count / math.tau) % 1.0 - 0.5) * math.tau / count
        rays += np.exp(-(ang / width) ** 2) * np.clip(1.0 - r / length, 0, 1) ** 1.5 * (1.0 if k == 0 else 0.6)
    v = np.clip(core + glow + rays * 0.8, 0, 1) * np.clip(1.0 - r, 0, 1) ** 0.5
    return np.dstack([np.ones((n, n, 3), np.float32), v])


def wisp(n=256):
    img = np.zeros((n, n), np.float32)
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32) / n
    for i in range(3):
        t = np.linspace(0, 1, 400)
        cx = 0.5 + (0.32 - 0.08 * i) * np.cos(t * 4.2 + i * 2.0) * (1 - t * 0.6)
        cy = 0.5 + (0.32 - 0.08 * i) * np.sin(t * 4.2 + i * 2.0) * (1 - t * 0.6)
        for j in range(0, 400, 2):
            w = 0.012 * (1 - t[j]) + 0.003
            img += np.exp(-((xx - cx[j]) ** 2 + (yy - cy[j]) ** 2) / (w * w)) * (1 - t[j]) * 0.05
    img = np.clip(blur(np.clip(img, 0, 1), 1.5) * 1.6, 0, 1)
    return np.dstack([np.ones((n, n, 3), np.float32), img])


def save(a, name):
    Image.fromarray(np.clip(a * 255, 0, 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, name))


os.makedirs(OUT, exist_ok=True)
atlas = np.zeros((512, 512, 4), np.float32)
for i in range(4):
    p = puff()
    atlas[(i // 2) * 256:(i // 2 + 1) * 256, (i % 2) * 256:(i % 2 + 1) * 256] = p
save(atlas, "smoke_puff.png")
save(flare(), "flare.png")
save(wisp(), "wisp.png")
print("written to", os.path.abspath(OUT))
