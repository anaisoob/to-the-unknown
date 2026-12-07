#!/usr/bin/env bash
# Makes the Windows installer build/ToTheUnknown-<version>-windows-setup.exe from build/windows
# (tools/export.sh first) with Inno Setup 6 (tools/windows-installer.iss) under Wine:
#   tools/windows-installer.sh [build dir]
# Needs WINE (wine, e.g. the system's) and ISCC (Inno Setup's ISCC.exe in WINEPREFIX); see
# tools/paths.sh. Once, to install Inno Setup 6 into a prefix of its own:
#   WINEPREFIX=~/.wine-inno wine innosetup-6.x.exe /VERYSILENT /CURRENTUSER '/DIR=C:\InnoSetup'
set -euo pipefail

source "$(dirname "$0")/paths.sh"
out="$(realpath -m "${1:-$ROOT/build}")"
if [ ! -f "$out/windows/ToTheUnknown.exe" ]; then
	echo "no Windows export in $out/windows: run tools/export.sh first" >&2
	exit 1
fi
if ! command -v "$WINE" >/dev/null 2>&1 || [ ! -f "$ISCC" ]; then
	echo "no Windows installer: Wine ($WINE) or Inno Setup ($ISCC) missing, see tools/paths.sh" >&2
	exit 1
fi
version="$(sed -n 's/^config\/version="\(.*\)"/\1/p' "$ROOT/project.godot")"
rm -f "$out"/ToTheUnknown-*setup.exe
WINEPREFIX="$ISCC_PREFIX" WINEDEBUG=-all "$WINE" "$ISCC" /Q "/DAppVersion=$version" \
	"/DSourceDir=Z:${out//\//\\}\\windows" "/DOutputDir=Z:${out//\//\\}" \
	"Z:${ROOT//\//\\}\\tools\\windows-installer.iss"
ls -la "$out"/ToTheUnknown-"$version"-windows-setup.exe
