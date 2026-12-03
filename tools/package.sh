#!/usr/bin/env bash
# The downloads of a release, from the builds of tools/export.sh:
#   tools/package.sh [build dir]   (default build/)
# makes <build>/ToTheUnknown-linux.tar.gz and <build>/ToTheUnknown-windows.zip, each with one
# folder "To The Unknown <version>" inside. The file names carry no version, so the web page's
# links (releases/latest/download/...) always give the newest release.
set -euo pipefail
source "$(dirname "$0")/paths.sh"
build="$(realpath -m "${1:-$ROOT/build}")"
version="$(sed -n 's/^config\/version="\(.*\)"/\1/p' "$ROOT/project.godot")"
name="To The Unknown $version"
for t in linux windows; do
	[ -d "$build/$t" ] || { echo "missing: $build/$t (run tools/export.sh)" >&2; exit 1; }
done
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/$name" && cp -r "$build/linux/." "$tmp/$name/"  # (build/linux is a link)
tar -C "$tmp" -czf "$build/ToTheUnknown-linux.tar.gz" "$name"
rm -rf "${tmp:?}/$name"
mkdir -p "$tmp/$name" && cp -r "$build/windows/." "$tmp/$name/"
(cd "$tmp" && python3 -I -c 'import sys, zipfile, os
with zipfile.ZipFile(sys.argv[1], "w", zipfile.ZIP_DEFLATED) as z:
    for d, _, fs in os.walk(sys.argv[2]):
        for f in fs:
            z.write(os.path.join(d, f))' "$build/ToTheUnknown-windows.zip" "$name")
ls -la "$build"/ToTheUnknown-*
