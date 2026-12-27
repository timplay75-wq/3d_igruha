#!/bin/bash
# Снять скилл: tests/shoot.sh do=meteor at=0.3,0.8,1.2 out=/tmp/meteor.png. Что ещё можно, написано в tests/stage.gd.
# GODOT: путь к движку. SIZE=1600x900: размер окна. На машине без видеокарты рисует процессором (lavapipe), 6 моментов занимают около минуты.
cd "$(dirname "$0")/.."
[ -f /opt/lavapipe/lvp_icd.json ] && export VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json
export LP_NUM_THREADS=${LP_NUM_THREADS:-2}
SIZE=${SIZE:-960x540}
FPS=30; for a in "$@"; do case $a in fps=*) FPS=${a#fps=};; esac; done   # fps=15: вдвое быстрее, если моменты поздние и точность до сотых не нужна
timeout ${LIM:-600} xvfb-run -a -s "-screen 0 ${SIZE}x24" "${GODOT:-godot}" --path . --audio-driver Dummy --resolution $SIZE --fixed-fps $FPS res://tests/stage.tscn -- "$@" 2>&1 | grep -E "снято|SCRIPT ERROR|ERROR: res|Parse|gd:[0-9]" | head -${LINES_MAX:-20}
