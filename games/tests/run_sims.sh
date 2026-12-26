#!/bin/bash
# tests/run_sims.sh 2 2 8   -> по 8 боёв в 4 процессах, уровень 2 против 2
cd "$(dirname "$0")/.."
for s in 1 2 3 4; do timeout 110 godot --headless --fixed-fps 60 --path . res://tests/sim.tscn -- n=${3:-6} a=$1 b=$2 seed=$s 2>&1 | grep -E '^(бои|урон|выпущ|средний|планы)|SCRIPT ERROR|at:.*gd' > /tmp/sim_$s.txt & done; wait
cat /tmp/sim_1.txt; for s in 2 3 4; do grep -E '^бои|ERROR|gd' /tmp/sim_$s.txt; done
