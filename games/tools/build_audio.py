"""Собирает звуки игры из бесплатных записей (CC0) и синтеза.
Запуск: python3 tools/build_audio.py <папка gse/sounds> <папка fm/sounds> assets/audio
Каждый звук = несколько слоёв: запись или синтез, громкость в дБ, сдвиг, высота, фильтр."""
import subprocess, sys, os
import numpy as np
G, F, OUT = sys.argv[1], sys.argv[2], sys.argv[3]
SR = 44100
rng = np.random.default_rng(11)
db = lambda g: 10 ** (g / 20)
_c = {}

def load(name):
    if name not in _c:
        p = os.path.join(F, name + '.flac') if os.path.exists(os.path.join(F, name + '.flac')) else os.path.join(G, name + '.mp3')
        raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', p, '-ac', '1', '-ar', str(SR), '-f', 'f32le', '-'], capture_output=True, check=True).stdout
        x = np.frombuffer(raw, np.float32).astype(np.float64)
        _c[name] = band(x, 28, None) / (np.abs(x).max() + 1e-9)
    return _c[name]

def band(x, lo=None, hi=None, soft=0.35):
    """Мягкий частотный фильтр через спектр."""
    n = len(x); S = np.fft.rfft(x, n + 2048); q = np.fft.rfftfreq(n + 2048, 1 / SR); m = np.ones_like(q)
    if lo: m *= 1 / (1 + (lo / np.maximum(q, 1e-3)) ** (2 / soft))
    if hi: m *= 1 / (1 + (q / hi) ** (2 / soft))
    return np.fft.irfft(S * m, n + 2048)[:n]

def pitch(x, k):
    if k == 1: return x
    return np.interp(np.arange(0, len(x) - 1, k), np.arange(len(x)), x)

def L(src, gain=0.0, at=0.0, k=1.0, lo=None, hi=None, start=0.0, dur=None, fin=0.002, fout=0.02):
    x = load(src) if isinstance(src, str) else src
    x = pitch(x[int(start * SR):], k)
    if dur: x = x[:int(dur * SR)]
    if lo or hi: x = band(x, lo, hi)
    x = x.copy(); a, b = int(fin * SR), int(fout * SR)
    if a: x[:a] *= np.linspace(0, 1, a)[:len(x)]
    if b and len(x) > b: x[-b:] *= np.linspace(1, 0, b)
    return x * db(gain), int(at * SR)

def mix(*ls):
    n = max(len(x) + a for x, a in ls); y = np.zeros(n)
    for x, a in ls: y[a:a + len(x)] += x
    return y

T = lambda d: np.arange(int(d * SR)) / SR
def decay(d, tau, a=0.003): t = T(d); return np.minimum(t / a, 1) * np.exp(-t / tau)
def swell(d, p=2.0): return np.linspace(0, 1, int(d * SR)) ** p
def sweep(f0, f1, d, shape='exp'):
    t = T(d); f = f0 * (f1 / f0) ** (t / d) if shape == 'exp' else f0 + (f1 - f0) * t / d
    return np.sin(2 * np.pi * np.cumsum(f) / SR)
def noise(d, tilt=0.5):
    n = int(d * SR); S = np.fft.rfft(rng.standard_normal(n)); q = np.fft.rfftfreq(n, 1 / SR); S *= np.maximum(q, 20) ** (-tilt)
    x = np.fft.irfft(S, n); return x / np.abs(x).max()
def flutter(d, rate=11, depth=0.6):
    k = int(d * rate) + 3; p = rng.uniform(1 - depth, 1, k); return np.interp(np.linspace(0, k - 1, int(d * SR)), np.arange(k), p)
def crackle(d, per_s=26, hi=5200):
    y = np.zeros(int(d * SR))
    for _ in range(int(d * per_s)):
        i = rng.integers(0, len(y) - 400); y[i:i + 400] += rng.standard_normal(400) * np.exp(-np.arange(400) / rng.uniform(12, 70)) * rng.uniform(0.1, 1) ** 2
    return band(y, 500, hi) / (np.abs(y).max() + 1e-9)
def glass(d, fs, tau): return sum(np.sin(2 * np.pi * f * T(d) + i) * np.exp(-T(d) / (tau / (1 + i * 0.35))) / (1 + i * 0.5) for i, f in enumerate(fs))
def fire(d, lo=110, hi=3200, rate=13): return band(noise(d, 0.55), lo, hi) * flutter(d, rate, 0.55)

def loopify(x, over=0.35):
    """Бесшовная петля: хвост вплавляем в начало."""
    n = int(over * SR); a = np.linspace(0, 1, n); y = x[:-n].copy(); y[:n] = y[:n] * np.sqrt(a) + x[-n:] * np.sqrt(1 - a); return y

