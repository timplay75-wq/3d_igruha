"""Звуки льда: сосулька, луч, оковы, град, раскол и сам холод на телах. Чистый синтез, чужих записей нет.
Запуск: python3 tools/build_audio_ice.py [assets/audio]"""
import sys
import synth
from synth import *
out(sys.argv[1] if len(sys.argv) > 1 else 'assets/audio', 61)

def save(name, x, level, ogg=False):
    """То же, что в synth, но хвост сходит на нет: звук не щёлкает в конце."""
    if not ogg: n = min(len(x), int(0.03 * SR)); x = x.copy(); x[-n:] *= np.linspace(1, 0, n)
    synth.save(name, x, level, ogg)

def snap(d, k=0.012, lo=2200, hi=12000):
    """Хлёсткий щелчок: лёд треснул."""
    return band(noise(d, 0.0), lo, hi) * fall(d, k)

def glass(d, base, k=0.2, n=5):
    """Звон ледышки: тона вразнобой, поэтому не нота, а стекло."""
    f = base * np.cumprod(np.concatenate([[1.0], synth.rng.uniform(1.22, 1.55, n - 1)]))
    return ring(d, [x for x in f if x < 11000], k)

def tinkle(d, n, lo, hi, first=0.0, last=1.0, k=0.05, loud=1.0):
    """Осколки сыплются: n коротких звонов в случайные миги, к концу тише."""
    y = np.zeros(int(d * SR))
    for t in np.sort(synth.rng.uniform(first, last, n) ** 1.3 * d * 0.85):
        g = glass(0.22, synth.rng.uniform(lo, hi), k, 3) * synth.rng.uniform(0.3, 1.0) * loud * (1 - 0.7 * t / d)
        i = int(t * SR); m = min(len(g), len(y) - i); y[i:i + m] += g[:m]
    return y

# ---------- холод на телах ----------
for i, k in enumerate((0.94, 1.06)):
    d = 0.75
    save(f'freeze_{i + 1}', mix(1.2 * snap(d, 0.010), 0.8 * sweep(0.24, 1500 * k, 8200 * k, 0.5, 0.1) * bell(0.24, 0.55, 1.3), 0.7 * crackle(d, 260, 1500, 9000) * fall(d, 0.13), 0.55 * at(0.05, glass(d - 0.05, 1750 * k, 0.22)), 0.7 * tone(d, 170, 62, 0.03) * fall(d, 0.07)), -11)
for i, k in enumerate((0.92, 1.08)):
    d = 1.15
    save(f'ice_smash_{i + 1}', mix(1.4 * snap(d, 0.022, 900, 12000), 1.25 * tone(d, 150 * k, 44, 0.05) * fall(d, 0.16), 0.9 * band(noise(d, 0.6), 200, 2600) * fall(d, 0.07), 0.9 * crackle(d, 420, 1200, 9000) * fall(d, 0.20), 0.75 * glass(d, 1250 * k, 0.20, 6), 0.9 * tinkle(d, 26, 1900, 5200, 0.02, 1.0)), -8)
for i, k in enumerate((0.95, 1.07)):
    d = 0.85
    save(f'ice_fall_{i + 1}', mix(0.5 * snap(d, 0.014, 1500), 0.9 * tinkle(d, 17, 2100 * k, 5200 * k), 0.45 * crackle(d, 150, 1500, 8000) * fall(d, 0.25)), -16)
save('ice_hiss', mix(band(noise(0.9, 0.1), 2600, 9500) * bell(0.9, 0.06, 1.2) ** 1.4, 0.6 * band(noise(0.9, 0.6), 400, 1800) * bell(0.9, 0.05, 1.3) ** 2), -17)
save('ice_grip', mix(1.0 * snap(0.6, 0.011, 1700), 0.6 * at(0.055, snap(0.5, 0.009, 2400)), 0.35 * at(0.11, snap(0.45, 0.008, 3000)), 0.6 * glass(0.6, 1350, 0.16), 0.9 * tone(0.6, 210, 85, 0.03) * fall(0.6, 0.06)), -12)
d = 0.42; y = np.zeros(int(d * SR))
for q in range(9):                                      # трещит всё чаще
    i = int((1 - (1 - q / 9) ** 1.7) * 0.36 * SR); g = snap(0.05, 0.004 + 0.003 * synth.rng.random(), synth.rng.uniform(1400, 3000), 9000) * (0.45 + 0.55 * q / 9); y[i:i + len(g)] += g
save('ice_creak', mix(y, 0.25 * sweep(d, 700, 1900, 0.25, 0.3) * rise(d, 1.5)), -17)

# ---------- сосулька ----------
for i, k in enumerate((0.92, 1.0, 1.1)):
    d = 0.32
    save(f'icicle_{i + 1}', mix(0.9 * sweep(d, 2100 * k, 6400 * k, 0.45, 0.2) * bell(d, 0.22, 1.2) ** 1.3, 0.55 * snap(d, 0.006, 2600), 0.5 * glass(d, 2300 * k, 0.09, 4)), -15)
for i, k in enumerate((0.95, 1.08)):
    d = 0.5
    save(f'icicle_hit_{i + 1}', mix(1.2 * snap(d, 0.012, 1300), 0.55 * tone(d, 260 * k, 120, 0.02) * fall(d, 0.035), 0.5 * glass(d, 1900 * k, 0.10, 5), 0.75 * tinkle(d, 8, 2400, 6000, 0.02, 0.8)), -13)

