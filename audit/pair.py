#!/usr/bin/env python3
"""The fork's function beside the port's for every unconfirmed row of a file: pair.py FILE [NAME] [--all] [--todo]."""
import ast
import re
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
sys.dont_write_bytecode = True
import audit as A

PORT = Path(__file__).parent.parent / 'scripts'
FORK = Path(__file__).resolve().parents[3] / 'horizons'


def fork_functions(path):
	src = path.read_text()
	lines = src.split('\n')
	out = {}

	def walk(node, prefix):
		for n in ast.iter_child_nodes(node):
			if isinstance(n, (ast.FunctionDef, ast.ClassDef)):
				name = prefix + n.name
				if isinstance(n, ast.ClassDef):
					walk(n, name + '.')
				else:
					body = n.body
					doc = isinstance(body[0], ast.Expr) and isinstance(getattr(body[0], 'value', None), ast.Constant)
					skip = range(body[0].lineno, body[0].end_lineno + 1) if doc else ()
					out[name] = [l for i, l in enumerate(lines[n.lineno - 1:n.end_lineno], n.lineno)
						if i not in skip and l.strip() and not l.strip().startswith('#')]
	tree = ast.parse(src)
	walk(tree, '')

	def constants(node, name):  # what stands beside the functions: assignments
		out[name] = [l for n in node.body if not isinstance(n, (ast.FunctionDef, ast.ClassDef, ast.Import, ast.ImportFrom))
			and not (isinstance(n, ast.Expr) and isinstance(n.value, ast.Constant))
			for l in lines[n.lineno - 1:n.end_lineno]]
		for n in node.body:
			if isinstance(n, ast.ClassDef):
				constants(n, (name[:-len('(constants)')] + n.name + '.(constants)'))
	constants(tree, '(constants)')
	return out


def port_function(place):
	f, _, name = place.partition(':')
	src = (PORT / f).read_text().split('\n')
	if not name:
		return []
	for i, l in enumerate(src):
		if re.match(r'(static )?(func|const|var) %s\b' % re.escape(name), l):
			out = [l]
			for m in src[i + 1:]:
				if m and not m[0].isspace() and not m.startswith((')', ']', '}')):
					break
				if m.strip():
					out.append(m)
			return out
	return []


def main():
	shown = set()
	for part in A.parts():
		for r in A.load(part):
			names = [x for x in sys.argv[2:] if not x.startswith('--')]
			if r['file'] != sys.argv[1] or ('--all' not in sys.argv and 'not yet confirmed' not in r['note'] and not ('--todo' in sys.argv and r['state'] == 'todo')) or (names and r['name'] not in names):
				continue
			funcs = fork_functions(FORK / r['file'])
			print('=====', r['name'], '|', r['state'], '|', r['place'], '|', r['note'].partition('draft: ')[2])
			print('\n'.join(funcs.get(r['name'], [])))
			for p in [x for x in r['place'].split(',') if x]:
				print('--- port', p, '(above)' if p in shown else '')
				if p not in shown:
					print('\n'.join(port_function(p.strip())[:75]))
				shown.add(p)


main()
