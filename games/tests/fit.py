#!/usr/bin/env python3
"""Сравнить настройки на боях без картинки: строка на вариант, по 4 процесса сразу.

tests/fit.py 12 "b=3 rules=new" "" "B.reaction=0.26" "pl_wall=0"
             |   |               |   поправить голову мага B, или строку меню правил
             |   |               вариант без поправок
             |   общие аргументы для tests/sim.gd
             боёв на процесс (всего вчетверо больше)

За игрока A играет бот HUMAN. Он подобран по итогам 36 боёв человека 2026-12-26: так же часто попадает
и так же часто получает. Другой игрок A: добавь в общие аргументы a=3.
"""
import json, os, re, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

HUMAN = ("a=2 A.potions=3 A.fire_care=0.6 A.combo=0.1 A.cover=0.2 A.careless=0.3 A.shield_skill=0.15 A.feint=0 A.punish=0.4 "
         "A.lead=0.9 A.reaction=0.33 A.dodge_bolt=0.95 A.dodge_big=0.45 A.aim_error=2.0 A.gap=0.6 A.miss_mark=0.5")
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def run(args):
    out = subprocess.run(["timeout", "100", "godot", "--headless", "--fixed-fps", "60", "--path", ROOT, "res://tests/sim.tscn", "--", *args],
                         stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True).stdout
    report = re.search(r"^JSON (.*)$", out, re.M)
    return json.loads(report[1]) if report else None, re.findall(r"ERROR.*\n.*", out)[:1]


def main():
    n, common, variants = sys.argv[1], sys.argv[2].split(), sys.argv[3:] or [""]
    if not any(x.startswith("a=") for x in common):
        common = HUMAN.split() + common
    jobs = [[f"n={n}", f"seed={s}", *common, *v.split()] for v in variants for s in range(1, 5)]
    with ThreadPoolExecutor(4) as pool:
        done = list(pool.map(run, jobs))
    for i, v in enumerate(variants):
        part = done[i * 4:i * 4 + 4]
        got = [r for r, _ in part if r]
        fights, time, by = sum(j["n"] for j in got) or 1, sum(j["time"] for j in got) or 1, {}
        for j in got:
            for k, x in j["by"].items():
                by[k] = by.get(k, 0) + x

        froze = {q: by.get(f"{q} заморожен", 0) / fights for q in "AB"}

        def side(q):
            # чего маг не умеет, того и в строке нет
            use = [("снаряд", "снаряд попал"), ("фаербол", "фаербол задел"), ("столб", "столб попал"), ("лезвие", "лезвие попало"), ("вихрь", "вихрь поймал")] + [(k, k + " попал") for k in ("icicle", "shackles", "hail", "shatter", "ice_wall", "frost", "ice_beam", "ice_breath", "ice_spikes")]
            return ", ".join(f"{k} {100 * by.get(f'{q} {hit}', 0) / by[f'{q} {k}']:.0f}% ({by[f'{q} {k}'] / time * 60:.1f}/мин)" for k, hit in use if by.get(f"{q} {k}"))

        print(f"{v or 'без поправок'}\n   A победил {sum(j['wa'] for j in got)} из {fights}, бой {time / fights:.0f} с\n   A: {side('A')}\n   B: {side('B')}" + (f"\n   заморожен за бой: A {froze['A']:.1f}, B {froze['B']:.1f}" if any(froze.values()) else ""))
        for _, error in part:
            if error:
                print("   ОШИБКА", error[0])


if __name__ == "__main__":
    main()