# ---------- ледяной луч ----------
d = 0.7
save('ice_beam', mix(1.0 * snap(d, 0.014, 1500), 0.9 * sweep(d, 900, 5200, 0.6, 0.2) * bell(d, 0.18, 1.1) ** 1.2, 0.6 * glass(d, 1500, 0.22, 6), 0.4 * tone(d, 330, 140, 0.05) * fall(d, 0.12)), -13)
d = 3.4; q = time(d)
hum = sum(np.sin(2 * np.pi * f * q + 0.7 * np.sin(2 * np.pi * w * q + w)) * (0.62 + 0.38 * np.sin(2 * np.pi * v * q + f)) * a for f, w, v, a in ((1318, 5.1, 2.3, 0.5), (1975, 6.7, 3.1, 0.38), (2637, 4.3, 5.2, 0.26), (3710, 7.9, 4.1, 0.16), (330, 3.1, 1.3, 0.35)))
wash = band(noise(d, 0.15), 2400, 8200) * (0.7 + 0.3 * np.interp(q, np.linspace(0, d, 30), synth.rng.uniform(0, 1, 30)))
save('ice_beam_loop', seamless(mix(0.34 * hum, 0.95 * wash, 0.45 * band(noise(d, 0.7), 180, 900), 0.5 * crackle(d, 26, 1600, 9000)), 0.4), -17, True)

# ---------- оковы ----------
save('shackles_link', mix(1.0 * snap(0.22, 0.005, 1800), 0.8 * glass(0.22, 1450, 0.07, 4), 0.35 * tone(0.22, 420, 300, 0.01) * fall(0.22, 0.02)), -17)
save('shackles_ready', mix(0.8 * snap(0.6, 0.008, 1800), 1.0 * glass(0.6, 1650, 0.24, 6), 0.4 * at(0.05, glass(0.5, 2480, 0.16, 4))), -14)
d = 0.55
save('shackles', mix(0.9 * sweep(d, 420, 1700, 0.7, 0.4) * bell(d, 0.2, 1.2) ** 1.3, 0.5 * sweep(d, 2600, 5200, 0.4, 0.1) * bell(d, 0.16, 1.2) ** 1.6, 0.55 * snap(d, 0.008, 1800), 0.35 * glass(d, 1150, 0.16, 5)), -13)
d = 0.8
save('shackles_hit', mix(1.2 * snap(d, 0.010, 1400), 0.9 * tone(d, 230, 92, 0.03) * fall(d, 0.07), 1.0 * at(0.17, snap(d - 0.17, 0.014, 900)), 0.9 * at(0.17, tone(d - 0.17, 300, 120, 0.02) * fall(d - 0.17, 0.05)), 0.6 * at(0.18, glass(d - 0.18, 1080, 0.2, 6)), 0.35 * at(0.2, tinkle(d - 0.2, 6, 2400, 5200))), -11)

# ---------- град ----------
d = 0.8
save('hail', mix(0.9 * sweep(d, 500, 3200, 0.7, 0.3) * rise(d, 1.4), 0.5 * crackle(d, 60, 2200, 9000) * rise(d, 1.2), 0.3 * at(0.1, glass(d - 0.1, 1900, 0.3, 5))), -15)
save('hail_mark', mix(0.8 * snap(0.5, 0.008, 2000), 0.7 * glass(0.5, 2100, 0.18, 5), 0.5 * sweep(0.5, 3800, 1500, 0.4, 0.1) * bell(0.5, 0.15, 1.2) ** 1.4), -17)
for i, k in enumerate((0.88, 1.0, 1.13)):
    d = 0.42
    save(f'hail_hit_{i + 1}', mix(1.0 * tone(d, 170 * k, 70, 0.02) * fall(d, 0.05), 0.9 * band(noise(d, 0.5), 300, 2400) * fall(d, 0.025), 0.9 * snap(d, 0.010, 1500), 0.45 * tinkle(d, 6, 2200 * k, 5600 * k, 0.03, 0.8)), -15)
d = 3.2; q = time(d)
save('hail_loop', seamless(mix(0.8 * band(noise(d, 0.6), 350, 1500) * (0.7 + 0.3 * np.sin(2 * np.pi * 0.63 * q)), 0.5 * band(noise(d, 0.1), 3000, 8500) * (0.6 + 0.4 * np.sin(2 * np.pi * 0.94 * q + 1)), 0.9 * crackle(d, 90, 1800, 8000)), 0.4), -20, True)

# ---------- раскол ----------
d = 0.34
save('shatter_rise', mix(1.0 * sweep(d, 700, 4200, 0.5, 0.2) * rise(d, 1.5), 0.6 * crackle(d, 130, 1800, 9000) * rise(d, 1.2), 0.25 * glass(d, 1700, 0.12, 4)), -17)
for i, k in enumerate((0.94, 1.06)):
    d = 1.35                                            # удар, потом треск бежит прочь: щелчки всё реже и тише
    y = np.zeros(int(d * SR))
    for q in range(15):
        j = int((0.02 + 0.62 * (q / 15) ** 1.35) * SR); g = snap(0.12, 0.006 + 0.010 * synth.rng.random(), synth.rng.uniform(900, 2400), 10000) * (1 - 0.055 * q) * synth.rng.uniform(0.5, 1.0); y[j:j + len(g)] += g
    save(f'shatter_{i + 1}', mix(1.35 * tone(d, 128 * k, 38, 0.06) * fall(d, 0.20), 1.0 * band(noise(d, 0.7), 120, 1500) * fall(d, 0.10), 1.1 * snap(d, 0.020, 800, 12000), 0.95 * y, 0.6 * at(0.04, crackle(d - 0.04, 300, 1100, 8000) * fall(d - 0.04, 0.22)), 0.55 * glass(d, 980 * k, 0.22, 6), 0.6 * at(0.12, tinkle(d - 0.12, 18, 2000, 5200))), -9)
