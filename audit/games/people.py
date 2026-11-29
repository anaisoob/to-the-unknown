import json,collections,glob,sys
S=sys.argv[1].rstrip('/')+'/'
for f in sorted(glob.glob(S+'*.json')):
    d=json.load(open(f));k=collections.Counter(o['kind'] for o in d['objects']);t=collections.Counter()
    for o in d['objects']:
        if o['kind']=='tent': t[o['sim'].get('level',0)]+=int(o['sim'].get('inhabitants',0))
    print(f.split('/')[-1][:-5].ljust(20),sum(t.values()),dict(sorted(t.items())),'storage',k['storagetent'],'frig',sum(1 for s in d['sim']['ships'] if s.get('unit')=='FRIGATE'),'gold',[p['gold'] for p in d['sim']['players'][1:]])
