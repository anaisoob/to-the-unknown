#!/usr/bin/env python3
"""The translations: the fork's po/uh/<lang>.po and the port's own lang/<lang>.po (texts only the
port has; they win over the fork's) -> gen/lang/<lang>.json {msgid: msgstr, or [forms] for a
plural}. Untranslated and fuzzy entries are left out (the English text stays). The port reads
them with scripts/lang.gd. Languages: LANGS.

    python3 tools/convert_lang.py UH_CHECKOUT
"""
import json
import re
import sys
from pathlib import Path

LANGS = ('de',)  # English is the source language


def _unescape(s):
	out = []
	i = 0
	while i < len(s):
		c = s[i]
		if c == '\\' and i + 1 < len(s):
			n = s[i + 1]
			out.append({'n': '\n', 't': '\t', '"': '"', '\\': '\\'}.get(n, '\\' + n))
			i += 2
		else:
			out.append(c)
			i += 1
	return ''.join(out)


def read_po(path):
	"""[{msgid, msgid_plural?, msgstr | msgstr[n], fuzzy}] of a gettext .po file."""
	entries = []
	e = {}
	key = None
	for line in path.read_text(encoding='utf-8').splitlines() + ['']:
		line = line.strip()
		if not line:
			if 'msgid' in e:
				entries.append(e)
			e = {}
			key = None
			continue
		if line.startswith('#,') and 'fuzzy' in line:
			e['fuzzy'] = True
			continue
		if line.startswith('#'):
			continue
		m = re.match(r'(msgid_plural|msgid|msgstr(?:\[\d+\])?|msgctxt) "(.*)"$', line)
		if m:
			key = m.group(1)
			e[key] = _unescape(m.group(2))
			continue
		m = re.match(r'"(.*)"$', line)
		if m and key:
			e[key] += _unescape(m.group(1))
	return entries


def catalog(path):
	out = {}
	for e in read_po(path):
		if e.get('fuzzy') or not e['msgid'] or 'msgctxt' in e:
			continue
		if 'msgid_plural' in e:
			forms = [e[k] for k in sorted(k for k in e if k.startswith('msgstr['))]
			if forms and all(forms):
				out[e['msgid']] = forms
		elif e.get('msgstr'):
			out[e['msgid']] = e['msgstr']
	return out


def write_translations(uh, out, here):
	ldir = out / 'lang'
	ldir.mkdir(parents=True, exist_ok=True)
	(ldir / 'count.txt').unlink(missing_ok=True)
	stats = {}
	for lang in LANGS:
		data = {}
		fork = uh / 'po/uh' / f'{lang}.po'
		if fork.exists():
			data.update(catalog(fork))
		own = here / 'lang' / f'{lang}.po'
		if own.exists():
			data.update(catalog(own))
		(ldir / f'{lang}.json').write_text(json.dumps(data, ensure_ascii=False, sort_keys=True))
		# the share of the fork's texts translated (content/lang/stats.json, get_language_translation_stats)
		ids = [e['msgid'] for e in read_po(fork) if e['msgid'] and 'msgctxt' not in e] if fork.exists() else []
		stats[lang] = round(100 * sum(1 for i in ids if i in data) / len(ids)) if ids else 0
		print(f'lang {lang}: {len(data)} texts, {stats[lang]} %')
	(ldir / 'stats.json').write_text(json.dumps(stats))


if __name__ == '__main__':
	here = Path(__file__).resolve().parent.parent
	write_translations(Path(sys.argv[1]).resolve(), here / 'gen', here)
