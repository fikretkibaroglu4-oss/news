class_name SimBudget
extends RefCounted
## The state's money: what comes in, what goes out, what the debt costs, and what lenders ask for new loans. Shares of GDP inside,
## money on the page. There is no wall at which lending ends: lenders ask for more as the deficit and the debt grow, until nobody
## can pay what they ask.
## Static functions over a Sim: the state stays in one place, `sim.s`. `c.rate` is what the debt costs today, `c.ask` what new loans
## cost, `c.stance` the budget decisions the economy has got used to; `b.rate` and `b.ask` are the same at the start.

const CRISIS := 11.0        ## points above the usual rate at which a state can no longer borrow


static func setup(sim: Sim, id: String) -> void:
	var c: Dictionary = sim.s["c"][id]
	var b: Dictionary = sim.s["b"][id]
	var paid: Variant = sim.data[id].get("facts", {}).get("levels", {}).get("interest", {}).get("v")
	var rate := clampf(float(paid) / maxf(5.0, float(c["debt"])) * 100.0, 0.5, 14.0) if paid != null else 4.0
	for x: Dictionary in [c, b]:
		x["rate"] = rate
		x["ask"] = rate
	c["stance"] = 0.0
	b["debt_then"] = float(c["debt"])


## How nervous lenders are about this state: rich countries with a currency of their own get more patience.
static func nerves(sim: Sim, id: String) -> float:
	return lerpf(1.6, 0.6, smoothstep(3000.0, 45000.0, sim.value("income", id))) * (1.0 if sim.data[id].get("own_money", true) else 1.6)   # those who cannot print what they owe are trusted less


## What lenders ask beyond the usual rate because of the deficit, the debt and the past: [[reason, points], ...].
static func premium(sim: Sim, id: String, balance := INF) -> Array:
	var c: Dictionary = sim.s["c"][id]
	var b: Dictionary = sim.s["b"][id]
	var k := nerves(sim, id)
	var wide := clampf(minf(0.0, float(b["balance"])) - 1.0 - minf(float(c["balance"]), balance), 0.0, 30.0)
	var deep := clampf((float(c["debt"]) - maxf(60.0, float(b["debt"]))) / 40.0, 0.0, 6.0)
	var out := [["A wide deficit", k * (0.35 * wide + 0.04 * wide * wide)], ["Rising debt", k * deep]]
	if id == sim.s["player"] and sim.s["flags"].has("default"): out.append(["Lenders remember the rescue", 2.5])
	return out


## The same as one figure. Worked out for every country each month, so without a list.
static func risk(sim: Sim, id: String, balance := INF) -> float:
	var c: Dictionary = sim.s["c"][id]
	var b: Dictionary = sim.s["b"][id]
	var wide := clampf(minf(0.0, float(b["balance"])) - 1.0 - minf(float(c["balance"]), balance), 0.0, 30.0)
	var deep := clampf((float(c["debt"]) - maxf(60.0, float(b["debt"]))) / 40.0, 0.0, 6.0)
	if wide + deep == 0.0 and id != sim.s["player"]: return 0.0
	return nerves(sim, id) * (0.35 * wide + 0.04 * wide * wide + deep) + (2.5 if id == sim.s["player"] and sim.s["flags"].has("default") else 0.0)


## Each month lenders set a new rate, and a part of the debt is borrowed anew at it.
static func step(sim: Sim, id: String) -> void:
	var fear := risk(sim, id)
	var c: Dictionary = sim.s["c"][id]
	var b: Dictionary = sim.s["b"][id]
	var prices := clampf((float(c["inflation"]) - float(b["inflation"])) * 0.5, -3.0, 20.0)
	var want := maxf(0.2, float(b["rate"]) + fear + prices)
	c["ask"] = float(c["ask"]) + 0.25 * (want - float(c["ask"]))
	if id != sim.s["player"]: b["balance"] = float(b["balance"]) + clampf((fear - 3.0) * 0.06, 0.0, 0.7)   # other governments save when loans get dear (Bohn, 1998); yours does what you decide
	c["rate"] = float(c["rate"]) + (float(c["ask"]) - float(c["rate"])) / lerpf(36.0, 84.0, smoothstep(3000.0, 45000.0, sim.value("income", id)))   # loans run for three to seven years


## Interest on the debt, in percent of GDP a year.
static func interest(c: Dictionary) -> float:
	return float(c["debt"]) * float(c.get("rate", 4.0)) / 100.0


## The same, beyond what it was at the start.
static func dearer(c: Dictionary, b: Dictionary) -> float:
	return interest(c) - float(b.get("debt_then", b["debt"])) * float(b.get("rate", 4.0)) / 100.0


