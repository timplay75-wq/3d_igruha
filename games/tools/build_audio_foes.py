"""Звуки щита, лука и стрелы: чистый синтез, чужих записей нет. Запуск: python3 tools/build_audio_foes.py assets/audio"""
import numpy as np
from build_audio_knight import SR, T, band, bell, fall, mix, noise, plates, rng, save, steel, sweep, thud

def wood(d, base, tau):
    """Стук по дереву: несколько глухих призвуков, гаснут быстро."""
    t = T(d); return sum(g * np.sin(2 * np.pi * base * k * t + rng.uniform(0, 6.28)) * np.exp(-t / (tau / (1 + 0.4 * i))) for i, (k, g) in enumerate(((1.0, 1.0), (2.42, 0.6), (4.18, 0.35), (6.3, 0.2))))

def creak(d, f0, f1, rate0, rate1):
    """Скрип натянутого дерева: частые мелкие щелчки, к концу чаще и выше."""
    y = np.zeros(int(d * SR)); t = 0.02
    while t < d - 0.03:
        q = t / d; n = band(noise(0.022, 0.2), 0.7 * (f0 + (f1 - f0) * q), 1.5 * (f0 + (f1 - f0) * q)) * fall(0.022, 0.005)
        i = int(t * SR); y[i:i + len(n)] += n * rng.uniform(0.5, 1.0) * (0.4 + 0.6 * q); t += 1.0 / (rate0 + (rate1 - rate0) * q) * rng.uniform(0.7, 1.3)
    return y

def main():
    for i, k in enumerate((0.93, 1.0, 1.08)):
        save(f'guard_{i + 1}', mix(0.55 * steel(0.4, 560 * k, 0.07), 0.9 * wood(0.25, 240 * k, 0.05), 0.9 * band(noise(0.15, 0.3), 500, 5000) * fall(0.15, 0.012), 0.9 * thud(0.2, 190 * k, 75, 0.045)), -15)
    save('guard_open', mix(0.9 * steel(0.9, 390, 0.17), 1.0 * band(noise(0.25, 0.3), 400, 6000) * fall(0.25, 0.022), 1.2 * thud(0.35, 150, 48, 0.09), 0.8 * wood(0.3, 170, 0.07), (0.5 * sweep(0.4, 3200, 1100, 0.5, 0.2) * bell(0.4, 0.2), 0.05), (0.7 * plates(5, 0.12, 800, 0.2), 0.12)), -11)
    for i, k in enumerate((0.95, 1.06)):
        save(f'bash_{i + 1}', mix(1.1 * thud(0.35, 165 * k, 46, 0.09), 0.9 * wood(0.28, 200 * k, 0.06), 0.45 * steel(0.4, 470 * k, 0.07), 0.9 * band(noise(0.2, 0.5), 200, 3200) * fall(0.2, 0.03)), -11)
        t = T(0.5); f = 128 * k * (1 + 0.35 * np.exp(-t / 0.03))
        string = sum(g * np.sin(2 * np.pi * np.cumsum(f * n) / SR) * np.exp(-t / (0.11 / n ** 0.6)) for n, g in ((1, 1.0), (2, 0.7), (3, 0.5), (5, 0.3), (7, 0.2)))
        save(f'bow_shot_{i + 1}', mix(0.9 * string * np.minimum(t / 0.002, 1), 0.8 * band(noise(0.08, 0.1), 1200, 7000) * fall(0.08, 0.008), (0.9 * sweep(0.24, 2200 * k, 5200 * k, 0.6, 0.2) * bell(0.24, 0.25), 0.01), 0.7 * wood(0.2, 310 * k, 0.03)), -14)
        save(f'arrow_hit_{i + 1}', mix(1.0 * thud(0.18, 230 * k, 90, 0.04), 0.9 * band(noise(0.14, 0.5), 250, 2200) * fall(0.14, 0.025), 0.6 * band(noise(0.06, 0.1), 2500, 8000) * fall(0.06, 0.007)), -13)
        save(f'arrow_wall_{i + 1}', mix(1.0 * band(noise(0.08, 0.1), 1600, 7000) * fall(0.08, 0.008), 0.8 * wood(0.35, 520 * k, 0.05) * (1 + 0.5 * np.sin(2 * np.pi * 27 * T(0.35))), 0.4 * thud(0.12, 200, 90, 0.03)), -19)
        save(f'arrow_snap_{i + 1}', mix(*[(rng.uniform(0.6, 1.0) * mix(band(noise(0.05, 0.1), 1200, 7500) * fall(0.05, 0.006), 0.7 * wood(0.12, rng.uniform(480, 900) * k, 0.02)), a) for a in (0.0, 0.028, 0.055)]), -18)
    save('bow_draw', mix(0.9 * creak(0.62, 480, 1300, 34, 78), 0.35 * sweep(0.62, 260, 700, 0.8, 0.5) * bell(0.62, 0.8, 1.4)), -25)

if __name__ == '__main__': main()
