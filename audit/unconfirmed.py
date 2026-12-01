#!/usr/bin/env python3
"""The rows marked a whole file at a time, per file: unconfirmed.py [PART] [FILE]."""
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
sys.dont_write_bytecode = True
import audit as A
out = {}
for part in ([sys.argv[1]] if len(sys.argv) > 1 else ['world', 'component', 'command', 'gui']):
	for r in A.load(part):
		if 'not yet confirmed function' in r['note'] and (len(sys.argv) < 3 or sys.argv[2] in r['file']):
			out.setdefault(r['file'], []).append(r['name'])
for f, names in out.items():
	print(f'{f} ({len(names)}):', ' '.join(names))
