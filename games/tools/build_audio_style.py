"""Звуки точности: идеальный щит и идеальный рывок. Чистый синтез. Запуск: python3 tools/build_audio_style.py assets/audio"""
import sys
from synth import *
out(sys.argv[1], 83)

ring = lambda d, fs, tau: sum(np.sin(2 * np.pi * f * time(d) + i) * fall(d, tau / (1 + 0.4 * i)) / (1 + 0.45 * i) for i, f in enumerate(fs))
# щит: сухой щелчок, звонкая сталь с долгим хвостом и короткий удар снизу
d = 1.1
save('perfect_shield', mix(
    1.0 * band(noise(d, 0.1), 2200, 12000) * fall(d, 0.012), 0.9 * ring(d, [1244, 1867, 2793, 3951, 5274], 0.34),
    0.35 * ring(d, [1251, 1876], 0.5), 0.9 * tone(d, 190, 58, 0.03) * fall(d, 0.09)), -9)
# рывок: воздух втянуло, и чистая нота вверх
d = 0.9
save('perfect_dodge', mix(
    0.9 * sweep(0.34, 900, 5200, 0.6, 0.3) * bell(0.34, 0.55, 1.6), at(0.10, 0.5 * ring(0.8, [1397, 2093, 2794], 0.26)),
    0.6 * tone(d, 140, 60, 0.05) * fall(d, 0.10)), -12)
