#!/bin/bash
# The AI games the fixes are measured with, two at a time.
#   audit/games/run.sh NAME [OUT]    this checkout's scripts; saves OUT/NAME_<game>.json
# Then: python3 -I audit/games/people.py OUT   (people by tier, storage tents, frigates, gold)
# It plays from a copy, so the checkout may be edited meanwhile. Takes about 25 minutes.
cd "$(dirname "$0")/../.." || exit 1
G=$(realpath ../../external/godot-4.7.2/Godot_v4.7.2-stable_linux.x86_64)
NAME=${1:?name}; OUT=$(realpath -m "${2:-../notes/ai-games}"); mkdir -p "$OUT"
COPY=$(mktemp -d); cp -r scripts scenes project.godot .godot "$COPY/"; ln -s "$PWD/gen" "$COPY/gen"; cd "$COPY" || exit 1
j() { n=$1; shift; timeout 2400 "$G" --headless --path . --quit-after 5 -- "$@" --aipers=default --aitrace=1800 \
	--reportsave="$OUT/${NAME}_$n.json" > "$OUT/${NAME}_$n.log" 2>&1; }
MAP6="--map=random:6:150:50:70:70:30"; MAP23="--map=random:23:150:50:70:70:30 --seed=23 --ai=3"
one() { for s in 1 2 3; do j "dev_easy_$s" --ai=1 --aidiff=easy --seed=$s --report=5400; done
	j s6_easy $MAP6 --seed=6 --ai=1 --aidiff=easy --report=3600; j r23_easy $MAP23 --aidiff=easy --report=5400; }
two() { for s in 6 7 8; do j "s6_hard_$s" $MAP6 --seed=$s --ai=1 --aidiff=hard --report=5400; done
	j r23_hard $MAP23 --aidiff=hard --report=5400; }
one & two & wait
rm -rf "$COPY"; grep -l "SCRIPT ERR" "$OUT/${NAME}"_*.log