def loud(x):
    w = band(x, 90, 9000); k = 2205; e = np.sqrt(np.convolve(w * w, np.ones(k) / k, 'same')); return e.max()

def save(name, x, level, ogg=False):
    """level: громкость самого громкого места, дБ. Пики мягко прижимаем."""
    x = x * db(level) / (loud(x) + 1e-9); x = np.tanh(x * 0.9) / np.tanh(0.9) * 0.97 if np.abs(x).max() > 0.9 else x
    x = np.clip(x, -0.99, 0.99); os.makedirs(OUT, exist_ok=True)
    f = os.path.join(OUT, name + ('.ogg' if ogg else '.wav'))
    enc = ['-c:a', 'libvorbis', '-q:a', '5'] if ogg else ['-c:a', 'pcm_s16le']
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', '1', '-i', '-'] + enc + [f], input=x.astype(np.float32).tobytes(), check=True)

O = 'opengameart/'; K = 'impact-sounds/'; Z = 'sci-fi-sounds/'
# ---------------------------------------------------------------- мана
for i, k in enumerate((0.94, 1.0, 1.07)):
    save(f'bolt_{i+1}', mix(L('swishes-and-zips/zip-out-hard', -2, k=0.85 * k), L('whooshes/whoosh-fast-medium', -5, k=1.1 * k, start=0.04), L(sweep(1500 * k, 380 * k, 0.20) * decay(0.20, 0.055), -9), L(sweep(3010 * k, 760 * k, 0.14) * decay(0.14, 0.03), -17), L('shimmers/shimmer-short-bright', -13, 0.01, 1.1 * k)), -17)
for i, k in enumerate((0.95, 1.08)):
    save(f'bolt_hit_{i+1}', mix(L(K + 'impactPunch_medium_00' + str(i * 2), 0, k=1.15 * k, lo=60), L(band(noise(0.16, 0.2), 700, 7000) * decay(0.16, 0.03), -7), L(glass(0.3, [1410 * k, 2230 * k, 3170 * k], 0.07), -20), L('shimmers/shimmer-short-sparkle', -16, 0.0, k)), -14)
    save(f'bolt_wall_{i+1}', mix(L(K + 'impactSoft_heavy_00' + str(i), -4, k=1.5 * k, lo=80), L(band(noise(0.2, 0.3), 900, 8000) * decay(0.2, 0.035), -6), L('shimmers/shimmer-short-soft', -16, 0, 1.3 * k)), -21)
# ---------------------------------------------------------------- фаербол
d = 4.4; t = T(d)
drone = sum(np.sin(2 * np.pi * f * t + p) * g for f, p, g in ((110, 0, 1), (165.4, 1, .6), (220.7, 2, .5), (331, 0.4, .22), (440.9, 1.1, .16))) * (0.75 + 0.25 * np.sin(2 * np.pi * 11.36 * t))
save('charge_loop', loopify(mix(L(drone, -14), L(fire(d, 140, 2600, 17), -5), L(Z + 'thrusterFire_000', -10, dur=d, lo=60)), 0.4), -19, True)
save('charge_ready', mix(L(glass(0.9, [660, 990, 1320, 1980], 0.28), -10), L('booms-and-bass/boom-hit-soft', -3), L('shimmers/shimmer-medium-bright', -9), L(fire(0.4, 200, 4000) * decay(0.4, 0.12), -9)), -17)
save('throw', mix(L('whooshes/whoosh-medium-hard', 0, 0, 0.9, start=0.09), L(fire(0.6, 120, 2400) * decay(0.6, 0.16, 0.02), -3), L('swishes-and-zips/zip-out-soft', -8, 0, 0.7), L(sweep(210, 60, 0.3) * decay(0.3, 0.09), -9)), -14)
for i, k in enumerate((0.92, 1.04)):
    save(f'boom_big_{i+1}', mix(L('cinematic-hits/cinematic-slam-big', -1, k=1.05 * k, dur=1.6, fout=0.6), L(Z + 'explosionCrunch_002', -2, k=0.85 * k), L(band(noise(1.4, 0.35), 60, 5200) * decay(1.4, 0.17, 0.001), 0), L(sweep(130 * k, 34, 0.6) * decay(0.6, 0.2), -3), L(fire(1.6, 90, 1800, 9) * decay(1.6, 0.5, 0.05), -9), L(crackle(1.6, 38) * decay(1.6, 0.55, 0.1), -14)), -8)
    save(f'boom_small_{i+1}', mix(L('booms-and-bass/boom-hit-strong', -2, k=1.3 * k), L(Z + 'explosionCrunch_002', -4, k=1.25 * k), L(band(noise(0.7, 0.35), 90, 6000) * decay(0.7, 0.09, 0.001), 0), L(crackle(0.8, 30) * decay(0.8, 0.3, 0.05), -14)), -12)
