"""Следы на стенах: копоть с углями и разрез в камне. Запуск: python3 tools/build_textures_outpost.py assets/textures"""
import sys
import numpy as np
from PIL import Image
OUT = sys.argv[1]; rng = np.random.default_rng(11)
sm = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))

def fbm(h, w, per, octaves=5, stretch=1.0):
    """Плавный шум: складываем случайные сетки разной частоты."""
    y, x = np.mgrid[0:h, 0:w].astype(float); out = np.zeros((h, w)); g = 1.0
    for k in range(octaves):
        s = per / 2 ** k; q = rng.uniform(0, 1, (int(h / s / stretch) + 3, int(w / s) + 3)); fy, fx = y / s / stretch, x / s
        iy, ix = fy.astype(int), fx.astype(int); ty, tx = fy - iy, fx - ix; ty, tx = ty * ty * (3 - 2 * ty), tx * tx * (3 - 2 * tx)
        out += g * ((q[iy, ix] * (1 - tx) + q[iy, ix + 1] * tx) * (1 - ty) + (q[iy + 1, ix] * (1 - tx) + q[iy + 1, ix + 1] * tx) * ty); g *= 0.5
    return (out - out.min()) / (out.max() - out.min())

def save(name, rgb, a=None):
    q = np.clip(np.dstack(rgb if a is None else (*rgb, a)) * 255, 0, 255).astype(np.uint8); Image.fromarray(q).save(f'{OUT}/{name}.png')

def soot(n=256):
    y, x = np.mgrid[0:n, 0:n] / (n - 1) * 2 - 1                    # y вниз, как в картинке
    big, lick, fine = fbm(n, n, 70), fbm(n, n, 26, 4, 3.4), fbm(n, n, 12, 4)
    up = np.where(y - 0.22 < 0, 0.74, 1.35)                        # огонь тянется вверх: пятно каплей
    r = np.hypot(x * (1.12 + 0.25 * np.clip(-y, 0, 1)), (y - 0.22) * up)
    s = 1 - r + (big - 0.5) * 0.50 + (lick - 0.5) * 0.55 * sm(0.3, -0.7, y)
    a = sm(0.05, 0.62, s) * sm(1.0, 0.86, np.maximum(abs(x), abs(y)))
    a = np.clip(a * (0.80 + 0.30 * fine), 0, 1)
    for _ in range(46):                                            # брызги вокруг
        t, d = rng.uniform(0, 6.28), rng.uniform(0.55, 0.92); q = np.hypot(x - np.cos(t) * d * 0.9, y - 0.12 - np.sin(t) * d * 0.8); a = np.maximum(a, 0.8 * sm(rng.uniform(0.012, 0.035), 0.004, q))
    tone = 0.020 + 0.035 * fine + 0.05 * sm(0.55, 0.1, s)
    save('soot', (tone * 1.15, tone, tone * 0.95), a * 0.93)
    # угли горят жилками внутри пятна и гаснут первыми
    vein = 1 - np.abs(fbm(n, n, 19, 4) * 2 - 1); hot = sm(0.74, 0.98, vein) * sm(0.38, 0.85, s) + 0.75 * sm(0.72, 1.02, s) * fine
    hot = np.clip(hot, 0, 1); save('soot_glow', (hot, hot * (0.18 + 0.42 * hot), hot * hot * 0.10))

def cut(w=512, h=128):
    y, x = np.mgrid[0:h, 0:w].astype(float); u = x / (w - 1) * 2 - 1; v = (y / (h - 1) * 2 - 1)
    wob = (fbm(1, w, 60, 4)[0] - 0.5)[None, :] * 0.10; body = np.clip(1 - np.abs(u) ** 2.2, 0, 1) ** 0.8    # к концам сходит на нет
    v = v - wob; chip = fbm(h, w, 14, 3)
    wide = 0.20 * body * (0.72 + 0.75 * chip); d = np.abs(v)
    groove = sm(1.0, 0.45, d / np.maximum(wide, 1e-3)) * sm(0.0, 0.12, body)
    edge = sm(2.3, 1.2, d / np.maximum(wide, 1e-3)) * sm(0.06, 0.3, body) * sm(0.32, 0.62, chip)            # сколы по краям светлее камня
    thin = np.zeros_like(d)
    for off, k, sh in ((0.44, 0.55, -0.16), (-0.50, 0.42, 0.20), (0.66, 0.3, 0.3)): b = np.clip(1 - np.abs((u - sh) / k) ** 2, 0, 1); thin = np.maximum(thin, sm(0.055, 0.02, np.abs(v - off * (0.8 + 0.2 * u))) * b)
    dark = np.clip(groove + 0.75 * thin, 0, 1); a = np.clip(dark * 0.95 + edge * 0.62, 0, 1); m = dark / np.maximum(dark + edge * (1 - dark) * 0.9, 1e-3)
    tone = m * 0.018 + (1 - m) * (0.40 + 0.16 * chip); save('cut', (tone * 0.97, tone, tone * 1.04), a)
    g = np.clip(sm(0.9, 0.1, d / np.maximum(wide * 1.25, 1e-3)) * body + 0.7 * thin, 0, 1); save('cut_glow', (g, g, g))
    # рельеф: стенки разреза ловят свет
    deep = -(sm(1.25, 0.0, d / np.maximum(wide, 1e-3)) * sm(0.0, 0.12, body) + 0.35 * thin) * 9.0; gy, gx = np.gradient(deep); k = 1 / np.sqrt(gx * gx + gy * gy + 1); save('cut_n', ((-gx * k + 1) / 2, (gy * k + 1) / 2, (k + 1) / 2))

soot(); cut(); print('ok')
