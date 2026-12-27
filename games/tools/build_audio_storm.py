"""Звуки сильного ветра: ураган, веер разрезов, шаг ветра. Чистый синтез. Запуск: python3 tools/build_audio_storm.py assets/audio"""
import sys
from synth import *
out(sys.argv[1], 61)

# ураган: гул низом, вой посередине и свист сверху, каждый ходит по кругу со своей скоростью. Игра поднимает высоту с раскруткой
d = 5.2; t = time(d)
turn = lambda f, p, k=0.45: 1 - k + k * np.sin(2 * np.pi * f * t + p)
howl = lambda f, wide, p: band(noise(d, 0.6), f * (1 - wide), f * (1 + wide), 0.2) * turn(1.25, p, 0.5)
save('hurricane_loop', seamless(mix(
    1.1 * band(noise(d, 1.0), 36, 170) * turn(1.25, 0.0, 0.3), 0.8 * band(noise(d, 0.7), 170, 800) * turn(2.5, 1.0),
    0.9 * howl(420, 0.10, 0.4), 0.55 * howl(640, 0.08, 2.4), 0.30 * band(noise(d, 0.35), 1100, 3400) * turn(2.5, 2.6))), -17, True)
# отпустил: воздух рвётся наружу, низкий толчок и долгий выдох
d = 1.5
save('hurricane_burst', mix(
    1.1 * tone(d, 120, 34, 0.09) * fall(d, 0.24), 1.0 * sweep(d, 2600, 240, 0.9, 0.5)[:int(d * SR)] * bell(d, 0.05, 1.5), 0.9 * band(noise(d, 0.8), 60, 700) * fall(d, 0.22),
    0.5 * band(noise(d, 0.6), 300, 2200) * bell(d, 0.12, 2.2)), -9)

# веер: пять коротких свистов один за другим, как развёрнутая колода, и общий хлопок воздуха
save('blade_fan', mix(*[at(0.022 * i, (0.95 - 0.09 * i) * mix(sweep(0.15, 9200 * k, 2300 * k, 0.6, 0.2) * bell(0.15, 0.08, 1.4), 0.5 * sweep(0.32, 3500 * k, 620 * k) * bell(0.32, 0.10))) for i, k in enumerate((0.90, 1.0, 1.10, 1.20, 1.32))],
    0.8 * band(noise(0.45, 0.9), 55, 330) * bell(0.45, 0.12), 0.6 * band(noise(0.45, 0.1), 1800, 9000) * fall(0.45, 0.016)), -12)