save('fly_loop', loopify(mix(L(fire(2.6, 90, 1500, 19), 0), L(crackle(2.6, 22), -13)), 0.3), -20, True)
# ---------------------------------------------------------------- огнемёт
save('flame_start', mix(L(fire(0.5, 160, 3600) * decay(0.5, 0.15, 0.015), 0), L('whooshes/whoosh-fast-hard', -4, 0, 0.8, start=0.05), L('freesound/matchstick-1', -13, dur=0.5, fout=0.2)), -14)
save('flame_loop', loopify(mix(L(fire(3.6, 130, 3400, 15), 0), L(band(noise(3.6, 0.9), 45, 180) * flutter(3.6, 9, 0.4), -7), L(Z + 'thrusterFire_002', -9, dur=3.6, lo=70, hi=5000), L(crackle(3.6, 30), -15)), 0.4), -14, True)
save('flame_end', L(fire(0.5, 110, 2000) * decay(0.5, 0.13, 0.004))[0], -18)
# ---------------------------------------------------------------- столб огня
save('pillar_cast', mix(L('reverse-whooshes/reverse-whoosh-short-strong', -2, 0.06, 0.8), L(fire(0.55, 150, 2400) * swell(0.55, 1.5), -5), L(sweep(150, 330, 0.5) * swell(0.5, 1.4), -13)), -18)
w = 0.62
save('pillar_warn', mix(L(band(noise(w, 0.9), 36, 160) * swell(w, 1.7), 0), L(fire(w, 150, 3200, 22) * swell(w, 2.4), -4), L(sweep(90, 290, w) * swell(w, 2.0), -9), L(crackle(w, 60) * swell(w, 1.5), -13)), -15)
for i, k in enumerate((0.95, 1.05)):
    save(f'pillar_burst_{i+1}', mix(L('booms-and-bass/boom-hit-strong', 0, k=1.05 * k), L(Z + 'explosionCrunch_002', -4, k=1.0 * k), L(band(noise(1.1, 0.35), 100, 5600) * decay(1.1, 0.2, 0.002), -1), L(fire(1.3, 160, 3800, 16) * decay(1.3, 0.42, 0.03), -3), L(sweep(70, 240, 0.35) * decay(0.35, 0.15), -8), L(crackle(1.3, 44) * decay(1.3, 0.5, 0.05), -14)), -10)
save('ground_fire_loop', loopify(mix(L(fire(3.0, 90, 1700, 9), 0), L(crackle(3.0, 40), -9)), 0.4), -21, True)
# ---------------------------------------------------------------- щит
save('shield_up', mix(L(glass(0.8, [392, 588, 784, 1176, 1568], 0.32) * np.minimum(T(0.8) / 0.07, 1), -8), L(Z + 'forceField_002', -4), L('shimmers/shimmer-medium-soft', -8, 0.02), L('swishes-and-zips/zip-in-soft', -9, 0, 1.3)), -17)
save('shield_down', mix(L(glass(0.5, [588, 392, 294], 0.13), -8), L('swishes-and-zips/zip-out-soft', -5, 0, 0.8), L(Z + 'forceField_001', -8, 0, 1.2)), -23)
for i, k in enumerate((0.92, 1.0, 1.1)):
    save(f'shield_hit_{i+1}', mix(L(glass(0.45, [1046 * k, 1569 * k, 2217 * k, 3140 * k], 0.12), -7), L(Z + 'forceField_00' + str(i), -5, 0, 1.5 * k, start=0.03), L(K + 'impactGlass_heavy_00' + str(i), -5, 0, k, lo=300), L(K + 'impactSoft_heavy_00' + str(i), -5, 0, 1.2, lo=70)), -14)
