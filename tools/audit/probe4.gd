extends "res://tests/probe2.gd"
## The other 195 countries: what moves them, system by system. `moved` needs the instrumented copy (inst.py).
const KIND := {"World demand": "shared", "Oil prices": "shared", "Ordinary fluctuation": "noise", "Return to normal": "pull back", "Sanctions": "others", "Trade partners": "others", "War": "war", "Time in office": "own state"}

func moved(a: Array) -> void:
	var by := {}
	var acts := {}
	var busy := {}
	var nat := {}
	var turn := 0
	var deals := {}
	var g := game("NZL", int(a[0]), false)
	var rel: Dictionary = (g.s["rel"] as Dictionary).duplicate()
	var first := {}
	for id: String in g.s["c"]: first[id] = (g.s["c"][id] as Dictionary).duplicate()
	var links: Array = g.s["links"].keys()
	for t in 120:
		var was: Dictionary = SimMemory.mind(g)["gov"].duplicate()
		month(g)
		for id: String in SimMemory.mind(g)["gov"]:
			var x: Array = SimMemory.mind(g)["gov"][id]
			if was.get(id, [0, -1])[1] != x[1]:
				acts[x[0]] = int(acts.get(x[0], 0)) + 1
				busy[id] = int(busy.get(id, 0)) + 1
		for n: Dictionary in g.s["news"]:
			if "loses the election" in String(n["text"]) or "out." in String(n["text"]): turn += 1
	var all: Dictionary = SimEconomy.ALL
	for m: String in ["growth", "inflation", "unemployment", "balance", "approval", "stability", "integrity", "freedom", "milex"]:
		var sums := {}
		var tot := 0.0
		for id: String in all:
			for w: String in all[id].get(m, {}):
				var kind: String = "decision" if w.begins_with("decision:Government") else ("event or war" if w.begins_with("decision:") else KIND.get(w, "own state"))
				if kind == "pull back": continue
				sums[kind] = float(sums.get(kind, 0.0)) + float(all[id][m][w])
				tot += float(all[id][m][w])
		var line := []
		for k: String in sums: line.append("%s %d%%" % [k, roundi(100.0 * sums[k] / maxf(tot, 1e-9))])
		print("MOVED %s: total push %.1f points per country in ten years (%s)" % [m, tot / 195.0, ", ".join(line) if tot > 0.0 else "nothing"])
	print("DECIDED %d own policies by 195 governments in ten years: %s; governments that never act: %d" % [acts.values().reduce(func(x: int, y: int) -> int: return x + y, 0), acts, 195 - busy.size()])
	var d := 0
	var n := 0
	for k: String in rel:
		if k.contains("NZL"): continue
		n += 1
		if absf(float(g.s["rel"].get(k, 0.0)) - float(rel[k])) > 5.0: d += 1
	for k: String in g.s["links"]:
		if not k in links: deals[k.split(":")[0]] = int(deals.get(k.split(":")[0], 0)) + 1
	print("TIES relations between two other countries that changed by more than 5: %d of %d; new treaties, blocs or sanctions anywhere: %s; changes of government seen in the news: %d" % [d, n, deals, turn])

## Change one thing in one country for good. Which of its other figures answer, and does anyone else notice?
func touch(a: Array) -> void:
	var shocks := {"debt": 40.0, "stability": -25.0, "integrity": -25.0, "freedom": -30.0, "milex": 3.0, "inflation": 15.0, "unemployment": 8.0, "growth": -4.0}
	var see := ["growth", "inflation", "unemployment", "balance", "debt", "approval", "stability", "integrity", "freedom", "milex", "pop"]
	var i := 0
	for m: String in shocks:
		i += 1
		if i % 4 != int(a[0]): continue
		var sum := {}
		var near := 0.0
		for id: String in ["POL", "BRA", "KEN", "VNM"]:
			var g := game("NZL", 8)
			var h := game("NZL", 8)
			for who: String in ["c", "b"]:
				if h.s[who][id].has(m): h.s[who][id][m] = float(h.s[who][id][m]) + float(shocks[m])
			for t in 60:
				h.rng.state = g.rng.state
				month(g)
				month(h)
			for f: String in see: sum[f] = float(sum.get(f, 0.0)) + (float(h.s["c"][id][f]) - float(g.s["c"][id][f])) / 4.0
			for o: String in g.data[id]["neighbors"]:
				for f: String in ["growth", "stability", "milex", "freedom"]: near = maxf(near, absf(float(h.s["c"][o][f]) - float(g.s["c"][o][f])))
		print("TOUCH %s %+.0f, five years on: %s | largest change in any neighbour %.2f" % [m, shocks[m], ", ".join(see.map(func(f: String) -> String: return "%s %+.1f" % [f, sum[f]])), near])
