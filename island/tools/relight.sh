#!/bin/zsh
# zsh tools/relight.sh ground : re-lights one outdoor part without freezing the Mac.
# Waits until the Mac is calm, uses 4 cores, and stops its own job if two or more other Blender jobs start.
B=/Applications/Blender.app/Contents/MacOS/Blender; export SP=$(mktemp -d); LOG=$SP/log
others() { pgrep -x Blender | grep -vx "${1:-none}" | wc -l | tr -d ' '; }
for i in {1..90}; do l=$(sysctl -n vm.loadavg | awk '{print int($2)}'); [[ $l -lt 8 && $(others) -eq 0 ]] && break; [[ $i -eq 90 ]] && { echo "GAVE UP: Mac stayed busy for 30 minutes"; exit 1; }; sleep 20; done
echo "started $(date +%H:%M)"; nice -n 15 $B -t 4 -b --factory-startup -P env/island.py -- $1 > $LOG 2>&1 & J=$!
while kill -0 $J 2>/dev/null; do sleep 5; if [[ $(others $J) -ge 2 ]]; then kill $J; echo "STOPPED ITSELF: other Blender jobs started"; exit 1; fi; done
grep -E "^BAKE|Error|line [0-9]+, in" $LOG | cut -c1-200; echo "finished $(date +%H:%M)"; ls -la game/data/isl_$1.js
