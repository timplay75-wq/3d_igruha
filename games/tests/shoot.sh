#!/bin/bash
# Снять скилл: tests/shoot.sh do=meteor at=0.3,0.8,1.2 out=/tmp/meteor.png. Что ещё можно, написано в tests/stage.gd.
# GODOT: путь к движку. На машине без видеокарты рисует процессором (lavapipe), 6 моментов занимают около минуты.
cd "$(dirname "$0")/.."
[ -f /opt/lavapipe/lvp_icd.json ] && export VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json
export LP_NUM_THREADS=${LP_NUM_THREADS:-2}
timeout 240 xvfb-run -a -s "-screen 0 960x540x24" "${GODOT:-godot}" --path . --audio-driver Dummy --resolution 960x540 --fixed-fps 30 res://tests/stage.tscn -- "$@" 2>&1 | grep -E "снято|SCRIPT ERROR|ERROR: res|Parse|gd:[0-9]" | head -${LINES_MAX:-20}
