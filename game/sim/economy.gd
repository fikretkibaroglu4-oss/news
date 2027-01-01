class_name SimEconomy
extends RefCounted
## The monthly country model. Every metric moves toward a base plus named parts, so each change has exact causes.
## Static functions over a Sim: the state stays in one place, `sim.s`.

## What pushes each metric, in the order `step` works the numbers out.
const PARTS := {
	"growth": ["World demand", "Oil prices", "Instability", "High inflation", "Debt burden", "Costly borrowing", "Sanctions", "Trade partners", "War", "Budget decisions", "Ordinary fluctuation"],
	"inflation": ["Oil prices", "Overheating economy", "Loose budget", "Sanctions", "War", "Ordinary fluctuation"],
	"unemployment": ["Economic growth", "War"],
	"balance": ["Tax revenue from growth", "Interest on debt", "Oil prices", "Military spending", "War", "Ordinary fluctuation"],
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
	# What lenders ask beyond the usual rate is paid by firms and families too. Voters worry about a deficit well beyond the usual one.
	var risk := SimBudget.risk(sim, id)
	var planned := planned_balance(sim, id)
	var fresh := planned - float(c.get("stance", 0.0))   # decisions the economy has not got used to yet
	c["stance"] = float(c.get("stance", 0.0)) + 0.09 * fresh
	var excess := clampf(float(b["balance"]) - 3.0 - float(c["balance"]), 0.0, 20.0)
	var energy := float(d["energy_exports"])   # + exporter, - importer, as a share of GDP
	if not sim.calm: _luck(sim, id, c)
	var parts := {
		"growth": [
			float(w["demand"]) * open * 1.1, float(w["oil"]) * clampf(energy * 0.12, -0.6, 2.5),
			-0.07 * maxf(0.0, 35.0 - float(c["stability"])), -minf(4.0, hot * 0.06),
			-minf(3.0, 0.03 * maxf(0.0, float(c["debt"]) - float(b["debt"]) - 15.0)), -minf(5.0, 0.28 * maxf(0.0, risk - 0.5)),
			-sanction, float(still[2]) * open, -3.0 * war_weight, clampf(-fresh * multiplier(sim, id), -6.0, 6.0), float(c.get("luck", 0.0))],
		"inflation": [
			float(w["oil"]) * 0.9, clampf(gap * 0.25, -2.0, 4.0),
			clampf((float(b["balance"]) - float(c["balance"])) * 0.3, -1.5, 8.0),
			sanction * 1.2, 3.0 * war_weight, float(c.get("stir", 0.0))],
		"unemployment": [clampf(-gap * 0.45, -4.0, 9.0), 1.0 * war_weight],
		"balance": [
			clampf(gap * 0.4, -6.0, 4.0), -SimBudget.dearer(c, b),
			float(w["oil"]) * clampf(energy * 0.1, -0.3, 2.5), float(b["milex"]) - float(c["milex"]), -2.0 * war_weight, float(c.get("luck", 0.0)) * 0.2],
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
	settle(sim, id, start, parts)
	SimBudget.step(sim, id)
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


## How much a change in the budget moves demand. More where people are out of work, less where trade carries it abroad, where the state is
## weak or deep in debt. Sizes: Ilzetzki, Mendoza and Végh (2013); Batini and others, International Monetary Fund (2014).
static func multiplier(sim: Sim, id: String) -> float:
	var c: Dictionary = sim.s["c"][id]
	var slack := clampf((float(c["unemployment"]) - float(sim.s["b"][id]["unemployment"])) * 0.06 + (float(sim.s["b"][id]["growth"]) - float(c["growth"])) * 0.04, -0.25, 0.5)
	return clampf(0.35 + 0.004 * SimImpact.capacity(sim, id) + slack - 0.25 * clampf(float(sim.data[id]["openness"]) / 100.0, 0.0, 1.2) - 0.1 * clampf((float(c["debt"]) - 90.0) / 60.0, 0.0, 1.5), 0.1, 1.3)


## What the decisions in force do to the budget, as a share of GDP.
static func planned_balance(sim: Sim, id: String) -> float:
	if not sim.mods_by.has(id): return 0.0
	var v := 0.0
	for mod: Dictionary in (sim.mods_by[id] as Dictionary).get("balance", NONE): v += float(mod["v"])
	v *= diminish(sim, id, "balance", v)
	for mod: Dictionary in (sim.mods_by[id] as Dictionary).get("milex", NONE): v -= float(mod["v"])
	return v


## What does not spring back. A shock that nothing keeps up is forgotten only in part, and long good or bad times become the new usual:
## people who are long out of work lose their skills (Blanchard and Summers, 1986), institutions wear out or take root.
## figure: [share of a shock that stays each month, share of lasting conditions, pull back to where the country came from]
const HABIT := {"stability": [0.05, 0.010, 0.006], "integrity": [0.05, 0.010, 0.004], "freedom": [0.05, 0.010, 0.004], "unemployment": [0.03, 0.010, 0.012], "growth": [0.02, 0.006, 0.014], "inflation": [0.03, 0.006, 0.02], "balance": [0.0, 0.0, 0.015]}


## Where a figure tends to in the long run. Mostly where the country came from; but no country keeps prices rising by a hundred percent, or a
## deficit of thirty, for ten years (tests/ranges.json), so extremes are drawn back toward what has been seen to last.
static func usual(riches: float, m: String, v: float) -> float:
	match m:
		"growth": return clampf(v * 0.7 + 0.3 * (1.3 + 3.2 * (1.0 - riches)), -1.0, 8.0)
		"inflation": return (10.0 + (v - 10.0) * 0.2 if v > 10.0 else maxf(v, 1.0 + 0.4 * v))
		"unemployment": return 25.0 + (v - 25.0) * 0.4 if v > 25.0 else v
		"balance": return -6.0 + (v + 6.0) * 0.3 if v < -6.0 else (6.0 + (v - 6.0) * 0.5 if v > 6.0 else v)
	return v


## Good and bad years that no decision explains. They last for months, and are larger in poor countries and in those that live from oil.
static func _luck(sim: Sim, id: String, c: Dictionary) -> void:
	c["luck"] = float(c.get("luck", 0.0)) * 0.93 + sim.rng.randfn(0.0, home(sim, id)["wild"])
	c["stir"] = float(c.get("stir", 0.0)) * 0.92 + sim.rng.randfn(0.0, 0.22 + 0.025 * clampf(float(c["inflation"]), 0.0, 40.0))


## {"riches", "wild", and the long-run level of every figure in HABIT}. It follows from where the country began, so it is worked out once.
static func home(sim: Sim, id: String) -> Dictionary:
	if sim.homes.has(id): return sim.homes[id]
	var first: Dictionary = sim.data[id]["start"]
	var riches := SimImpact.riches(float(first["gdp"]) * 1000.0 / maxf(0.001, float(first["pop"])))
	var out := {"riches": riches, "wild": 0.32 + 0.24 * (1.0 - riches) + 0.01 * minf(15.0, absf(float(sim.data[id]["energy_exports"])))}
	for m: String in HABIT: out[m] = usual(riches, m, float(first.get("trend", first["growth"])) if m == "growth" else float(first[m]))
	sim.homes[id] = out
	return out


static func settle(sim: Sim, id: String, was: Dictionary, parts: Dictionary) -> void:
	var b: Dictionary = sim.s["b"][id]
	var to := home(sim, id)
	var mods: Dictionary = sim.mods_by.get(id, {})
	var trust := lerpf(1.6, 0.4, SimImpact.capacity(sim, id) / 100.0)   # people trust a strong central bank to bring prices down again
	for m: String in HABIT:
		var h: Array = HABIT[m]
		var now := float(b[m])
		var back: float = (float(to[m]) - now) * h[2]
		if m == "balance":   # follows decisions and the state of the economy, and is never settled by habit
			b[m] = now + back
			continue
		var push := 0.0
		var list: Array = parts[m]
		for i in list.size() - int(m == "growth" or m == "inflation"): push += float(list[i])   # without ordinary ups and downs: they teach nobody anything
		var held := 0.0
		if mods.has(m):
			for mod: Dictionary in mods[m]: held += float(mod["v"])
			held *= diminish(sim, id, m, held)
		var loose := 1.0
		if m == "inflation":
			loose = trust
			if now > 15.0 or now < 0.0: back *= 1.6
		var spec: Array = Sim.METRICS[m]
		b[m] = clampf(now + ((float(was[m]) - now - push - held) * float(h[0]) + push * float(h[1])) * loose + back, spec[1], spec[2])


## The growth of one month that makes `percent` in a year.
static func monthly(percent: float) -> float:
	return pow(1.0 + percent / 100.0, 1.0 / 12.0) - 1.0


## Real growth and inflation together, in percent a year.
static func nominal(growth: float, inflation: float) -> float:
	return ((1.0 + growth / 100.0) * (1.0 + clampf(inflation, -5.0, 12.0) / 100.0) - 1.0) * 100.0


## What moves the debt beside the deficit in a usual month (grants, asset sales): the gap between the published deficit and debt path, held constant.
static func beside(b: Dictionary) -> float:
	var usual := 1.0 + monthly(nominal(float(b["growth"]), float(b["inflation"])))
	var most := maxf(0.15, (absf(float(b["balance"])) - 8.0) / 12.0)   # those who run very large deficits or surpluses draw on a fund, or fill one
	return clampf(float(b["debt"]) * (1.0 - 1.0 / usual) + float(b["balance"]) / 12.0 / usual, -most, most)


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
	return SimBudget.dearer(c, b)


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


## The balance, as a share of GDP, below which lenders ask more than the state can pay. Nothing stops a budget from going there; the price does.
static func lending_limit(sim: Sim, id: String) -> float:
	return SimBudget.edge(sim, id)


## Where the budget is heading once everything already decided has taken hold.
static func heading(sim: Sim, id: String) -> float:
	var v := 0.0
	var arms := 0.0
	for mod: Dictionary in sim.s["mods"]:
		if mod["c"] == id:
			if mod["m"] == "balance": v += float(mod["v"])
			elif mod["m"] == "milex": arms += float(mod["v"])
	return float(sim.s["b"][id]["balance"]) + v * diminish(sim, id, "balance", v) - arms


## While a rescue runs, new spending has to be paid for first. Otherwise a state may borrow, at the price lenders ask.
static func unaffordable(sim: Sim, id: String, effects: Array) -> bool:
	if not sim.s["flags"].has("rescue"): return false
	var cost := 0.0
	for e: Dictionary in effects:
		if e.get("to", "") != "other" and e.has("shift"):
			cost += float(e["shift"]) if e.get("m") == "balance" else (-float(e["shift"]) if e.get("m") == "milex" else 0.0)
	return cost < -0.05 and minf(heading(sim, id), float(sim.s["c"][id]["balance"])) + cost < minf(-3.0, float(sim.s["b"][id]["balance"]))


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
