#!/usr/bin/env python3
"""The list of everything in the fork's Python code and its state in the port.

    audit.py scan [part]          read the fork, update the list (part: a folder of horizons, or root; default ai)
    audit.py todo [part] [file]   what is not reviewed yet
    audit.py show FILE            the list of one fork file
    audit.py set FILE NAME STATE PLACE [NOTE]   (PLACE: "-" or script.gd:function, several with ",")
    audit.py check                the places named exist, the states are known
    audit.py report               audit/README.md

A function, or the constants of a class or module, is one item with the hash of its code. When
the fork changes it, its state falls back to "todo" (the old one is kept in the note).
States: same, different (on purpose, the note says why), missing, unneeded, todo.
"""
import ast
import csv
import datetime
import hashlib
import os
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
PORT = HERE.parent
# the fork as it is published: local/main in ../unknown-horizons (AUDIT_UH to override)
UH = Path(os.environ.get('AUDIT_UH', PORT.parent / 'unknown-horizons'))
STATES = ('same', 'different', 'missing', 'unneeded', 'todo')
FIELDS = ['file', 'name', 'hash', 'state', 'place', 'date', 'note']


def digest(nodes):
	text = '\n'.join(ast.dump(n) for n in nodes)
	return hashlib.sha1(text.encode()).hexdigest()[:10]


def without_docstring(node):
	body = node.body
	if body and isinstance(body[0], ast.Expr) and isinstance(body[0].value, ast.Constant) \
			and isinstance(body[0].value.value, str):
		node.body = body[1:] or [ast.Pass()]
	return node


def items(path):
	"""(name, hash) of the functions and constants of one Python file, in order."""
	def walk(body, prefix):
		constants = [n for n in body if isinstance(n, (ast.Assign, ast.AnnAssign)) and not (
			isinstance(n, ast.Assign) and any(isinstance(t, ast.Name) and t.id in ('log', '__slots__') for t in n.targets))]
		if constants:
			yield prefix + '(constants)', digest(constants)
		seen = {}
		for n in body:
			if isinstance(n, (ast.FunctionDef, ast.AsyncFunctionDef)):
				seen[n.name] = seen.get(n.name, 0) + 1
				name = prefix + n.name + ('#%d' % seen[n.name] if seen[n.name] > 1 else '')
				yield name, digest([without_docstring(n)])
			elif isinstance(n, ast.ClassDef):
				yield from walk(n.body, prefix + n.name + '.')
	yield from walk(ast.parse(path.read_text()).body, '')


def part_file(part):
	return HERE / f'{part}.tsv'


def load(part):
	f = part_file(part)
	if not f.exists():
		return []
	with f.open(newline='') as h:
		return list(csv.DictReader(h, delimiter='\t', quoting=csv.QUOTE_NONE, escapechar='\\'))


def save(part, rows):
	with part_file(part).open('w', newline='') as h:
		w = csv.DictWriter(h, FIELDS, delimiter='\t', quoting=csv.QUOTE_NONE, escapechar='\\', lineterminator='\n')
		w.writeheader()
		w.writerows(rows)


def scan(part):
	old = {(r['file'], r['name']): r for r in load(part)}
	rows, changed, gone = [], [], set(old)
	base = UH / 'horizons'
	for path in sorted(base.glob('*.py') if part == 'root' else (base / part).rglob('*.py')):
		name = str(path.relative_to(UH / 'horizons'))
		for item, h in items(path):
			row = old.get((name, item))
			gone.discard((name, item))
			if row is None:
				row = dict.fromkeys(FIELDS, '') | {'file': name, 'name': item, 'state': 'todo'}
			elif row['hash'] != h and row['state'] != 'todo':
				changed.append(f'{name} {item}')
				row['note'] = f'fork changed, was {row["state"]}: {row["note"]}'
				row['state'] = 'todo'
			row['hash'] = h
			rows.append(row)
	save(part, rows)
	print(len(rows), 'items,', len(changed), 'changed in the fork,', len(gone), 'gone')
	for c in changed:
		print('  changed', c)
	for c in sorted(gone):
		print('  gone', *c)


def parts():
	return sorted(f.stem for f in HERE.glob('*.tsv'))


def set_state(file, name, state, place, note=''):
	assert state in STATES, state
	for part in parts():
		rows = load(part)
		hit = [r for r in rows if r['file'] == file and (r['name'] == name or name == '*' and r['state'] == 'todo')]
		for r in hit:
			r.update(state=state, place='' if place == '-' else place, note=note,
			         date=datetime.date.today().isoformat())
		if hit:
			save(part, rows)
			return len(hit)
	sys.exit(f'not in the list: {file} {name}')


def check():
	bad, text = 0, {}
	for part in parts():
		for r in load(part):
			if r['state'] not in STATES:
				print('state', r)
				bad += 1
			if r['state'] == 'same' and not r['place'] or r['state'] in ('different', 'missing', 'unneeded') and not r['note']:
				print('place or note missing:', r['file'], r['name'], r['state'])
				bad += 1
			for place in filter(None, r['place'].split(',')):
				f, _, func = place.strip().partition(':')
				if f not in text:
					p = PORT / 'scripts' / f
					text[f] = p.read_text() if p.exists() else None
				if text[f] is None or func and not re.search(rf'^(static )?(func|const|var) {re.escape(func)}\b', text[f], re.M):
					print('no such place:', place, '<-', r['file'], r['name'])
					bad += 1
	print('problems:', bad)
	return bad


def report():
	out = ['# What of the fork is in the port', '',
		'Made by `audit.py report`; the lists are the `.tsv` files here, `audit.py` says how to use them.', '']
	for part in parts():
		rows = load(part)
		n = {s: sum(r['state'] == s for r in rows) for s in STATES}
		done = len(rows) - n['todo']
		out += [f'## {part}: {done} of {len(rows)} reviewed ({100 * done // max(1, len(rows))} %)', '',
			'| ' + ' | '.join(STATES) + ' |', '|---' * len(STATES) + '|',
			'| ' + ' | '.join(str(n[s]) for s in STATES) + ' |', '',
			'| File | Items | Reviewed | Missing |', '|---|---|---|---|']
		for f in dict.fromkeys(r['file'] for r in rows):
			mine = [r for r in rows if r['file'] == f]
			out.append(f'| {f} | {len(mine)} | {sum(r["state"] != "todo" for r in mine)} | '
			           f'{sum(r["state"] == "missing" for r in mine) or ""} |')
		out.append('')
		for state, title in (('missing', 'Missing'), ('different', 'Different on purpose')):
			hits = [r for r in rows if r['state'] == state]
			if hits:
				out += [f'### {title}', ''] + [f'- `{r["file"]}` {r["name"]}: {r["note"]}' for r in hits] + ['']
	(HERE / 'README.md').write_text('\n'.join(out))
	print('\n'.join(out[4:9]))


def main(args):
	cmd = args[0] if args else 'report'
	if cmd == 'scan':
		scan(args[1] if len(args) > 1 else 'ai')
	elif cmd == 'todo':
		for r in load(args[1] if len(args) > 1 else 'ai'):
			if r['state'] == 'todo' and (len(args) < 3 or args[2] in r['file']):
				print(r['file'], r['name'])
	elif cmd == 'show':
		for part in parts():
			for r in load(part):
				if r['file'] == args[1]:
					print(r['name'], r['state'], r['place'], r['note'], sep=' | ')
	elif cmd == 'set':
		print(set_state(*args[1:]))
	elif cmd == 'check':
		sys.exit(1 if check() else 0)
	else:
		report()


if __name__ == '__main__':
	main(sys.argv[1:])
