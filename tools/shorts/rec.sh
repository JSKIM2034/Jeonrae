#!/bin/bash
# rec.sh name ; env SCENE PRE CAM DUR KEYS RAMP
cd /home/claude/jeonrae/source
mkdir -p /tmp/clips
LANG=ko_KR.UTF-8 timeout 590 xvfb-run -a -s "-screen 0 1280x2000x24" /tmp/godot/Godot_v4.4.1-stable_linux.x86_64 --rendering-method gl_compatibility --rendering-driver opengl3 --resolution 1080x1920 --fixed-fps 30 --write-movie /tmp/clips/$1.avi --path . res://tests_tmp/rec.tscn 2>&1 | grep -E "START_FRAME|END_FRAME|SCRIPT ERROR" | tee /tmp/clips/$1.frames
