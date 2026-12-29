"""Звуки общей карты: капли, ручей, водопад, луг, птицы, кашель, осыпь, пробуждение маны. Чистый синтез, чужих записей нет.
Запуск: python3 tools/build_audio_world.py [assets/audio]"""
import os, subprocess, sys
import synth
from synth import *
out(sys.argv[1] if len(sys.argv) > 1 else 'assets/audio', 91)
R = synth.rng

def save(name, x, level, ogg=False):
    if not ogg: n = min(len(x), int(0.03 * SR)); x = x.copy(); x[-n:] *= np.linspace(1, 0, n)
    synth.save(name, x, level, ogg)
    if ogg: return
    p = os.path.join(synth._dir, name + '.wav')          # выше 11 кГц тут ничего нет, поэтому пишем вдвое короче
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', p, '-ar', '22050', p + '.tmp.wav'], check=True); os.replace(p + '.tmp.wav', p)

def waver(d, n, lo): return lo + (1 - lo) * np.interp(time(d), np.linspace(0, d, n), R.uniform(0, 1, n))
def hall(x, long=1.6, wet=0.35, hi=4200):
    """Эхо каменного зала."""
    n = len(x) + int(long * SR); ir = band(noise(long, 0.35), 180, hi) * fall(long, long / 5); ir /= np.sqrt((ir ** 2).sum())
    y = np.fft.irfft(np.fft.rfft(x, n * 2) * np.fft.rfft(ir, n * 2))[:n] * wet; y[:len(x)] += x; return y
def plop(f, d=0.12): 
    t = time(d); return np.sin(2 * np.pi * np.cumsum(f * (1 + 1.6 * t / d)) / SR) * np.exp(-t / 0.022) * np.minimum(1, t / 0.002)

# ---------- капли в пустом зале ----------
for i, f in enumerate((900, 1240, 1610)):
    save(f'drip_{i + 1}', hall(mix(plop(f), at(0.07, 0.35 * plop(f * 1.35))), 1.8, 0.5), -20)

# ---------- вода ----------
def bubbles(d, count, lo, hi):
    y = np.zeros(int((d + 0.2) * SR))
    for _ in range(int(count * d)):
        g = plop(R.uniform(lo, hi), R.uniform(0.05, 0.12)) * R.uniform(0.1, 1.0) ** 2; i = int(R.uniform(0, d) * SR); y[i:i + len(g)] += g
    return y[:int(d * SR)]
d = 6.4
save('stream_loop', seamless(mix(0.55 * band(noise(d, 0.5), 300, 2600) * waver(d, 60, 0.6), 0.55 * bubbles(d, 55, 380, 1500), 0.12 * band(noise(d, 0.1), 3000, 8000) * waver(d, 90, 0.4))), -20, True)
save('waterfall_loop', seamless(mix(1.0 * band(noise(d, 0.62), 90, 3200) * waver(d, 40, 0.8), 0.25 * band(noise(d, 0.2), 2500, 9000) * waver(d, 70, 0.6))), -18, True)

# ---------- луг: ветер в траве и сверчки вдали ----------
d = 8.4
grass = band(noise(d, 0.35), 700, 5200) * waver(d, 9, 0.15) ** 1.5 + 0.5 * band(noise(d, 0.7), 150, 700) * waver(d, 7, 0.3)
t = time(d); bug = np.sin(2 * np.pi * 4300 * t) * (np.sin(2 * np.pi * 27 * t) > 0.2) * (np.sin(2 * np.pi * 0.62 * t) > 0.1)
save('meadow_loop', seamless(mix(grass, 0.035 * band(bug, 3500, 6000))), -23, True)

# ---------- птицы: короткие свисты, у каждой своя песенка ----------
def whistle(d, f0, f1, vib=0.0, rate=28):
    t = time(d); f = f0 + (f1 - f0) * (t / d) ** 0.8 + vib * np.sin(2 * np.pi * rate * t); return (np.sin(2 * np.pi * np.cumsum(f) / SR) + 0.18 * np.sin(4 * np.pi * np.cumsum(f) / SR)) * np.sin(np.pi * np.minimum(1, t / d)) ** 0.7
songs = [[(0, .09, 3900, 4600, 0), (.13, .09, 3900, 4600, 0), (.27, .22, 5100, 3500, 0)],
         [(0, .16, 2900, 3300, 0), (.22, .30, 3500, 2700, 60), (.62, .12, 3100, 3500, 0)],
         [(.07 * q, .05, 4700 - 110 * q, 5300 - 110 * q, 0) for q in range(9)],
         [(0, .32, 2350, 2300, 0), (.44, .42, 1950, 1900, 0)],
         [(0, .10, 5200, 4300, 0), (.15, .40, 4500, 4800, 420), (.60, .08, 5600, 5000, 0)]]
for i, s in enumerate(songs): save(f'bird_{i + 1}', hall(mix(*[at(a, whistle(b, c, e, v)) for a, b, c, e, v in s]), 0.9, 0.22, 7000), -24)

# ---------- кашель и вдох ----------
def cough(d, base):
    t = time(d); buzz = np.sign(np.sin(2 * np.pi * np.cumsum(base * (1 - 0.35 * t / d) * (1 + 0.05 * R.uniform(-1, 1, len(t)))) / SR)) * 0.4 + noise(d, 0.35)
    v = 1.0 * band(buzz, 480, 900, 0.25) + 0.8 * band(buzz, 1000, 1700, 0.25) + 0.25 * band(noise(d, 0.1), 2200, 5200)
    return v * np.minimum(1, t / 0.006) * np.exp(-t / (d * 0.28))
save('cough_1', hall(mix(cough(0.24, 135), at(0.30, 0.8 * cough(0.22, 125)), at(0.62, 1.0 * cough(0.34, 118))), 1.2, 0.22), -17)
save('cough_2', hall(mix(cough(0.26, 128), at(0.36, 0.7 * cough(0.30, 115))), 1.2, 0.22), -19)
d = 0.9
save('gasp', hall(band(noise(d, 0.25), 700, 3600) * bell(d, 0.45, 1.5) * 0.9, 1.0, 0.2), -20)

# ---------- камешки сыплются в пропасть, внизу вода ----------
d = 3.0; y = np.zeros(int(d * SR))
for q in range(46):
    a = R.uniform(0, 1) ** 1.6 * 1.5; g = band(noise(0.07, 0.2), R.uniform(500, 1500), R.uniform(2600, 6000)) * fall(0.07, R.uniform(0.004, 0.012)) * R.uniform(0.2, 1.0) * (1 - a / 2.2); i = int(a * SR); y[i:i + len(g)] += g
for q in range(5): i = int(R.uniform(1.7, 2.6) * SR); g = plop(R.uniform(300, 600), 0.16) * 0.5; y[i:i + len(g)] += g
scrape = band(noise(0.4, 0.5), 250, 2200) * bell(0.4, 0.2, 1.2)
save('crumble', hall(mix(y, 0.9 * scrape), 1.6, 0.35), -14)

# ---------- мана просыпается на ладони ----------
d = 2.2
save('mana_wake', hall(mix(0.7 * sweep(1.0, 300, 1900, 0.6, 0.5) * rise(1.0, 1.6), at(0.85, 0.8 * ring(1.3, [660, 990, 1320, 1980], 0.5)), at(0.85, 0.8 * tone(1.2, 140, 82, 0.1) * fall(1.2, 0.3)), 0.12 * crackle(d, 60, 2000, 8000) * bell(d, 0.45)), 1.4, 0.3), -15)