## The balance at which lenders would ask so much that the state could not go on borrowing.
static func edge(sim: Sim, id: String) -> float:
	var k := nerves(sim, id)
	var spare := maxf(0.0, CRISIS - risk(sim, id, 99.0))
	var wide_now := clampf(minf(0.0, float(sim.s["b"][id]["balance"])) - 1.0 - float(sim.s["c"][id]["balance"]), 0.0, 30.0)
	spare += k * (0.35 * wide_now + 0.04 * wide_now * wide_now)   # the room is measured without today's deficit
	var wide := (-0.35 + sqrt(0.1225 + 0.16 * spare / k)) / 0.08
	return minf(0.0, float(sim.s["b"][id]["balance"])) - 1.0 - wide


# --- The budget as a page shows it ------------------------------------------

const TAXES := ["income_tax", "sales_tax", "business_tax", "wealth_tax", "tariffs", "business_tax_cut", "pollution", "alcohol_tobacco", "oil_gas", "fuel_relief", "fuel_prices"]


## {in: [[name, share of GDP, share at the start], ...], out: [...], balance}. The lines add up to the balance exactly.
static func ledger(sim: Sim) -> Dictionary:
	var pid: String = sim.s["player"]
	var c := sim.me()
	var b: Dictionary = sim.s["b"][pid]
	var l: Dictionary = sim.data[pid].get("facts", {}).get("levels", {})
	var at := func(k: String, other: float) -> float: return float(l[k]["v"]) if l.has(k) and l[k].get("v") != null else other
	var start: Dictionary = sim.data[pid]["start"]
	var owed := float(b["debt_then"]) * float(b["rate"]) / 100.0
	var out := [["Health", at.call("health", 3.0)], ["Schools", at.call("schools", 4.0)], ["Defence", float(start["milex"])], ["Interest on debt", owed]]
	var known: float = out.reduce(func(sum: float, r: Array) -> float: return sum + float(r[1]), 0.0)
	var spent := maxf(float(at.call("spending", 25.0)), known * 1.2)   # some figures cover the central government only, others all of it
	var benefits := minf(float(at.call("transfers", 8.0)), (spent - known) * 0.7)
	out.append(["Pensions, benefits and subsidies", benefits])
	out.append(["Investment", minf(maxf(0.0, float(at.call("investment", 3.0))), (spent - known - benefits) * 0.6)])
	out.append(["Everything else", spent - out.reduce(func(sum: float, r: Array) -> float: return sum + float(r[1]), 0.0)])
	var earned := spent + float(start["balance"])
	var tax := minf(float(at.call("income_tax", 5.0)), earned * 0.6)
	var sales := minf(float(at.call("sales_tax", 6.0)), (earned - tax) * 0.8)
	var in_ := [["Taxes on income and profit", tax], ["Taxes on goods and services", sales], ["Other income", earned - tax - sales]]
	for r: Array in in_ + out: r.append(float(r[1]))
	var add := func(rows: Array, name: String, v: float) -> void:
		for r: Array in rows:
			if r[0] == name: r[1] = float(r[1]) + v
	# What was decided since, each where it belongs, then interest and the state of the economy.
	var sum := 0.0
	var list := {}
	for mod: Dictionary in sim.s["mods"]:
		if mod["c"] == pid and mod["m"] == "balance" and int(mod["lag"]) <= 0:
			sum += float(mod["v"])
			list[mod.get("lever", "")] = float(list.get(mod.get("lever", ""), 0.0)) + float(mod["v"])
	var fade := SimEconomy.diminish(sim, pid, "balance", sum)
	for k: String in list:
		var v := float(list[k]) * fade
		match k:
			"income_tax", "business_tax": add.call(in_, "Taxes on income and profit", v)
			"sales_tax", "tariffs": add.call(in_, "Taxes on goods and services", v)
			"health": add.call(out, "Health", -v)
			"schools": add.call(out, "Schools", -v)
			"pensions", "support": add.call(out, "Pensions, benefits and subsidies", -v)
			"investment", "clean_energy", "research": add.call(out, "Investment", -v)
			_: add.call(out, "Everything else", -v)
	add.call(out, "Interest on debt", interest(c) - owed)
	add.call(out, "Defence", float(c["milex"]) - float(start["milex"]))
	var left := float(c["balance"])
	for r: Array in in_: left -= float(r[1])
	for r: Array in out: left += float(r[1])
	add.call(in_, "Other income", left)   # a slump, oil prices, and decisions on their way in
	return {"in": in_.map(func(r: Array) -> Array: return [r[0], r[1], r[2]]), "out": out, "balance": float(c["balance"])}
