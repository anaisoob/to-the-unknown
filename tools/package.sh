#!/usr/bin/env bash
# The downloads of a release, from the builds of tools/export.sh:
#   tools/package.sh [build dir]   (default build/)
# makes <build>/ToTheUnknown-<version>-linux.tar.gz and <build>/ToTheUnknown-<version>-windows.zip,
# each with one folder "To The Unknown <version>" inside, and puts that version into the web
# page's download links and the README (tools/release_names.py).
set -euo pipefail
source "$(dirname "$0")/paths.sh"
build="$(realpath -m "${1:-$ROOT/build}")"
version="$(sed -n 's/^config\/version="\(.*\)"/\1/p' "$ROOT/project.godot")"
name="To The Unknown $version"
for t in linux windows; do
	[ -d "$build/$t" ] || { echo "missing: $build/$t (run tools/export.sh)" >&2; exit 1; }
done
rm -f "$build"/ToTheUnknown-*linux.tar.gz "$build"/ToTheUnknown-*windows.zip  # only the newest
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
cp -r "$build/linux" "$tmp/$name"
tar -C "$tmp" -czf "$build/ToTheUnknown-$version-linux.tar.gz" "$name"
rm -rf "${tmp:?}/$name"
cp -r "$build/windows" "$tmp/$name"
(cd "$tmp" && python3 -I -c 'import sys, zipfile, os
with zipfile.ZipFile(sys.argv[1], "w", zipfile.ZIP_DEFLATED) as z:
    for d, _, fs in os.walk(sys.argv[2]):
        for f in fs:
            z.write(os.path.join(d, f))' "$build/ToTheUnknown-$version-windows.zip" "$name")
python3 -I "$ROOT/tools/release_names.py"
ls -la "$build"/ToTheUnknown-*
