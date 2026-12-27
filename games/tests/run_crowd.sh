#!/bin/bash
# tests/run_crowd.sh 8 foes=heavy,archer area=wave   -> по 8 боёв в 4 процессах, итоги вместе; дальше любые настройки crowd.gd
cd "$(dirname "$0")/.."
out=$(mktemp -d)
for s in 1 2 3 4; do timeout 500 godot --headless --fixed-fps 60 --path . res://tests/crowd.tscn -- n=${1:-6} seed=$s ${@:2} > $out/$s.txt 2>&1 & done; wait
grep -hE 'ERROR|\.gd:' $out/*.txt | sort | uniq -c | head -5
python3 - $out <<'P'
import re,sys,glob
T=[open(f).read() for f in sorted(glob.glob(sys.argv[1]+'/*.txt'))]
def m(p): return [[float(x) for x in g] for t in T for g in re.findall(p,t)]
w=m(r'победил (\d+) из (\d+), бой (\d+) с, осталось здоровья (\d+), врагов ([\d.]+)'); c=m(r'задел ([\d.]+), ударов (\d+); стрелы (\d+) из (\d+); урон врагам ([\d.]+) в секунду, герою ([\d.]+)'); o=m(r'урон своим мечом (\d+)')
if not w or not c: print(T[0][-1500:]); sys.exit(1)
a=lambda L,i: sum(x[i] for x in L)/len(L)
s=lambda L,i: sum(x[i] for x in L)
print('побед %d/%d  бой %.0f с  врагов осталось %.1f | за удар задел %.2f | стрелы %d%% из %d | урон врагам %.1f/с, герою %.1f/с | своим мечом %d'%(s(w,0),s(w,1),a(w,2),a(w,4),sum(x[0]*x[1] for x in c)/max(1,s(c,1)),100*s(c,2)/max(1,s(c,3)),s(c,3),a(c,4),a(c,5),s(o,0)))
P
rm -r $out
