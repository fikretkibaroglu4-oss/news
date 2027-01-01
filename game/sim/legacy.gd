class_name SimLegacy
extends RefCounted
## What a government is remembered for. Points come from things done, and from how the country stands against the day it took over.
## Static functions over a Sim: the state stays in one place, `sim.s`. `s.legacy` is {entries: [[text, points, month], ...], from: figures at the start}.

const UNIT := {"growth": 1.0, "inflation": 2.5, "unemployment": 1.5, "debt": 10.0, "stability": 8.0, "integrity": 8.0, "freedom": 8.0}
const RANKS := [[70, "An era of its own"], [45, "A transforming government"], [28, "A government of substance"], [14, "A steady hand"], [3, "A caretaker"], [-999, "A government of little effect"]]


static func setup(sim: Sim) -> void:
	sim.s["legacy"] = {"entries": [], "from": sim.me().duplicate()}


static func award(sim: Sim, text: String, points: int) -> void:
	if points != 0 and sim.s.has("legacy"):
		sim.s["legacy"]["entries"].append([text, points, int(sim.s["month"])])


## Figures against the start: [[metric, points], ...], at most six points either way for each.
static func figures(sim: Sim) -> Array:
	var out := []
	var from: Dictionary = sim.s["legacy"]["from"]
	for m: String in UNIT:
		var p := roundi(clampf((float(sim.me()[m]) - float(from[m])) * float(Sim.BETTER[m]) / float(UNIT[m]) * 2.0, -6.0, 6.0))
		if p != 0: out.append([m, p])
	return out


static func total(sim: Sim) -> int:
	var n := 0
	for e: Array in sim.s["legacy"]["entries"]: n += int(e[1])
	for f: Array in figures(sim): n += int(f[1])
	return n


static func rank(points: int) -> String:
	for r: Array in RANKS:
		if points >= int(r[0]): return r[1]
	return RANKS[-1][1]


## Closes the book on one government, before the next begins.
static func close(sim: Sim) -> void:
	sim.s["past"].append({"months": int(sim.s["office"]), "points": total(sim), "kind": sim.s["over"].get("kind", ""), "until": int(sim.s["month"])})
