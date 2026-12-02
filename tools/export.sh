#!/usr/bin/env bash
# Exports the game for Linux and Windows in one go, from Linux:
#   dist/godot-ttu/tools/export.sh [out dir]
# Default out dir: dist/godot-ttu-export/{linux,windows} on master, dist/godot-ttu-ai-export on
# ai-players, dist/godot-ttu-<branch>-export on other branches. Each holds the program and its
# .pck (the game's data); copy the whole folder to play it elsewhere.
#
# Needs (all under external/ of the UH checkout, not in git):
#   godot-4.7.2/Godot_v4.7.2-stable_linux.x86_64   the editor (does the export)
#   godot-4.7.2-templates/linux_release.x86_64      from the official export templates
#   godot-4.7.2-templates/windows_release_x86_64.exe   (Godot_v4.7.2-stable_export_templates.tpz)
# and gen/ made by tools/convert_uh.py. The presets are written here each time with the
# templates' absolute paths (export_presets.cfg is not in git).
set -euo pipefail

here="$(cd "$(dirname "$0")/.." && pwd)"
uh="$(cd "$here/../.." && pwd)"
godot="$uh/external/godot-4.7.2/Godot_v4.7.2-stable_linux.x86_64"
templates="$uh/external/godot-4.7.2-templates"
# default by branch: master's build and a branch's build never overwrite each other
branch="$(git -C "$here" branch --show-current 2>/dev/null || true)"
case "$branch" in
	master|"") default="$uh/dist/godot-ttu-export" ;;
	ai-players) default="$uh/dist/godot-ttu-ai-export" ;;
	*) default="$uh/dist/godot-ttu-${branch//\//-}-export" ;;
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
"$godot" --headless --path "$here" --export-release "Linux" "$out/linux/ToTheUnknown.x86_64"
"$godot" --headless --path "$here" --export-release "Windows" "$out/windows/ToTheUnknown.exe"
for target in linux windows; do  # the authors and licences of the art, sounds and fonts
	cp "$uh/doc/LICENSE" "$out/$target/LICENSE.txt"
	cp -r "$uh/doc/licenses" "$out/$target/licenses"
done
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
ls -la "$out/linux" "$out/windows"
