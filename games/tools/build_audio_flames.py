"""Звуки режимов и новых огненных скиллов. Запуск: python3 tools/build_audio_flames.py
Слои двух видов: синтез (synth.py) и куски уже готовых звуков игры из assets/audio, переложенные выше или ниже."""
import os, subprocess
from synth import *
import synth
DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'audio')
out(DIR, 41)
db = lambda g: 10 ** (g / 20)

def take(name, k=1.0, start=0.0, dur=None, lo=None, hi=None):
    """Готовый звук игры, приведённый к громкости 1. k: во сколько раз выше (и короче). Петли повторяем, сколько надо."""
    p = os.path.join(DIR, name)
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', p, '-ac', '1', '-ar', str(SR), '-f', 'f32le', '-'], capture_output=True, check=True).stdout
    x = np.frombuffer(raw, np.float32).astype(np.float64)
    if dur and name.endswith('.ogg'): x = np.tile(x, int(np.ceil((start + dur) * k * SR / len(x))) + 1)
    x = np.interp(np.arange(0, len(x) - 1, k), np.arange(len(x)), x)[int(start * SR):]
    if dur: x = np.pad(x, (0, max(0, int(dur * SR) - len(x))))[:int(dur * SR)]
    if lo or hi: x = band(x, lo or 20, hi or 20000)
    return x / (np.abs(x).max() + 1e-9)

def edge(x, a=0.004, b=0.05):
    """Мягкое начало и конец, чтобы не щёлкало."""
    x = x.copy(); n, m = int(a * SR), int(b * SR)
    x[:n] *= np.linspace(0, 1, n)[:len(x)]; x[-m:] *= np.linspace(1, 0, m)[-len(x):]; return x

def modes():
    # огонь: вдох, вспышка и ровный гул, который тут же отходит
    d = 1.0
    save('fire_mode', edge(mix(
        0.55 * sweep(0.42, 260, 1500) * bell(0.42, 0.8),
        at(0.10, 1.0 * take('flame_start.wav', 0.8)),
        at(0.06, 0.75 * take('flame_loop.ogg', 0.85, dur=0.9) * bell(0.9, 0.22, 1.6)),
        0.40 * tone(d, 70, 138, 0.16) * bell(d, 0.25, 1.5),
        at(0.18, 0.35 * crackle(0.75, 60, 900, 6000) * fall(0.75, 0.30)))), -15)
    save('fire_mode_off', edge(mix(
        1.0 * take('flame_end.wav', 0.9),
        0.45 * sweep(0.5, 1300, 240) * fall(0.5, 0.20),
        at(0.05, 0.25 * crackle(0.45, 35, 900, 5000) * fall(0.45, 0.18))), b=0.1), -20)
    # лёд: треск бежит, сверху стеклянный перезвон
    d = 1.15
    glass = mix(*[at(0.05 + 0.055 * i, (0.8 ** i) * ring(0.95, [f, f * 2.01, f * 3.02], 0.26)) for i, f in enumerate([1174, 1568, 2093, 2637])])
    save('ice_mode', edge(mix(
        0.55 * glass,
        0.50 * crackle(0.6, 130, 2200, 9000) * bell(0.6, 0.25),
        0.55 * sweep(0.55, 3200, 900) * bell(0.55, 0.2),
        0.30 * tone(d, 392, 294, 0.2) * bell(d, 0.12, 1.4)), b=0.2), -17)
    save('ice_mode_off', edge(mix(
        0.5 * ring(0.6, [1568, 3150, 4720], 0.14),
        at(0.07, 0.4 * ring(0.5, [1046, 2100, 3160], 0.14)),
        0.5 * crackle(0.4, 70, 1800, 8000) * fall(0.4, 0.14),
        0.35 * sweep(0.45, 1800, 500) * fall(0.45, 0.16)), b=0.1), -22)

def fire_wall():
    # огонь сгребают к себе, потом он вспыхивает от середины к краям и стоит стеной
    save('fire_wall_cast', edge(mix(
        0.70 * sweep(0.48, 240, 1300) * bell(0.48, 0.82),
        0.55 * take('flame_loop.ogg', 0.75, dur=0.48) * bell(0.48, 0.85, 1.4),
        0.25 * crackle(0.48, 50, 900, 5000) * rise(0.48, 1.5)), b=0.06), -18)
    d = 1.5
    save('fire_wall', edge(mix(
        0.95 * take('flame_start.wav', 0.72),
        0.60 * take('pillar_burst_1.wav', 1.12, dur=1.3, hi=2600) * fall(1.3, 0.50),
        at(0.05, 0.55 * sweep(0.5, 700, 2300) * bell(0.5, 0.35)),
        at(0.05, 0.80 * take('flame_loop.ogg', 0.72, dur=1.35) * bell(1.35, 0.16, 1.4)),
        0.35 * tone(d, 88, 46, 0.12) * fall(d, 0.30),
        at(0.15, 0.30 * crackle(1.2, 55, 800, 5500) * fall(1.2, 0.5))), b=0.35), -11)
    d = 3.4
    save('fire_wall_loop', seamless(mix(
        1.00 * take('ground_fire_loop.ogg', 0.92, dur=d),
        0.55 * take('ground_fire_loop.ogg', 0.70, start=0.7, dur=d, hi=1800),
        0.40 * take('flame_loop.ogg', 0.62, dur=d, hi=900),
        0.18 * crackle(d, 26, 900, 5500))), -18, ogg=True)

if __name__ == '__main__':
    modes()
    fire_wall()
