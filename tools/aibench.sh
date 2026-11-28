#!/bin/bash
# What the AI's ticks cost at one moment of a game, before and after a change:
#   tools/aibench.sh SAVE.json [SECONDS=600] [LINES=25]
# loads the save (make one with: G -- --map=... --ai=1 --aidiff=hard --run=4800 --saveto=/path.json),
# runs it headless and prints the "aiprof" lines sorted by total time (calls x average),
# then a checksum of the final "ai:" line (the same checksum: the AI decided the same).
cd "$(dirname "$0")/.." || exit 1
log=$(mktemp)
../../external/godot-4.7.2/Godot_v4.7.2-stable_linux.x86_64 --headless --path . --quit-after 5 -- \
	--loadfrom="$1" --report="${2:-600}" > "$log" 2>&1
grep "SCRIPT ERROR" "$log" | head -3
grep "^aiprof" "$log" | awk '{for(i=1;i<=NF;i++){if($i=="calls")c=$(i+1); if($i=="avg")a=$(i+1)}; printf "%9.0f %s\n", c*a, $0}' \
	| sort -n -r | head -"${3:-25}"
grep "^ai:" "$log" | md5sum
rm -f "$log"
