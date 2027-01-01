class_name SimForecast
extends RefCounted
## Looks ahead by playing copies of the running game without any further decision. The copies have dice of their own, so the forecast shows a
## range and never what will really be rolled.

const MONTHS := 9
const RUNS := 9    ## the lowest and highest of nine runs hold a tenth one 8 times in 10: (9 - 1) / (9 + 1)
const FIGURES := ["approval", "growth", "inflation", "unemployment", "balance", "stability"]


## The end of one possible future: {figure: value, attacked, fell}. Safe to run beside the game: it only reads the snapshot.
static func one(data: Dictionary, content: Dictionary, snapshot: Dictionary, n: int, months := MONTHS) -> Dictionary:
	var g := Sim.new(data, content)
	g.restore(snapshot)
	g.rng.seed = hash("%s %d %d" % [g.s["seed"], int(g.s["month"]), n])
	var before: int = g.at_war(g.s["player"]).size()
	for i in months:
		if g.s["over"].is_empty(): g.end_month()
	var out := {"attacked": g.at_war(g.s["player"]).size() > before, "fell": g.s["over"].get("kind", "election") != "election"}
	for m: String in FIGURES: out[m] = float(g.me()[m])
	return out


## {figure: [now, lowest, middle, highest], attacked: runs, fell: runs}
static func together(sim: Sim, runs: Array) -> Dictionary:
	var out := {"attacked": 0, "fell": 0, "runs": runs.size()}
	for r: Dictionary in runs:
		out["attacked"] += int(r["attacked"])
		out["fell"] += int(r["fell"])
	for m: String in FIGURES:
		var all: Array = runs.map(func(r: Dictionary) -> float: return r[m])
		all.sort()
		out[m] = [float(sim.me()[m]), all[0], (float(all[all.size() / 2]) + float(all[(all.size() - 1) / 2])) * 0.5, all[-1]]
	return out


static func run(sim: Sim, months := MONTHS, runs := RUNS) -> Dictionary:
	return together(sim, range(runs).map(func(n: int) -> Dictionary: return one(sim.data, sim.content, sim.snapshot(), n, months)))
