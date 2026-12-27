"""Звуки рыцаря: чистый синтез, чужих записей нет. Запуск: python3 tools/build_audio_knight.py assets/audio"""
import os, subprocess, sys
import numpy as np
OUT, SR = sys.argv[1], 44100
rng = np.random.default_rng(31)

def band(x, lo, hi, soft=0.35):
    n = len(x); S = np.fft.rfft(x, n + 2048); q = np.maximum(np.fft.rfftfreq(n + 2048, 1 / SR), 1e-3)
    return np.fft.irfft(S / (1 + (lo / q) ** (2 / soft)) / (1 + (q / hi) ** (2 / soft)), n + 2048)[:n]

def noise(d, tilt=0.5):
    n = int(d * SR); S = np.fft.rfft(rng.standard_normal(n)); S *= np.maximum(np.fft.rfftfreq(n, 1 / SR), 20) ** -tilt
    x = np.fft.irfft(S, n); return x / np.abs(x).max()

def sweep(d, f0, f1, width=0.5, tilt=0.4):
    x, w = noise(d, tilt), int(0.03 * SR); y = np.zeros(len(x) + w * 2); win = np.hanning(w * 2)
    for i in range(0, len(x) - w * 2, w):
        f = f0 * (f1 / f0) ** (i / len(x)); y[i:i + w * 2] += band(x[i:i + w * 2], f * (1 - width / 2), f * (1 + width)) * win
    return y[:len(x)] / (np.abs(y).max() + 1e-9)

T = lambda d: np.arange(int(d * SR)) / SR
def bell(d, peak, power=2.0):
    t = np.linspace(0, 1, int(d * SR)); return np.where(t < peak, (t / peak) ** power, ((1 - t) / (1 - peak)) ** power)
def fall(d, tau, a=0.002): t = T(d); return np.minimum(t / a, 1) * np.exp(-t / tau)

def steel(d, base, tau, spread=0.004):
    """Звон металла: частоты стальной полосы не кратны друг другу, верхние гаснут быстрее."""
    y = np.zeros(int(d * SR)); t = T(d)
    for i, (k, g) in enumerate(((1.0, 1.0), (2.76, 0.8), (5.40, 0.55), (8.93, 0.35), (13.3, 0.2))):
        for s in (-1, 1): y += g * np.sin(2 * np.pi * base * k * (1 + s * spread) * t + rng.uniform(0, 6.28)) * np.exp(-t / (tau / (1 + 0.55 * i)))
    return y / np.abs(y).max()

def thud(d, f0, f1, tau): return np.sin(2 * np.pi * np.cumsum(f1 + (f0 - f1) * np.exp(-T(d) / 0.03)) / SR) * fall(d, tau)

def mix(*xs):
    """Каждый слой: звук и сдвиг в секундах."""
    xs = [x if isinstance(x, tuple) else (x, 0.0) for x in xs]
    y = np.zeros(max(len(x) + int(a * SR) for x, a in xs))
    for x, a in xs: y[int(a * SR):int(a * SR) + len(x)] += x
    return y

def save(name, x, level):
    w = band(x, 90, 9000); e = np.sqrt(np.convolve(w * w, np.ones(2205) / 2205, 'same')).max()
    x = np.clip(np.tanh(x * 10 ** (level / 20) / (e + 1e-9)), -0.99, 0.99)
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', '1', '-i', '-', '-c:a', 'pcm_s16le', os.path.join(OUT, name + '.wav')], input=x.astype(np.float32).tobytes(), check=True)

def plates(n, d, base, gap):
    """Латы на ходу: несколько коротких глухих лязгов вразнобой."""
    return mix(*[(steel(d, base * rng.uniform(0.8, 1.3), 0.018) * rng.uniform(0.4, 1.0) + 0.7 * band(noise(d, 0.3), 700, 4200) * fall(d, 0.012), rng.uniform(0, gap)) for _ in range(n)])

def main():
    for i, k in enumerate((0.94, 1.0, 1.07)):
        save(f'sword_{i + 1}', mix(sweep(0.24, 1300 * k, 4200 * k, 0.6, 0.3) * bell(0.24, 0.38, 1.6), 0.5 * sweep(0.26, 380 * k, 1100 * k, 0.8, 0.6) * bell(0.26, 0.36), (0.05 * steel(0.3, 1900 * k, 0.09), 0.05)), -16)
        save(f'sword_hit_{i + 1}', mix(1.0 * band(noise(0.16, 0.1), 1800, 9000) * fall(0.16, 0.016), 0.9 * band(noise(0.2, 0.7), 90, 520 * k) * fall(0.2, 0.045), 0.32 * steel(0.35, 980 * k, 0.05), 0.8 * thud(0.2, 190 * k, 70, 0.05)), -12)
    for i, k in enumerate((0.95, 1.06)):
        save(f'sword_heavy_{i + 1}', mix(sweep(0.34, 620 * k, 3000 * k, 0.7, 0.4) * bell(0.34, 0.42, 1.8), 1.0 * sweep(0.36, 170 * k, 560 * k, 0.9, 0.7) * bell(0.36, 0.42)), -12)
        save(f'sword_ground_{i + 1}', mix(0.8 * steel(0.7, 610 * k, 0.13), 1.1 * band(noise(0.25, 0.3), 500, 6000) * fall(0.25, 0.02), 1.2 * thud(0.35, 150 * k, 46, 0.09), 0.5 * band(noise(0.5, 0.8), 120, 1500) * fall(0.5, 0.1)), -12)
        save(f'sword_broken_{i + 1}', mix(0.9 * steel(0.5, 1240 * k, 0.09), 0.7 * band(noise(0.2, 0.2), 1500, 8000) * fall(0.2, 0.018), 0.8 * thud(0.2, 210, 80, 0.045)), -15)
        save(f'armor_hit_{i + 1}', mix(0.8 * steel(0.35, 430 * k, 0.05), 0.9 * band(noise(0.18, 0.4), 260, 2600) * fall(0.18, 0.03), 0.9 * thud(0.22, 170 * k, 60, 0.06)), -15)
        save(f'armor_{i + 1}', mix(plates(5, 0.12, 900 * k, 0.22), 0.5 * sweep(0.3, 900, 500, 0.8, 0.5) * bell(0.3, 0.3)), -23)
    for i, k in enumerate((0.92, 0.98, 1.04, 1.1)):
        save(f'knight_step_{i + 1}', mix(0.9 * band(noise(0.14, 0.7), 80, 900 * k) * fall(0.14, 0.03), 0.8 * thud(0.14, 120 * k, 60, 0.035), (0.5 * plates(3, 0.09, 1100 * k, 0.05), 0.012)), -27)
    save('sword_ready', mix(0.7 * steel(0.55, 2350, 0.16, 0.002), 0.35 * sweep(0.2, 3000, 8200, 0.4, 0.1) * bell(0.2, 0.5)), -19)
    save('knight_death', mix(1.0 * thud(0.5, 140, 42, 0.13), 0.8 * steel(0.6, 330, 0.09), (plates(7, 0.16, 760, 0.30), 0.10), (1.0 * thud(0.4, 120, 40, 0.10), 0.55), (1.2 * plates(9, 0.2, 640, 0.22), 0.55), (0.5 * steel(0.9, 820, 0.2), 0.72)), -12)

if __name__ == '__main__': main()
