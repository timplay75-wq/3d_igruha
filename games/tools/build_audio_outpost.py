"""Звуки аванпоста: стражник заметил, рог тревоги, знамя, место отдыха, стул. Чистый синтез. Запуск: python3 tools/build_audio_outpost.py assets/audio"""
import numpy as np
from build_audio_knight import SR, T, band, bell, fall, mix, noise, plates, rng, save, steel, sweep, thud

def horn(d, f, slide=0.0, bright=5.0, shake=0.0):
    """Рог: чем громче дует, тем больше призвуков. Начало чуть ниже тона, под конец лёгкая дрожь."""
    t = T(d); env = np.minimum(t / 0.07, 1) * np.minimum((d - t) / 0.22, 1) ** 1.3
    tone = f * (1 - 0.06 * np.exp(-t / 0.045) + slide * t / d) * (1 + shake * np.sin(2 * np.pi * 5.6 * t) * np.clip((t - 0.35) / 0.4, 0, 1))
    ph = 2 * np.pi * np.cumsum(tone) / SR
    y = sum(np.sin(n * ph + 0.3 * n) * np.exp(-n / (0.8 + bright * env)) * env for n in range(1, 17))
    return band(y, 120, 3800) + 0.10 * band(noise(d, 0.4), 500, 3000) * env * np.exp(-t / 0.08)

def far(x, taps=((0.09, 0.32), (0.17, 0.22), (0.29, 0.14), (0.43, 0.08))):
    """Отголоски от стен: каждый следующий тише и глуше."""
    return mix(x, *[(g * band(x, 120, 2600 - 3600 * a), a) for a, g in taps])

def glass(d, f, tau):
    """Мягкий стеклянный тон."""
    t = T(d); return sum(g * np.sin(2 * np.pi * f * k * t + rng.uniform(0, 6.28)) * np.exp(-t / (tau / k ** 0.7)) for k, g in ((1.0, 1.0), (2.0, 0.35), (3.01, 0.16), (4.2, 0.06))) * np.minimum(t / 0.012, 1) * np.minimum((d - t) / 0.6, 1)

def cloth(d, k):
    """Хлопок ткани на ветру."""
    return band(noise(d, 0.7), 90, 1500 * k) * bell(d, 0.16, 1.4) + 0.5 * band(noise(d, 0.3), 900, 4200) * fall(d, 0.02)

def main():
    save('notice', mix(0.8 * steel(0.5, 640, 0.09, 0.002), (1.0 * steel(0.6, 960, 0.12, 0.002), 0.085), 0.55 * plates(4, 0.1, 880, 0.12), 0.5 * thud(0.2, 170, 70, 0.05)), -17)
    save('horn', far(mix(horn(0.34, 185, bright=4.0), (1.15 * horn(1.15, 247, shake=0.010), 0.33))), -13)
    chord = [(0.9 * glass(2.6, f, 0.9), a) for f, a in ((293.7, 0.0), (440.0, 0.07), (587.3, 0.14), (740.0, 0.22), (880.0, 0.32))]
    save('banner', mix((0.8 * cloth(0.3, 1.0), 0.0), (0.7 * cloth(0.34, 0.8), 0.24), (0.5 * cloth(0.36, 0.65), 0.55), *chord), -15)
    save('rest', far(mix(*[(glass(2.2, f, 0.8), a) for f, a in ((440.0, 0.0), (659.3, 0.10), (880.0, 0.20))], 0.25 * sweep(1.2, 600, 2600, 0.8, 0.4) * bell(1.2, 0.5))), -21)
    # ножки стула по камню
    d = 0.5; t = T(d); rub = np.zeros(len(t)); q = 0.0
    while q < d - 0.02:
        n = band(noise(0.018, 0.3), 260, 1900) * fall(0.018, 0.005); i = int(q * SR); rub[i:i + len(n)] += n * rng.uniform(0.4, 1.0); q += rng.uniform(0.008, 0.016)
    save('chair', mix(rub * bell(d, 0.35, 0.8), 0.5 * band(noise(d, 0.6), 160, 700) * bell(d, 0.3, 1.0), (0.6 * thud(0.12, 150, 80, 0.03), 0.42)), -23)

if __name__ == '__main__': main()
