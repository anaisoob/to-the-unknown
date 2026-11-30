#!/bin/bash
# The proof of the AI: audit/proof/run.sh SAVE.json... (see README.md)
SAVES=$(realpath "$@"); cd "$(dirname "$0")/../.." || exit 1
G=$(realpath ../../external/godot-4.7.2/Godot_v4.7.2-stable_linux.x86_64)
UH=$(realpath ../..); HERE=$PWD/audit/proof; OUT=$(mktemp -d)
COPY=$(mktemp -d); cp -r scripts scenes project.godot .godot "$COPY/"; ln -s "$PWD/gen" "$COPY/gen"
cp "$HERE/port.gd" "$COPY/scripts/proof.gd"
# every option instead of a random sample of them; the hook after loading
sed -i 's/^const FISHER_MAX_OPTIONS := .*/const FISHER_MAX_OPTIONS := 1000000/' "$COPY/scripts/ai/production.gd"
python3 -I "$HERE/patch.py" "$COPY"
for save in $SAVES; do
	n=$(basename "$save" .json); save=$(realpath "$save")
	(cd "$COPY" && timeout 900 "$G" --headless --path . --quit-after 5 -- --loadfrom="$save" --proof="$OUT/$n.port.json" > "$OUT/$n.port.log" 2>&1)
	grep -A4 "SCRIPT ERR" "$OUT/$n.port.log" | head -8
	(cd "$UH" && timeout 900 .venv-container/bin/python "$HERE/fork.py" "$save" "$OUT/$n.fork.json" "$OUT/$n.port.json" > "$OUT/$n.fork.log" 2>&1) || tail -5 "$OUT/$n.fork.log"
	python3 -I "$HERE/compare.py" "$OUT/$n.port.json" "$OUT/$n.fork.json"
done
rm -rf "$COPY"; echo "results: $OUT"
