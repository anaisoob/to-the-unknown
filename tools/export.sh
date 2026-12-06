#!/usr/bin/env bash
# Exports the game for Linux and Windows in one go, from Linux:
#   tools/export.sh [out dir]
# Default out dir: build/{linux,windows} on the main line (main, master, ai-players),
# build-<branch>/ on other branches. Each holds the program and its .pck (the game's data);
# copy the whole folder to play it elsewhere.
#
# Needs (see tools/paths.sh for where they are looked for):
#   GODOT       the Godot 4.7.2 editor (does the export)
#   TEMPLATES   linux_release.x86_64 and windows_release_x86_64.exe from the official
#               export templates (Godot_v4.7.2-stable_export_templates.tpz)
# and gen/ made by tools/convert_uh.py. The presets are written here each time with the
# templates' absolute paths (export_presets.cfg is not in git).
set -euo pipefail

source "$(dirname "$0")/paths.sh"
here="$ROOT"
uh="$UH"
godot="$GODOT"
templates="$TEMPLATES"
# default by branch: master's build and a branch's build never overwrite each other
branch="$(git -C "$here" branch --show-current 2>/dev/null || true)"
case "$branch" in
	main|master|ai-players|"") default="$here/build" ;;
	*) default="$here/build-${branch//\//-}" ;;
esac
out="$(realpath -m "${1:-$default}")"

for f in "$godot" "$templates/linux_release.x86_64" "$templates/windows_release_x86_64.exe" \
		"$here/gen/world.json"; do
	if [ ! -e "$f" ]; then
		echo "missing: $f" >&2
		exit 1
	fi
done

cat > "$here/export_presets.cfg" <<EOF
[preset.0]

name="Linux"
platform="Linux"
runnable=true
dedicated_server=false
custom_features=""
export_filter="all_resources"
include_filter="*.json"
exclude_filter="tools/*"
export_path=""

[preset.0.options]

custom_template/debug=""
custom_template/release="$templates/linux_release.x86_64"
debug/export_console_wrapper=0
binary_format/embed_pck=false
texture_format/s3tc_bptc=true
texture_format/etc2_astc=false
binary_format/architecture="x86_64"

[preset.1]

name="Windows"
platform="Windows Desktop"
runnable=true
dedicated_server=false
custom_features=""
export_filter="all_resources"
include_filter="*.json"
exclude_filter="tools/*"
export_path=""

[preset.1.options]

custom_template/debug=""
custom_template/release="$templates/windows_release_x86_64.exe"
debug/export_console_wrapper=0
binary_format/embed_pck=false
texture_format/s3tc_bptc=true
texture_format/etc2_astc=false
binary_format/architecture="x86_64"
codesign/enable=false
application/modify_resources=true
application/icon="res://gen/gui/icon.ico"
application/product_name="To The Unknown"
application/file_description="To The Unknown"
EOF

# the imported resources must be up to date, otherwise the export lacks them
"$godot" --headless --path "$here" --import >/dev/null 2>&1

rm -rf "$out/linux" "$out/windows"
mkdir -p "$out/linux" "$out/windows"
touch "$out/.gdignore"  # inside the project (build/): Godot must not import or export it
"$godot" --headless --path "$here" --export-release "Linux" "$out/linux/ToTheUnknown.x86_64"
"$godot" --headless --path "$here" --export-release "Windows" "$out/windows/ToTheUnknown.exe"
for target in linux windows; do  # the authors and licences of the art, sounds and fonts
	cp "$here/gen/LICENSE.txt" "$out/$target/LICENSE.txt"  # written by the converter with the art
	cp -r "$here/gen/licenses" "$out/$target/licenses"
	rm -f "$out/$target/licenses/.gdignore"
done
# the engine's own licence and those of the libraries built into it (MIT: must go along)
"$godot" --headless --script "$here/tools/godot_license.gd" 2>/dev/null | sed '1,2{/^Godot Engine v/d;/^$/d}' \
	> "$out/linux/licenses/GODOT.txt"
cp "$out/linux/licenses/GODOT.txt" "$out/windows/licenses/GODOT.txt"
# for Linux menus: asks the desktop (GNOME, KDE) for the stronger graphics card of two; it
# starts the game next to it (%k: where this file lies)
cp "$here/gen/gui/icon.png" "$out/linux/to-the-unknown.png"  # an icon to choose for it
cat > "$out/linux/to-the-unknown.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=To The Unknown
Comment=Build settlements, trade and explore
Exec=sh -c 'cd "$(dirname "$1")" && exec ./ToTheUnknown.x86_64' sh %k
Icon=applications-games
Categories=Game;StrategyGame;
Terminal=false
PrefersNonDefaultGPU=true
X-KDE-RunOnDiscreteGpu=true
EOF
chmod +x "$out/linux/to-the-unknown.desktop"
# Windows installer (tools/windows-installer.iss) when Wine and Inno Setup are there
if [ -x "$WINE" ] && [ -f "$ISCC" ]; then
	version="$(sed -n 's/^config\/version="\(.*\)"/\1/p' "$here/project.godot")"
	rm -f "$out"/ToTheUnknown-*-setup.exe
	WINEPREFIX="$ISCC_PREFIX" WINEDEBUG=-all "$WINE" "$ISCC" /Q "/DAppVersion=$version" \
		"/DSourceDir=Z:${out//\//\\}\\windows" "/DOutputDir=Z:${out//\//\\}" \
		"Z:${here//\//\\}\\tools\\windows-installer.iss"
else
	echo "no Windows installer: Wine or Inno Setup missing (see tools/paths.sh)"
fi
ls -la "$out/linux" "$out/windows"
