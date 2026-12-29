"""Звон монет: assets/audio/coins_1.wav, coins_2.wav. python3 tools/build_audio_coins.py"""
import os, wave
import numpy as np
R = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
def ping(t, f, k):
    return sum(a * np.sin(2 * np.pi * f * m * t) * np.exp(-t * d) for m, a, d in [(1, 1, 16 * k), (1.51, .6, 22 * k), (2.37, .45, 30 * k), (3.9, .25, 48 * k)])
for n, hits in enumerate([[(0, 3100, 1), (.055, 3900, .8), (.12, 3450, .7)], [(0, 3500, .9), (.04, 2900, .7), (.105, 4200, .9), (.17, 3650, .5)]], 1):
    x = np.zeros(int(R * .62))
    for at, f, v in hits:
        i = int(at * R)
        x[i:] += v * ping(np.arange(len(x) - i) / R, f, 1.0)
    x *= np.minimum(1, np.arange(len(x)) / 40) * np.minimum(1, np.arange(len(x))[::-1] / 2000)
    x *= .5 / np.abs(x).max()
    with wave.open(os.path.join(OUT, f"coins_{n}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((x * 32767).astype("<i2").tobytes())
