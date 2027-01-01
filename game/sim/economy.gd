class_name SimEconomy
extends RefCounted
## The monthly country model. Every metric moves toward a base plus named parts, so each change has exact causes.
## Static functions over a Sim: the state stays in one place, `sim.s`.

## What pushes each metric, in the order `step` works the numbers out.
const PARTS := {
	"growth": ["World demand", "Oil prices", "Instability", "High inflation", "Debt burden", "Costly borrowing", "Sanctions", "Trade partners", "War", "Ordinary fluctuation"],
	"inflation": ["Oil prices", "Overheating economy", "Loose budget", "Sanctions", "War"],
	"unemployment": ["Economic growth", "War"],
	"balance": ["Tax revenue from growth", "Interest on debt", "Oil prices", "Military spending", "War"],
	"approval": ["Economic growth", "Cost of living", "Jobs", "Time in office", "Large deficit", "War", "Opposition campaign"],
	"stability": ["Public mood", "Cost of living", "Jobs", "War", "Opposition campaign"],
	"integrity": [],
	"freedom": [],
	"milex": ["War"],
}
const NONE: Array = []


static func step(sim: Sim, id: String) -> void:
	var c: Dictionary = sim.s["c"][id]
	var b: Dictionary = sim.s["b"][id]
	var d: Dictionary = sim.data[id]
	var w: Dictionary = sim.s["world"]
	var still: Array = sim.still.get(id, []) if sim.calm else []   # what does not change while the copy thinks ahead
	if still.is_empty():
		still = [SimWorld.war_weight(sim, id), sanction_load(sim, id), partners(sim, id)]
		if sim.calm: sim.still[id] = still
	var open := clampf(float(d["openness"]) / 100.0, 0.1, 1.5)
	var gap := float(c["growth"]) - float(b["growth"])
	var hot := maxf(0.0, float(c["inflation"]) - maxf(4.0, float(b["inflation"])))
	# The starting figures of a country already at war include that war. Only the change since then counts, so peace brings relief.
	var fighting := not sim.at_war(id).is_empty()
	var war_weight := float(still[0]) - float(b.get("war", 0.0))
	var weariness := (4.0 - 0.9 * minf(20.0, SimWorld.war_months(sim, id) if b.get("war", 0.0) == 0.0 else float(sim.s["month"]) * 0.35 + 5.0)) if fighting else (5.0 if b.get("war", 0.0) > 0.0 else 0.0)
	var sanction := maxf(-1.5, float(still[1]) - float(sim.s["b"][id].get("sanctions", 0.0)))   # lifting old ones helps
	# A deficit well beyond the usual one raises interest rates for everyone and worries voters.
	var excess := clampf(float(b["balance"]) - 3.0 - float(c["balance"]), 0.0, 20.0)
	var energy := float(d["energy_exports"])   # + exporter, - importer, as a share of GDP
	var parts := {
		"growth": [
			float(w["demand"]) * open * 1.1, float(w["oil"]) * clampf(energy * 0.12, -0.6, 2.5),
			-0.07 * maxf(0.0, 35.0 - float(c["stability"])), -minf(4.0, hot * 0.06),
			-minf(3.0, 0.03 * maxf(0.0, float(c["debt"]) - float(b["debt"]) - 15.0)), -0.3 * excess,
			-sanction, float(still[2]) * open, -3.0 * war_weight, 0.0 if sim.calm else sim.rng.randfn(0.0, 0.5) * (1.0 + open)],
		"inflation": [
			float(w["oil"]) * 0.9, clampf(gap * 0.25, -2.0, 4.0),
			clampf((float(b["balance"]) - float(c["balance"])) * 0.3, -1.5, 8.0),
			sanction * 1.2, 3.0 * war_weight],
		"unemployment": [clampf(-gap * 0.45, -4.0, 9.0), 1.0 * war_weight],
		"balance": [
			clampf(gap * 0.4, -6.0, 4.0), -dearer(c, b),
			float(w["oil"]) * clampf(energy * 0.1, -0.3, 2.5), float(b["milex"]) - float(c["milex"]), -2.0 * war_weight],
		"approval": [
			clampf(gap * 1.7, -14.0, 9.0), -minf(22.0, hot * 1.1),
			clampf((float(b["unemployment"]) - float(c["unemployment"])) * 1.6, -14.0, 7.0),
			-minf(9.0, float(sim.s["office"]) * 0.16) if id == sim.s["player"] else 0.0,
			-0.7 * excess,
			weariness, SimRival.drag(sim) if id == sim.s["player"] else 0.0],
		"stability": [
			(float(c["approval"]) - float(b["approval"])) * 0.35, -minf(14.0, hot * 0.4),
			minf(0.0, (float(b["unemployment"]) - float(c["unemployment"])) * 0.7), -9.0 * war_weight, SimRival.plot(sim) if id == sim.s["player"] else 0.0],
		"integrity": [], "freedom": [], "milex": [1.5 * war_weight],
	}
	var start := c.duplicate()
	for m: String in Sim.METRICS:
		move(sim, id, c, b, m, parts[m])
	var real := monthly(float(c["growth"]))
	var old_gdp := float(c["gdp"])
	c["gdp"] = maxf(0.001, old_gdp * (1.0 + real))
	SimEffects.book(sim, id, "gdp", float(c["gdp"]) - old_gdp, "Economic growth")
	# Debt as a share of GDP: this month's deficit adds to it, and a larger economy divides it. Inflation counts only up to 12 percent, because
	# beyond that lenders ask for more.
	var wider := 1.0 + monthly(nominal(float(start["growth"]), float(start["inflation"])))
	var borrow := -float(c["balance"]) / 12.0
	var old_debt := float(c["debt"])
	c["debt"] = clampf((old_debt + borrow) / wider + beside(b), 0.0, 600.0)
	SimEffects.book(sim, id, "debt", borrow, "Budget deficit" if borrow > 0.0 else "Budget surplus")
	SimEffects.book(sim, id, "debt", float(c["debt"]) - old_debt - borrow, "Growth and inflation")
	c["pop"] = float(c["pop"]) * (1.0 + monthly(float(d["pop_growth"])))


