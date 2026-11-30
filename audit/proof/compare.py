"""compare.py PORT.json FORK.json: what the port and the fork worked out, side by side."""
import json
import sys

port, fork = (json.load(open(f)) for f in sys.argv[1:3])
bad = same = 0


def near(a, b):
	if isinstance(a, (int, float)) and isinstance(b, (int, float)):
		return abs(a - b) <= 1e-6 * max(1.0, abs(a), abs(b))
	if isinstance(a, list) and isinstance(b, list):
		return len(a) == len(b) and all(near(x, y) for x, y in zip(a, b))
	if isinstance(a, dict) and isinstance(b, dict):
		return a.keys() == b.keys() and all(near(a[k], b[k]) for k in a)
	return a == b


def show(x):
	t = json.dumps(x)
	return t if len(t) < 160 else t[:160] + '...'


def diff(path, a, b):
	global bad, same
	if near(a, b):
		same += 1
		return
	if isinstance(a, dict) and isinstance(b, dict):
		for k in sorted(a.keys() | b.keys()):
			diff(path + '/' + k, a.get(k), b.get(k))
		return
	bad += 1
	if isinstance(a, list) and isinstance(b, list) and a and b and isinstance(a[0], list):
		keyed = len(a[0]) - 1 if len(a[0]) > 2 else len(a[0])
		ka = {json.dumps(x[:keyed]): x for x in a}
		kb = {json.dumps(x[:keyed]): x for x in b}
		only_a, only_b = [ka[k] for k in ka if k not in kb], [kb[k] for k in kb if k not in ka]
		other = [(ka[k], kb[k]) for k in ka if k in kb and not near(ka[k], kb[k])]
		print('  DIFF %s: port %d fork %d, only port %d %s, only fork %d %s, other value %d %s' % (path, len(a), len(b),
			len(only_a), show(only_a[:3]), len(only_b), show(only_b[:3]), len(other), show(other[:2])))
	else:
		print('  DIFF %s: port %s fork %s' % (path, show(a), show(b)))


for i, (a, b) in enumerate(zip(port['ais'], fork['ais'])):
	diff('ai%d/islands' % i, {k: v for k, v in a['islands'].items() if k in b['islands']}, b['islands'])
	for j, (s, t) in enumerate(zip(a['settlements'], b['settlements'])):
		diff('ai%d/st%d' % (i, j), s, t)
print('%s: %d same, %d different' % (sys.argv[1].split('/')[-1], same, bad))
