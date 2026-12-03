# Where the tools find what is not in this repository. Sourced by the shell tools; each
# can be set from outside instead (UH=... GODOT=... tools/export.sh).
#   UH         the Unknown Horizons fork the art comes from: ../unknown-horizons beside
#              this checkout if it is there, else the uh/ submodule
#   GODOT      the Godot 4.7.2 editor (default: under external/ of UH)
#   TEMPLATES  Godot 4.7.2 export templates: linux_release.x86_64, windows_release_x86_64.exe
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if [ -z "${UH:-}" ]; then
	if [ -d "$ROOT/../unknown-horizons/content" ]; then UH="$ROOT/../unknown-horizons"; else UH="$ROOT/uh"; fi
fi
UH="$(realpath -m "$UH")"
GODOT="$(realpath -m "${GODOT:-$UH/external/godot-4.7.2/Godot_v4.7.2-stable_linux.x86_64}")"
TEMPLATES="$(realpath -m "${TEMPLATES:-$UH/external/godot-4.7.2-templates}")"
