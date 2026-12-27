"""Звуки ледяного дыхания, клыков, роя искр и рывка на себя. Чистый синтез, чужих записей нет.
Запуск: python3 tools/build_audio_breath.py [assets/audio]"""
import sys
import synth
from synth import *
out(sys.argv[1] if len(sys.argv) > 1 else 'assets/audio', 83)

def save(name, x, level, ogg=False):
    if not ogg: n = min(len(x), int(0.03 * SR)); x = x.copy(); x[-n:] *= np.linspace(1, 0, n)
    synth.save(name, x, level, ogg)

def snap(d, k=0.012, lo=2200, hi=12000): return band(noise(d, 0.0), lo, hi) * fall(d, k)
def glass(d, base, k=0.2, n=5):
    f = base * np.cumprod(np.concatenate([[1.0], synth.rng.uniform(1.22, 1.55, n - 1)]))
    return ring(d, [x for x in f if x < 11000], k)
def waver(d, n, lo): return lo + (1 - lo) * np.interp(time(d), np.linspace(0, d, n), synth.rng.uniform(0, 1, n))

# ---------- дыхание: вдох, выдох, ровная метель ----------
d = 0.34
save('ice_breath_in', mix(1.0 * sweep(d, 500, 2600, 0.7, 0.3) * rise(d, 1.6) * np.minimum(1, (d - time(d)) / 0.04), 0.35 * band(noise(d, 0.2), 3000, 8000) * rise(d, 2.4)), -19)
d = 0.8
save('ice_breath', mix(1.2 * band(noise(d, 0.35), 350, 3800) * bell(d, 0.10, 1.2) ** 1.3, 0.7 * sweep(d, 3800, 1300, 0.6, 0.2) * bell(d, 0.08, 1.2), 0.45 * glass(d, 1650, 0.22, 5), 0.5 * tone(d, 190, 80, 0.05) * fall(d, 0.09), 0.35 * crackle(d, 160, 2500, 9000) * fall(d, 0.25)), -13)
d = 3.4
wind = band(noise(d, 0.45), 260, 1500) * waver(d, 26, 0.6) + 0.75 * band(noise(d, 0.2), 1800, 6500) * waver(d, 40, 0.5)
howl = sum(np.sin(2 * np.pi * np.cumsum(f * (1 + 0.035 * np.interp(time(d), np.linspace(0, d, 14), synth.rng.uniform(-1, 1, 14)))) / SR) * a for f, a in ((410, 0.05), (655, 0.035)))
save('ice_breath_loop', seamless(mix(wind, howl, 0.22 * crackle(d, 70, 3000, 9500))), -17, True)

# ---------- клыки ----------
d = 0.7; y = np.zeros(int(d * SR))
for q in range(12):                                     # трещит всё чаще: сейчас ударит
    i = int((1 - (1 - q / 12) ** 1.8) * 0.58 * SR); g = snap(0.05, 0.004 + 0.003 * synth.rng.random(), synth.rng.uniform(1300, 2800), 9000) * (0.35 + 0.65 * q / 12); y[i:i + len(g)] += g
save('ice_spikes_mark', mix(y, 0.35 * sweep(d, 600, 2400, 0.3, 0.3) * rise(d, 1.8)), -16)
for i, k in enumerate((0.93, 1.07)):
    d = 1.1
    save(f'ice_spikes_{i + 1}', mix(1.4 * snap(d, 0.020, 900, 12000), 1.2 * tone(d, 170 * k, 46, 0.05) * fall(d, 0.15), 0.8 * sweep(0.2, 700 * k, 5200, 0.6, 0.2) * bell(0.2, 0.7, 1.1), 0.8 * at(0.04, snap(d - 0.04, 0.014, 1500)), 0.7 * glass(d, 1300 * k, 0.24, 6), 0.7 * crackle(d, 320, 1200, 9000) * fall(d, 0.16)), -8)

# ---------- рой искр ----------
d = 0.6
save('fire_swarm', mix(0.9 * sweep(d, 500, 2200, 0.7, 0.45) * bell(d, 0.55, 1.2), 0.8 * crackle(d, 90, 900, 5200) * rise(d, 0.6), *[0.30 * at(0.055 * q, tone(0.25, 520 + 130 * q, 760 + 150 * q, 0.04) * fall(0.25, 0.05)) for q in range(5)]), -17)
for i, k in enumerate((0.92, 1.0, 1.09)):
    d = 0.3
    save(f'spark_fly_{i + 1}', mix(1.0 * sweep(d, 2600 * k, 700 * k, 0.6, 0.4) * bell(d, 0.12, 1.2), 0.5 * tone(d, 900 * k, 380 * k, 0.05) * fall(d, 0.05), 0.5 * crackle(d, 140, 1200, 6000) * fall(d, 0.12)), -16)
for i, k in enumerate((0.94, 1.08)):
    d = 0.32
    save(f'spark_pop_{i + 1}', mix(1.1 * band(noise(d, 0.4), 300, 5200) * fall(d, 0.035), 0.9 * tone(d, 330 * k, 95, 0.03) * fall(d, 0.05), 0.6 * crackle(d, 200, 1000, 6000) * fall(d, 0.09)), -14)

# ---------- рывок на себя: свист нарастает и обрывается хлопком ----------
d = 0.75; n = int(0.30 * SR); y = np.zeros(int(d * SR))
suck = mix(1.1 * sweep(0.30, 420, 3000, 0.7, 0.4), 0.5 * band(noise(0.30, 0.6), 160, 900)) * rise(0.30, 1.5)
y[:len(suck)] += suck
save('wind_pull', mix(y, at(0.29, mix(1.3 * band(noise(0.45, 0.5), 180, 3400) * fall(0.45, 0.05), 1.0 * tone(0.45, 150, 55, 0.04) * fall(0.45, 0.08)))), -11)
