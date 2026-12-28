#!/usr/bin/env python3
"""Кто куда встаёт в бою: tests/field_fight.py 6 "foes=mage:3:2,heavy,sword,archer" "foes=mage:3:0,mage:3:1"
Первое число: боёв на процесс, процессов четыре. Каждый следующий аргумент это отдельный вариант. GAME: другая папка с игрой, SKILLS=1: печатать и скиллы, BOOKS=1: с какими скиллами маг чаще побеждает."""
import json, os, re, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
ROOT = os.environ.get("GAME") or os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

def run(a):
    out = subprocess.run(["timeout", os.environ.get("LIMIT", "55"), os.environ.get("GODOT", "godot"), "--headless", "--fixed-fps", "60", "--path", ROOT, "res://tests/field_fight.tscn", "--", *a], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True).stdout
    r = re.search(r"^JSON (.*)$", out, re.M)
    return json.loads(r[1]) if r else None, sorted(set(re.findall(r"(?:SCRIPT ERROR|Parse Error).*\n.*", out)))[:3], re.findall(r"^бой.*$", out, re.M)

n, variants = sys.argv[1], sys.argv[2:] or [""]
jobs = [[f"n={n}", f"seed={s}", *v.split()] for v in variants for s in range(1, 5)]
with ThreadPoolExecutor(4) as pool: done = list(pool.map(run, jobs))
for i, v in enumerate(variants):
    part = done[i * 4:i * 4 + 4]; ok = [r for r, _, _ in part if r]
    add = lambda key: {k: sum(j[key].get(k, 0) for j in ok) for k in sorted({k for j in ok for k in j[key]})}
    got, alive = add("got"), add("alive"); fights = sum(j["n"] for j in ok) or 1
    print(f"\n{v or 'как есть'}: боёв {fights}, герой победил {sum(j['won'] for j in ok)}, проиграл {sum(j['lost'] for j in ok)}, бой {sum(j['time'] for j in ok) / fights:.0f} с")
    for who in alive:
        m = alive[who] / 60 or 1
        s = [f"{k.split(': ')[1]} {x / m:.1f}" for k, x in got.items() if k.startswith(who + ":")]
        print(f"   {who} (за минуту жизни): " + ", ".join(s))
    if os.environ.get("SKILLS"):
        use = {}
        for j in ok:
            for k, (a, b) in j["used"].items(): use[k] = [use.get(k, [0, 0])[0] + a, use.get(k, [0, 0])[1] + b]
        print("   " + ", ".join(f"{k} {a}/{b}" for k, (a, b) in sorted(use.items())))
    if os.environ.get("BOOKS"):
        book = {}
        for j in ok:
            for won, kit in j["books"]:
                for k in kit or []: book.setdefault(k, []).append(won)
        print("   маг побеждает, когда у него есть: " + ", ".join(f"{k} {sum(v)}/{len(v)} ({100 * sum(v) // len(v)}%)" for k, v in sorted(book.items(), key=lambda q: -sum(q[1]) / len(q[1]))))
    for _, err, say in part:
        for e in err: print("   ОШИБКА", e)
        for x in say: print("  ", x)
