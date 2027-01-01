#!/usr/bin/env bash
# Exports the game for Linux, Windows and macOS in one go, from Linux:
#   tools/export.sh [--linux] [out dir]
# --linux: the Linux build only (the everyday test build; Windows and macOS only for a
# release or when asked).
# Default out dir: build/{linux,windows} on main,
# build-<branch>/ on other branches. Each holds the program and its .pck (the game's data);
# copy the whole folder to play it elsewhere.
#
# Needs (see tools/paths.sh for where they are looked for):
#   GODOT       the Godot 4.7.2 editor (does the export)
#   TEMPLATES   linux_release.x86_64 and windows_release_x86_64.exe from the official
#               export templates (Godot_v4.7.2-stable_export_templates.tpz); macos.zip
#               from there too gives a macOS build (build*/macos/ToTheUnknown-macos.zip,
#               a universal .app, signed ad-hoc only, not notarised: see its README.txt)
# and gen/ made by tools/convert_uh.py. The presets are written here each time with the
# templates' absolute paths (export_presets.cfg is not in git).
set -euo pipefail

source "$(dirname "$0")/paths.sh"
here="$ROOT"
uh="$UH"
godot="$GODOT"
templates="$TEMPLATES"
# default by branch: main's build and a branch's build never overwrite each other
branch="$(git -C "$here" branch --show-current 2>/dev/null || true)"
case "$branch" in
	main|"") default="$here/build" ;;
	*) default="$here/build-${branch//\//-}" ;;
esac
platforms="linux windows"
if [ "${1:-}" = "--linux" ]; then
	platforms="linux"
	shift
fi
out="$(realpath -m "${1:-$default}")"

needed=("$godot" "$templates/linux_release.x86_64" "$here/gen/world.json")
[ "$platforms" = linux ] || needed+=("$templates/windows_release_x86_64.exe")
for f in "${needed[@]}"; do
	if [ ! -e "$f" ]; then
		echo "missing: $f" >&2
		exit 1
	fi
done

version="$(sed -n 's/^config\/version="\(.*\)"/\1/p' "$here/project.godot")"
cat > "$here/export_presets.cfg" <<EOF
[preset.0]

name="Linux"
platform="Linux"
runnable=true
dedicated_server=false
custom_features=""
export_filter="all_resources"
include_filter="*.json,gen/opaque.bin"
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
include_filter="*.json,gen/opaque.bin"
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

[preset.2]

name="macOS"
platform="macOS"
runnable=true
dedicated_server=false
custom_features=""
export_filter="all_resources"
include_filter="*.json,gen/opaque.bin"
exclude_filter="tools/*"
export_path=""

[preset.2.options]

export/distribution_type=1
binary_format/architecture="universal"
custom_template/debug="$templates/macos.zip"
custom_template/release="$templates/macos.zip"
debug/export_console_wrapper=0
application/icon="res://gen/gui/icon.png"
application/bundle_identifier="io.github.anaisoob.totheunknown"
application/signature="TTUK"
application/app_category="Strategy-games"
application/short_version="$version"
application/version="$version"
application/min_macos_version_x86_64="10.13"
application/min_macos_version_arm64="11.00"
display/high_res=true
codesign/codesign=1
notarization/notarization=0
texture_format/s3tc_bptc=true
texture_format/etc2_astc=true
EOF

# the imported resources must be up to date, otherwise the export lacks them; the very first
# import of a fresh clone (no .godot/ yet) imports everything but Godot 4.7.2 aborts at its end,
# a second run finishes it
"$godot" --headless --path "$here" --import >/dev/null 2>&1 ||
	"$godot" --headless --path "$here" --import >/dev/null 2>&1

# only the builds made now: a Linux test build keeps the Windows and macOS ones beside it
for target in $platforms; do rm -rf "${out:?}/$target"; done
[ "$platforms" = linux ] || rm -rf "${out:?}/macos"
for target in $platforms; do mkdir -p "$out/$target"; done
touch "$out/.gdignore"  # inside the project (build/): Godot must not import or export it
"$godot" --headless --path "$here" --export-release "Linux" "$out/linux/ToTheUnknown.x86_64"
if [ "$platforms" != linux ]; then
	"$godot" --headless --path "$here" --export-release "Windows" "$out/windows/ToTheUnknown.exe"
fi
for target in $platforms; do  # the authors and licences of the art, sounds and fonts
	cp "$here/gen/LICENSE.txt" "$out/$target/LICENSE.txt"  # written by the converter with the art
	cp -r "$here/gen/licenses" "$out/$target/licenses"
	rm -f "$out/$target/licenses/.gdignore"
done
# the engine's own licence and those of the libraries built into it (MIT: must go along)
"$godot" --headless --script "$here/tools/godot_license.gd" 2>/dev/null | sed '1,2{/^Godot Engine v/d;/^$/d}' \
	> "$out/linux/licenses/GODOT.txt"
[ "$platforms" = linux ] || cp "$out/linux/licenses/GODOT.txt" "$out/windows/licenses/GODOT.txt"
# macOS: a universal .app in a zip, written from Linux (ad-hoc signed, not notarised), the
# licences and a note on the first start beside it
if [ "$platforms" = linux ]; then
	:
elif [ -f "$templates/macos.zip" ]; then
	mkdir -p "$out/macos"
	"$godot" --headless --path "$here" --export-release "macOS" "$out/macos/ToTheUnknown-macos.zip"
	cp "$here/gen/LICENSE.txt" "$out/macos/LICENSE.txt"
	cp -r "$out/linux/licenses" "$out/macos/licenses"
	cp "$here/tools/macos-README.txt" "$out/macos/README.txt"
else
	echo "no macOS build: macos.zip missing in $templates"
fi
# for Linux menus: asks the desktop (GNOME, KDE) for the stronger graphics card of two; it
# starts the game next to it (%k: where this file lies)
# the game writes the absolute path of the icon into it at each start (scripts/desktopicon.gd);
# until the first start it shows a generic one (a relative Icon= path is not allowed)
cp "$here/gen/gui/icon.png" "$out/linux/to-the-unknown.png"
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
# Windows installer (tools/windows-installer.sh) when Wine and Inno Setup are there
if [ "$platforms" = linux ]; then
	:
elif command -v "$WINE" >/dev/null 2>&1 && [ -f "$ISCC" ]; then
	"$here/tools/windows-installer.sh" "$out"
else
	echo "no Windows installer: Wine or Inno Setup missing (see tools/paths.sh)"
fi
for target in $platforms; do ls -la "$out/$target"; done
if [ -d "$out/macos" ]; then  # (an "&&" here would end the script with 1 without it)
	ls -la "$out/macos"
fi