## The growth of one month that makes `percent` in a year.
static func monthly(percent: float) -> float:
	return pow(1.0 + percent / 100.0, 1.0 / 12.0) - 1.0


## Real growth and inflation together, in percent a year.
static func nominal(growth: float, inflation: float) -> float:
	return ((1.0 + growth / 100.0) * (1.0 + clampf(inflation, -5.0, 12.0) / 100.0) - 1.0) * 100.0


## What moves the debt beside the deficit in a usual month (grants, asset sales): the gap between the published deficit and debt path, held constant.
static func beside(b: Dictionary) -> float:
	var usual := 1.0 + monthly(nominal(float(b["growth"]), float(b["inflation"])))
	return clampf(float(b["debt"]) * (1.0 - 1.0 / usual) + float(b["balance"]) / 12.0 / usual, -0.15, 0.15)


## The budget balance at which the debt neither rises nor falls as a share of GDP. The formula for the debt, solved for the balance.
static func steady_balance(c: Dictionary, b: Dictionary) -> float:
	var wider := 1.0 + monthly(nominal(float(c["growth"]), float(c["inflation"])))
	return -12.0 * ((float(c["debt"]) - beside(b)) * wider - float(c["debt"]))


## The debt after some months in which nothing else changes.
static func debt_in(c: Dictionary, b: Dictionary, months: int) -> float:
	var wider := 1.0 + monthly(nominal(float(c["growth"]), float(c["inflation"])))
	var v := float(c["debt"])
	for i in months: v = clampf((v - float(c["balance"]) / 12.0) / wider + beside(b), 0.0, 600.0)
	return v


## How much more interest the debt costs than at the start, as a share of GDP.
static func dearer(c: Dictionary, b: Dictionary) -> float:
	return clampf((float(c["debt"]) - float(b["debt"])) * 0.03, -2.0, 5.0)


