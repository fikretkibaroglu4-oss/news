"""Scratch only: lets a clean copy book the cause of every change for every country. python3 inst.py GAME_DIR"""
import sys,re
p=sys.argv[1]+'/sim/economy.gd'; s=open(p).read()
if 'static var ALL' not in s:
    s=s.replace('extends RefCounted\n','extends RefCounted\nstatic var ALL := {}\n',1)
    a="	if id != sim.s[\"player\"] or sim.calm:\n		return   #"
    assert a in s
    s=s.replace(a,'''	if not sim.calm and id != sim.s["player"]:
		var q := rate * ((float(c[m]) - old) / raw if absf(raw) > 1e-9 else 0.0)
		var all: Dictionary = (ALL.get_or_add(id, {}) as Dictionary).get_or_add(m, {})
		all["Return to normal"] = float(all.get("Return to normal", 0.0)) + absf((float(b[m]) - old) * q)
		for i in parts.size(): all[PARTS[m][i]] = float(all.get(PARTS[m][i], 0.0)) + absf(float(parts[i]) * q)
		for mod: Dictionary in mods: all["decision:" + String(mod["cause"])] = float(all.get("decision:" + String(mod["cause"]), 0.0)) + absf(float(mod["v"]) * fade * q)
'''+a)
    open(p,'w').write(s)
