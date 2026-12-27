"""Звуки льда на земле: стена, мороз по земле, холод вокруг, оледеневший ветер. Чистый синтез, чужих записей нет.
Запуск: python3 tools/build_audio_frost.py assets/audio"""
import sys
from synth import *
out(sys.argv[1], 41)

def chips(d, n, lo, hi, k=0.05, late=1.0, power=1.0):
    """Звон осколков: n коротких стеклянных ноток, чаще в начале. late: на какой доле звука звенит последний."""
    y = np.zeros(int(d * SR))
    for i in range(n):
        s = d * late * rng.random() ** (1.0 + power); f = rng.uniform(lo, hi); x = ring(min(0.30, d - s), (f, f * 1.51, f * 2.37), k) * rng.uniform(0.35, 1.0)
        a = int(s * SR); x = x[:len(y) - a]; y[a:a + len(x)] += x
    return y / (np.abs(y).max() + 1e-9)

def snap(d, k=0.012): return band(noise(d, 0.0), 1400, 11000) * fall(d, k)          # сухой треск льда

# ---- ледяная стена
save('ice_wall_cast', mix(sweep(0.42, 320, 2400, 0.7, 0.5) * rise(0.42, 1.7), 0.30 * chips(0.42, 9, 2200, 4200, 0.05, 0.9, 0.0) * rise(0.42)), -19)
d = 1.0
save('ice_wall_rise', mix(0.9 * band(noise(d, 0.9), 45, 260) * bell(d, 0.10, 1.3), 1.0 * crackle(d, 210, 900, 7500) * bell(d, 0.12, 1.2), 0.55 * sweep(0.40, 500, 3600, 0.8, 0.3) * bell(0.40, 0.5), 0.45 * chips(d, 26, 1500, 4200, 0.07, 0.6), 0.8 * tone(d, 130, 52, 0.05) * fall(d, 0.10)), -11)
for i, k in enumerate((0.93, 1.08)):
    save(f'ice_wall_hit_{i + 1}', mix(1.0 * snap(0.34), 0.8 * tone(0.34, 260 * k, 150 * k, 0.03) * fall(0.34, 0.045), 0.40 * chips(0.34, 6, 1900 * k, 4300 * k, 0.05, 0.5)), -15)
d = 1.7
for i, k in enumerate((0.95, 1.06)):
    save(f'ice_wall_break_{i + 1}', mix(1.2 * snap(d, 0.02), 1.0 * tone(d, 120 * k, 42, 0.05) * fall(d, 0.16), 0.9 * band(noise(d, 0.4), 700, 8000) * fall(d, 0.10), 0.75 * chips(d, 60, 1300 * k, 5200 * k, 0.09, 0.75, 1.3), 0.5 * crackle(d, 160, 900, 7000) * fall(d, 0.45)), -8)
d = 1.1
save('ice_steam', mix(band(noise(d, 0.05), 2300, 9500) * bell(d, 0.06, 1.6), 0.35 * band(noise(d, 0.5), 300, 1200) * bell(d, 0.10, 1.8), 0.20 * chips(d, 7, 2400, 4600, 0.05, 0.4)), -16)

# ---- мороз по земле
save('frost_cast', mix(sweep(0.30, 900, 300, 0.8, 0.6) * bell(0.30, 0.4), 0.25 * chips(0.30, 6, 2600, 4600, 0.04, 0.9, 0.0)), -19)
d = 1.0
save('frost_run', mix(0.9 * tone(d, 150, 55, 0.04) * fall(d, 0.08), 1.0 * crackle(d, 300, 1100, 8500) * bell(d, 0.22, 1.1), 0.7 * sweep(0.75, 900, 3400, 0.7, 0.35) * bell(0.75, 0.30), 0.35 * chips(d, 24, 1900, 4800, 0.06, 0.75, 0.2)), -12)
d = 1.2
save('frost_spikes', mix(1.1 * snap(d, 0.016), 1.0 * tone(d, 170, 48, 0.045) * fall(d, 0.13), 0.9 * crackle(d, 260, 1000, 8000) * fall(d, 0.16), 0.7 * chips(d, 36, 1500, 4800, 0.08, 0.6, 1.0), 0.45 * sweep(0.22, 700, 4200, 0.8, 0.2) * bell(0.22, 0.5)), -9)
save('frost_crumbs', mix(0.7 * band(noise(0.6, 0.2), 1800, 9000) * bell(0.6, 0.15, 1.5), 0.6 * chips(0.6, 22, 2200, 5200, 0.04, 0.8, 0.2)), -15)

# ---- холод вокруг
save('chill_on', mix(sweep(0.60, 380, 2600, 0.7, 0.4) * bell(0.60, 0.45), 0.55 * chips(0.60, 12, 1700, 3600, 0.10, 0.7, 0.2), 0.5 * band(noise(0.60, 0.9), 50, 240) * bell(0.60, 0.3)), -15)
save('chill_off', mix(sweep(0.45, 2200, 420, 0.7, 0.4) * bell(0.45, 0.12), 0.35 * chips(0.45, 6, 1500, 3000, 0.08, 0.5)), -19)
d = 5.4; t = time(d)
wave = lambda f, p, k: 1 - k + k * np.sin(2 * np.pi * f * t + p)
save('chill_loop', seamless(mix(0.9 * band(noise(d, 0.6), 260, 1100) * wave(0.4, 0.0, 0.35), 0.55 * band(noise(d, 0.2), 2600, 7000) * wave(0.8, 1.7, 0.45), 0.6 * band(noise(d, 1.0), 45, 170) * wave(0.4, 2.0, 0.25), 0.16 * chips(d, 34, 2300, 5200, 0.10, 0.95, 0.0))), -19, True)

# ---- ветер стал ледяным
save('wind_ice', mix(0.8 * snap(0.5, 0.010), 0.7 * chips(0.5, 13, 2000, 5000, 0.08, 0.45, 0.5), 0.35 * sweep(0.25, 1500, 5200, 0.6, 0.2) * bell(0.25, 0.3)), -15)