save('shield_break', mix(L(O + 'ice-4', -1, 0, 1.15, start=0.05, lo=60), *[L(K + f'impactGlass_heavy_00{i}', -4 - i, 0.03 * i + 0.01, 0.9 + 0.1 * i, lo=250) for i in range(5)], L('shimmers/shimmer-long-sparkle', -8, 0.03), L('booms-and-bass/boom-hit-strong', -1), L(band(noise(0.7, 0.1), 2500, 12000) * decay(0.7, 0.14), -9), L(sweep(900, 120, 0.5) * decay(0.5, 0.16), -13)), -9)
# ---------------------------------------------------------------- кулаки и тело
for i, k in enumerate((1.05, 1.15, 0.85)):
    save(f'swing_{i+1}' if i < 2 else 'swing_strong', mix(L(['whooshes/whoosh-fast-soft', 'whooshes/whoosh-fast-soft', 'whooshes/whoosh-fast-hard'][i], 0, 0, k, start=0.04), L('rpg-audio/cloth' + str(i + 1), -14, dur=0.25)), [-21, -21, -17][i])
    save(f'punch_{i+1}' if i < 2 else 'punch_strong', mix(L(K + f'impactPunch_heavy_00{i}', 0, 0, k, lo=45), L(O + 'slap-1', -9, 0, 0.8 * k, lo=120), L(K + f'impactPunch_medium_00{i}', -3, 0, k, lo=60), *([L(O + 'ground_slam-3', -3, 0, 0.95, lo=45), L('booms-and-bass/boom-hit-medium', -4)] if i == 2 else [])), [-13, -13, -9][i])
save('dash', mix(L('whooshes/whoosh-fast-hard', 0, 0, 0.72, start=0.05), L('rpg-audio/cloth3', -9, dur=0.35), L('swishes-and-zips/zip-out-soft', -9, 0, 0.75), L(band(noise(0.3, 0.6), 100, 900) * decay(0.3, 0.08, 0.01), -9)), -16)
for i in range(5):
    save(f'step_{i+1}', mix(L(f'rpg-audio/footstep0{i}', 0, lo=70), L(K + f'footstep_concrete_00{i}', -9, lo=120)), -27)
for i in range(3):
    save(f'hurt_{i+1}', mix(L(K + f'impactSoft_heavy_00{i}', 0, 0, 0.95 + 0.07 * i, lo=45), L(K + f'impactPunch_medium_00{i+1}', -4, 0, 0.9, lo=60), L('rpg-audio/cloth' + str(i + 1), -13, 0.01, dur=0.3)), -15)
save('death', mix(L('cinematic-hits/cinematic-drum-massive', 0, dur=2.6, fout=1.0), L('risers-and-fallers/faller-1s-strong', -9, 0.02, 0.8), L(K + 'impactSoft_heavy_003', -2, 0.62, 0.8, lo=40), L('rpg-audio/dropLeather', -8, 0.64)), -11)
save('drink', mix(L(O + 'pop-1', -9, 0.03), L(O + 'drink-5', -3, 0.22), L(O + 'drink-5', -3, 0.50, 1.08), L(O + 'drink-4', -9, 0.78, 1.0, lo=150)), -19)
save('heal', mix(L(glass(1.2, [523, 659, 784, 1046], 0.5) * np.minimum(T(1.2) / 0.12, 1), -7), L('shimmers/shimmer-medium-soft', -4), L('shimmers/shimmer-long-sparkle', -14, 0.05)), -18)
save('fizzle', mix(L(O + 'hiss-2', -4, 0, 0.8, hi=7000), L(sweep(700, 110, 0.35) * decay(0.35, 0.11), -8), L(crackle(0.6, 60) * decay(0.6, 0.2), -8), L(fire(0.5, 120, 1500) * decay(0.5, 0.1), -4)), -15)
save('no_mana', mix(L(sweep(150, 104, 0.16) * decay(0.16, 0.05), 0), L(sweep(150, 92, 0.2) * decay(0.2, 0.06), 0, 0.11), L(K + 'impactSoft_heavy_004', -8, 0, 1.6, lo=70)), -20)
save('heart_loop', np.concatenate([L(O + 'heartbeat-1', 0, dur=0.95)[0], np.zeros(int(0.05 * SR))]), -20, True)
# ---------------------------------------------------------------- обстановка и меню
save('wind_loop', loopify(mix(L(O + 'wind-4', 0, hi=620, dur=14.5), L(band(noise(14.5, 1.0), 40, 260) * flutter(14.5, 0.5, 0.6), -9)), 1.2), -30, True)
save('fight', mix(L('cinematic-hits/cinematic-drum-big', 0, dur=2.0, fout=0.8), L('whooshes/whoosh-slow-medium', -10)), -13)
save('win', mix(L('logo-stings/sting-warm-long', 0), L('booms-and-bass/boom-drop-soft', -7)), -16)
save('lose', mix(L('logo-stings/sting-minimal-long', -2, 0, 0.6, hi=2200), L('booms-and-bass/bass-sub-drop-medium', -6)), -17)
save('ui_hover', L('interface/click-hover-soft', 0)[0], -34)
save('ui_click', L('interface/click-button-medium', 0)[0], -24)
print('готово', len(os.listdir(OUT)))
