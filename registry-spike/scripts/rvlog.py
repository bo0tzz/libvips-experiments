import json, sys
want = set(sys.argv[2].split(','))
for l in open(sys.argv[1]):
    try: j = json.loads(l)
    except Exception: continue
    if j.get('msg') in want:
        print(json.dumps(j, indent=1)[:6000])
