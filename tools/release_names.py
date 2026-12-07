#!/usr/bin/env python3
"""The download names of a release carry its version (ToTheUnknown-0.1.1-windows.zip). This
puts the version of project.godot into the web page's links and file names (docs/index.html)
and the README, so the buttons give exactly that release:

    python3 tools/release_names.py

Run it for each release (tools/package.sh does); push the change only after the release with
its files is on GitHub, or the page links to files that do not exist yet.
"""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
version = re.search(r'^config/version="(.*)"', (ROOT / 'project.godot').read_text(), re.M)[1]
NAME = re.compile(r'ToTheUnknown-(?:\d+\.\d+\.\d+-)?(windows-setup\.exe|windows\.zip|linux\.tar\.gz)')
LINK = re.compile(r'releases/(?:latest/download|download/v\d+\.\d+\.\d+)/')
for f in ('docs/index.html', 'README.md'):
	path = ROOT / f
	text = path.read_text()
	new = LINK.sub(f'releases/download/v{version}/', NAME.sub(rf'ToTheUnknown-{version}-\1', text))
	if new != text:
		path.write_text(new)
		print(f'{f}: names of {version}')
