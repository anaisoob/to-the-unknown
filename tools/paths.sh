# Where the tools find what is not in this repository. Sourced by the shell tools; each
# can be set from outside instead (UH=... GODOT=... tools/export.sh).
#   UH         the Unknown Horizons fork the art comes from: ../unknown-horizons beside
#              this checkout if it is there, else the uh/ submodule
#   GODOT      the Godot 4.7.2 editor (default: under external/ of UH)
#   TEMPLATES  Godot 4.7.2 export templates: linux_release.x86_64, windows_release_x86_64.exe
#   WINE, ISCC the Windows installer (optional): Wine and Inno Setup's ISCC.exe in WINEPREFIX
#              (default: under external/ of UH); without them export.sh makes no installer
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if [ -z "${UH:-}" ]; then
	if [ -d "$ROOT/../unknown-horizons/content" ]; then UH="$ROOT/../unknown-horizons"; else UH="$ROOT/uh"; fi
fi
UH="$(realpath -m "$UH")"
GODOT="$(realpath -m "${GODOT:-$UH/external/godot-4.7.2/Godot_v4.7.2-stable_linux.x86_64}")"
TEMPLATES="$(realpath -m "${TEMPLATES:-$UH/external/godot-4.7.2-templates}")"
WINE="${WINE:-$UH/external/wine-11.23-amd64-wow64/bin/wine}"
ISCC_PREFIX="${ISCC_PREFIX:-$UH/external/wineprefix-inno}"
ISCC="${ISCC:-$ISCC_PREFIX/drive_c/InnoSetup/ISCC.exe}"
