"""Звуки ветра: чистый синтез, чужих записей нет. Запуск: python3 tools/build_audio_wind.py assets/audio"""
import os, subprocess, sys
import numpy as np
OUT, SR = sys.argv[1], 44100
rng = np.random.default_rng(23)

def band(x, lo, hi, soft=0.35):
    n = len(x); S = np.fft.rfft(x, n + 2048); q = np.maximum(np.fft.rfftfreq(n + 2048, 1 / SR), 1e-3)
    return np.fft.irfft(S / (1 + (lo / q) ** (2 / soft)) / (1 + (q / hi) ** (2 / soft)), n + 2048)[:n]

def noise(d, tilt=0.5):
    n = int(d * SR); S = np.fft.rfft(rng.standard_normal(n)); S *= np.maximum(np.fft.rfftfreq(n, 1 / SR), 20) ** -tilt
    x = np.fft.irfft(S, n); return x / np.abs(x).max()

def sweep(d, f0, f1, width=0.5, tilt=0.4):
    """Свист: шум, у которого полоса едет от f0 к f1. Складываем из коротких кусков."""
    x, w = noise(d, tilt), int(0.03 * SR); y = np.zeros(len(x) + w * 2); win = np.hanning(w * 2)
    for i in range(0, len(x) - w * 2, w):
        f = f0 * (f1 / f0) ** (i / len(x)); y[i:i + w * 2] += band(x[i:i + w * 2], f * (1 - width / 2), f * (1 + width)) * win
    return y[:len(x)] / (np.abs(y).max() + 1e-9)

def bell(d, peak, power=2.0):
    t = np.linspace(0, 1, int(d * SR)); return np.where(t < peak, (t / peak) ** power, ((1 - t) / (1 - peak)) ** power)

def mix(*xs):
    y = np.zeros(max(len(x) for x in xs))
    for x in xs: y[:len(x)] += x
    return y

def save(name, x, level, ogg=False):
    w = band(x, 90, 9000); e = np.sqrt(np.convolve(w * w, np.ones(2205) / 2205, 'same')).max()
    x = np.clip(np.tanh(x * 10 ** (level / 20) / (e + 1e-9)), -0.99, 0.99)
    enc = ['-c:a', 'libvorbis', '-q:a', '5'] if ogg else ['-c:a', 'pcm_s16le']
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', '1', '-i', '-', *enc, os.path.join(OUT, name + ('.ogg' if ogg else '.wav'))], input=x.astype(np.float32).tobytes(), check=True)

for i, k in enumerate((0.92, 1.0, 1.09)):
    save(f'blade_{i + 1}', mix(sweep(0.15, 9000 * k, 2400 * k, 0.6, 0.2) * bell(0.15, 0.08, 1.4), 0.45 * sweep(0.30, 3400 * k, 700 * k) * bell(0.30, 0.10), 0.35 * sweep(0.20, 700 * k, 220 * k) * bell(0.20, 0.12)), -14)
for i, k in enumerate((0.95, 1.07)):
    save(f'blade_hit_{i + 1}', mix(band(noise(0.22, 0.1), 1500 * k, 9000) * np.exp(-np.arange(int(0.22 * SR)) / SR / 0.03), 0.9 * band(noise(0.22, 0.7), 90, 420 * k) * np.exp(-np.arange(int(0.22 * SR)) / SR / 0.05)), -14)
for i, k in enumerate((0.94, 1.06)):
    save(f'gust_{i + 1}', mix(sweep(0.75, 420 * k, 1500 * k, 0.9, 0.7) * bell(0.75, 0.22), 1.0 * band(noise(0.75, 0.9), 50, 260) * bell(0.75, 0.16)), -12)
save('vortex_cast', mix(sweep(0.5, 300, 1300, 0.8, 0.6) * np.linspace(0, 1, int(0.5 * SR)) ** 1.6, 0.6 * band(noise(0.5, 0.9), 50, 220) * np.linspace(0, 1, int(0.5 * SR))), -18)
d = 4.4; t = np.arange(int(d * SR)) / SR
turn = lambda f, p: 0.6 + 0.4 * np.sin(2 * np.pi * f * t + p)
x = mix(band(noise(d, 0.7), 160, 900) * turn(2.5, 0), 0.45 * band(noise(d, 0.4), 900, 2600) * turn(2.5, 2.0), 0.9 * band(noise(d, 1.0), 40, 170) * turn(1.25, 1.0))
n = int(0.4 * SR); a = np.linspace(0, 1, n); y = x[:-n].copy(); y[:n] = y[:n] * np.sqrt(a) + x[-n:] * np.sqrt(1 - a)
save('vortex_loop', y, -16, True)

# полный фаербол в вихре: полсекунды втягивает, потом большой взрыв с долгим хвостом
d = 0.52; n = int(d * SR); up = np.linspace(0, 1, n) ** 2.4
save('storm_in', mix(sweep(d, 260, 3000, 0.8, 0.5)[:n] * up, 0.7 * band(noise(d, 0.9), 45, 240)[:n] * up, 0.35 * np.sin(2 * np.pi * np.cumsum(np.linspace(60, 210, n)) / SR) * up), -13)
d = 2.6; t = np.arange(int(d * SR)) / SR; fall = lambda k: np.exp(-t / k)
hit = np.sin(2 * np.pi * np.cumsum(28 + 74 * np.exp(-t / 0.07)) / SR) * fall(0.42)
crack = np.where(rng.random(len(t)) < 0.0011, rng.uniform(-1, 1, len(t)), 0) * fall(0.8) * 6
save('storm_boom', mix(1.25 * hit, 0.95 * band(noise(d, 0.5), 180, 5200) * fall(0.09), 1.0 * band(noise(d, 0.8), 60, 900) * fall(0.36), 0.55 * band(noise(d, 1.0), 40, 420) * fall(0.95), 0.4 * band(crack, 700, 6000)), -7)
