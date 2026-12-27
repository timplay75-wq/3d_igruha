"""Кирпичики синтеза звука для скриптов build_audio_*.py: шум, полосы, свисты, звоны. Чужих записей нет.
Как пользоваться: from synth import *; out('assets/audio'); save('имя_1', mix(...), -14)"""
import os, subprocess
import numpy as np

SR = 44100
_dir = '.'
rng = np.random.default_rng(1)

def out(folder, seed=1):
    """Куда класть файлы. seed: чтобы при повторном запуске звуки вышли теми же."""
    global _dir, rng
    _dir, rng = folder, np.random.default_rng(seed)

def time(d): return np.arange(int(d * SR)) / SR
def fall(d, k): return np.exp(-time(d) / k)              # затухает, k: за сколько секунд втрое
def rise(d, power=2.0): return np.linspace(0, 1, int(d * SR)) ** power

def band(x, lo, hi, soft=0.35):
    """Оставить частоты от lo до hi."""
    n = len(x); S = np.fft.rfft(x, n + 2048); q = np.maximum(np.fft.rfftfreq(n + 2048, 1 / SR), 1e-3)
    return np.fft.irfft(S / (1 + (lo / q) ** (2 / soft)) / (1 + (q / hi) ** (2 / soft)), n + 2048)[:n]

def noise(d, tilt=0.5):
    """Шум: tilt 0 шипит, 1 гудит низом."""
    n = int(d * SR); S = np.fft.rfft(rng.standard_normal(n)); S *= np.maximum(np.fft.rfftfreq(n, 1 / SR), 20) ** -tilt
    x = np.fft.irfft(S, n); return x / np.abs(x).max()

def sweep(d, f0, f1, width=0.5, tilt=0.4):
    """Свист: шум, у которого полоса едет от f0 к f1. Складываем из коротких кусков."""
    x, w = noise(d, tilt), int(0.03 * SR); y = np.zeros(len(x) + w * 2); win = np.hanning(w * 2)
    for i in range(0, len(x) - w * 2, w):
        f = f0 * (f1 / f0) ** (i / len(x)); y[i:i + w * 2] += band(x[i:i + w * 2], f * (1 - width / 2), f * (1 + width)) * win
    return y[:len(x)] / (np.abs(y).max() + 1e-9)

def tone(d, f0, f1=None, bend=0.05):
    """Чистый тон, который за bend секунд съезжает от f0 к f1."""
    t = time(d); f1 = f0 if f1 is None else f1
    return np.sin(2 * np.pi * np.cumsum(f1 + (f0 - f1) * np.exp(-t / bend)) / SR)

def ring(d, freqs, k=0.25):
    """Звон: несколько тонов, верхние гаснут раньше. Для льда и стекла."""
    t = time(d); y = np.zeros(len(t))
    for i, f in enumerate(freqs): y += np.sin(2 * np.pi * f * t + rng.uniform(0, 6)) * np.exp(-t / (k * freqs[0] / f)) / (1 + 0.35 * i)
    return y / (np.abs(y).max() + 1e-9)

def crackle(d, per_second, lo, hi):
    """Треск: редкие щелчки."""
    x = np.where(rng.random(int(d * SR)) < per_second / SR, rng.uniform(-1, 1, int(d * SR)), 0); x = band(x, lo, hi)
    return x / (np.abs(x).max() + 1e-9)

def bell(d, peak, power=2.0):
    """Громкость горкой: вершина на доле peak."""
    t = np.linspace(0, 1, int(d * SR)); return np.where(t < peak, (t / peak) ** power, ((1 - t) / (1 - peak)) ** power)

def at(sec, x): return np.concatenate([np.zeros(int(sec * SR)), x])

def mix(*xs):
    y = np.zeros(max(len(x) for x in xs))
    for x in xs: y[:len(x)] += x
    return y

def seamless(x, blend=0.4):
    """Конец перетекает в начало, чтобы петля не щёлкала."""
    n = int(blend * SR); a = np.linspace(0, 1, n); y = x[:-n].copy()
    y[:n] = y[:n] * np.sqrt(a) + x[-n:] * np.sqrt(1 - a); return y

def save(name, x, level, ogg=False):
    """level: громкость в самом громком месте, дБ: петли около -17, быстрые скиллы -14, взрывы -8. ogg для петель."""
    w = band(x, 90, 9000); e = np.sqrt(np.convolve(w * w, np.ones(2205) / 2205, 'same')).max()
    x = np.clip(np.tanh(x * 10 ** (level / 20) / (e + 1e-9)), -0.99, 0.99)
    enc = ['-c:a', 'libvorbis', '-q:a', '5'] if ogg else ['-c:a', 'pcm_s16le']
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', '1', '-i', '-', *enc, os.path.join(_dir, name + ('.ogg' if ogg else '.wav'))], input=x.astype(np.float32).tobytes(), check=True)