## Moves metric m toward base + parts + modifiers; books each part's exact share of the change.
static func move(sim: Sim, id: String, c: Dictionary, b: Dictionary, m: String, parts: Array) -> void:
	var spec: Array = Sim.METRICS[m]
	var rate: float = spec[0]
	var old := float(c[m])
	var total := float(b[m]) - old
	for p: float in parts:
		total += p
	var mods: Array = sim.mods_by[id].get(m, NONE) if sim.mods_by.has(id) else NONE
	var fade := 1.0
	if not mods.is_empty():
		var sum := 0.0
		for mod: Dictionary in mods:
			sum += float(mod["v"])
		fade = diminish(sim, id, m, sum)
		for mod: Dictionary in mods:
			total += float(mod["v"]) * fade
	var raw := rate * total
	c[m] = clampf(old + raw, spec[1], spec[2])
	if id != sim.s["player"] or sim.calm:
		return   # only the player's country is explained, so only it pays for the bookkeeping
	var k := rate * ((float(c[m]) - old) / raw if absf(raw) > 1e-9 else 0.0)
	SimEffects.book(sim, id, m, (float(b[m]) - old) * k, "Return to normal")
	for i in parts.size():
		SimEffects.book(sim, id, m, float(parts[i]) * k, PARTS[m][i])
	for mod: Dictionary in mods:
		SimEffects.book(sim, id, m, float(mod["v"]) * fade * k, mod["cause"])


## Measures add up to less and less: one good reform helps, ten do not help ten times as much. Losses are not softened.
## Richer economies have less room to catch up.
static func diminish(sim: Sim, id: String, m: String, sum: float) -> float:
	var cap := INF
	match m:
		"growth": cap = lerpf(2.0, 0.9, smoothstep(3000.0, 45000.0, sim.value("income", id))) if sum > 0.0 else INF
		"unemployment": cap = maxf(1.0, float(sim.s["b"][id]["unemployment"]) * 0.35) if sum < 0.0 else INF
		"approval": cap = 14.0 if sum > 0.0 else INF
		"stability", "integrity", "freedom": cap = 24.0 if sum > 0.0 else INF
		"balance": cap = 6.0 if sum > 0.0 else INF
	var k := absf(sum) / cap
	return tanh(k) / k if k > 0.001 else 1.0


## The balance, as a share of GDP, below which nobody lends. Rich countries get more room; those that start with a large deficit keep a little above it.
static func lending_limit(sim: Sim, id: String) -> float:
	return minf(-lerpf(7.0, 11.0, smoothstep(3000.0, 45000.0, sim.value("income", id))), float(sim.s["b"][id]["balance"]) - 3.5)


## Where the budget is heading once everything already decided has taken hold.
static func heading(sim: Sim, id: String) -> float:
	var v := 0.0
	var arms := 0.0
	for mod: Dictionary in sim.s["mods"]:
		if mod["c"] == id:
			if mod["m"] == "balance": v += float(mod["v"])
			elif mod["m"] == "milex": arms += float(mod["v"])
	return float(sim.s["b"][id]["balance"]) + v * diminish(sim, id, "balance", v) - arms


static func unaffordable(sim: Sim, id: String, effects: Array) -> bool:
	var cost := 0.0
	for e: Dictionary in effects:
		if e.get("to", "") != "other" and e.has("shift"):
			cost += float(e["shift"]) if e.get("m") == "balance" else (-float(e["shift"]) if e.get("m") == "milex" else 0.0)
	return cost < -0.05 and minf(heading(sim, id), float(sim.s["c"][id]["balance"])) + cost < lending_limit(sim, id)


## A slump in the countries that buy your goods is felt at home, in proportion to what they buy.
static func partners(sim: Sim, id: String) -> float:
	var pull := 0.0
	for p: Array in sim.data[id].get("buyers", []):
		pull += float(p[1]) / 100.0 * clampf(float(sim.s["c"][p[0]]["growth"]) - float(sim.s["b"][p[0]]["growth"]), -12.0, 6.0)
	return clampf(pull * 0.5, -2.5, 1.0)


## Growth points lost to sanctions, by the combined size of the countries imposing them.
static func sanction_load(sim: Sim, id: String) -> float:
	var load_sum := 0.0
	var mine := float(sim.s["c"][id]["gdp"])
	for k: String in sim.s["links"]:
		if not k.begins_with("sanction:") or not (id in k):
			continue
		var pair := k.trim_prefix("sanction:").split("|")
		var foe := pair[0] if pair[1] == id else pair[1]
		var hit := sqrt(float(sim.s["c"][foe]["gdp"]) / maxf(0.01, mine)) * 0.45 * clampf(0.6 + sim.trade_share(id, foe) * 0.05, 0.6, 2.2)   # it hurts more where there was more trade
		load_sum += minf(2.0, hit) if sim.s["links"][k]["by"] == foe else minf(0.8, hit * 0.35)
	return minf(load_sum, 5.0)
