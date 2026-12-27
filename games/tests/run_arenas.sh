#!/bin/bash
# tests/run_arenas.sh          -> описание и бои на каждой арене из maps.gd, по четыре процесса разом
# tests/run_arenas.sh 6 rift   -> по 6 боёв только на арене rift
cd "$(dirname "$0")/.."
N=${1:-4}; IDS=${2:-$(grep -oP '^\t\K[a-z]+(?= = \{title)' scripts/arena/maps.gd)}; OUT=$(mktemp -d)
one() { timeout 170 godot --headless --fixed-fps 60 --path . "res://tests/$1.tscn" -- "${@:3}" > "$OUT/$2.txt" 2>&1 || echo "НЕТ   $2: код $?" >> "$OUT/$2.txt"; }
for m in $IDS; do
	echo "arena_test $m.0 map=$m"
	echo "arena_fight $m.1 map=$m n=$N knights=4 mage=0 seed=1"
	echo "arena_fight $m.2 map=$m n=$N knights=0 mage=2 school=0 seed=2"
	echo "arena_fight $m.3 map=$m n=$N knights=3 mage=2 school=1 seed=3"
	echo "arena_fight $m.4 map=$m n=$N knights=0 mage=3 school=2 hero=ai rival=3 seed=4"
done > "$OUT/list"
export -f one; export OUT
xargs -P 4 -L 1 bash -c 'one "$@"' _ < "$OUT/list"
for m in $IDS; do
	echo "== $m: $(grep -h '^итог' "$OUT/$m.0.txt")"
	grep -hE 'НЕТ|SCRIPT ERROR|^ +at: .*\.gd' "$OUT/$m".*.txt | sort | uniq -c | head -8
	grep -hE '^ИТОГ|места: .|враги получили' "$OUT/$m".[1-4].txt
done
