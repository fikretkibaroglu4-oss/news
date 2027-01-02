extends SceneTree
## Lets every country run with its laws of today and writes down what comes of it, for tools/core/look.py. No judgement here.
## godot --headless --path game -s res://core/checks/survey.gd -- out=FILE [years=60] [luck=1] [seed=1] [start=FILE] [parts=1] [links=FILE] [care=1]
const S := preload("res://core/state.gd")
const KEYS := ["pop", "births", "child_deaths", "adult_deaths", "output", "gap", "price", "jobless", "taken", "spent", "debt", "limit", "risk", "rate", "paid", "talks", "machines", "roads", "invest", "trade", "reach", "order", "integrity", "knowhow", "school", "living", "gini", "kids", "old", "upswing", "short", "moved", "lost", "interest", "could", "force", "water", "power", "homicides", "road_deaths", "attendance", "learning", "born", "poor", "pay tax", "profit tax", "tax on goods", "customs", "other income", "aid", "tobacco tax", "health", "schools", "safety", "roads", "offices", "arms", "subsidies", "pensions", "benefits", "gifts", "meals", "interest paid", "eaten", "written off", "new offices", "new money", "banks rescued", "from wealth", "dearer", "research", "inflation", "expected", "coin", "credit", "bad", "banks", "fund", "learns", "speed", "bank crises"]


static func sum(x: PackedFloat64Array, from: int, many: int) -> float:
	var v := 0.0
	for i in many: v += x[from + i]
	return v


static func row(l: CoreState.Land, before: PackedFloat64Array) -> Array:
	var x := l.x; var n := S.NOW; var y := x[n + S.N_OUTPUT]; var r := [x[n + S.N_POP], l.level(2), l.level(0), l.level(1), y, x[S.GAP], x[S.PRICE], x[n + S.N_JOBLESS], x[n + S.N_TAKEN] / y, x[n + S.N_SPENT] / y, (x[S.DEBT] + x[S.DEBT + 1]) / y, x[n + S.N_LIMIT] / y, x[n + S.N_RISK], x[S.RATE], x[S.PAID], x[S.TALKS],
		x[S.CAPITAL], x[S.CAPITAL + 1], x[n + S.N_INVEST] / y, x[n + S.N_TRADE] / y, x[n + S.N_REACH], x[S.Z + 10], x[S.Z + 9], x[S.Z + 12], x[n + S.N_MOTHERS], sum(x, S.LIVING, 10) / y, x[n + S.N_GINI], sum(x, n + S.N_KIDS, 10) / x[n + S.N_POP], sum(x, n + S.N_OLD, 10) / x[n + S.N_POP], x[S.GREW] - x[S.GREW + 1], x[n + S.N_SHORT], x[n + S.N_MOVED] / x[n + S.N_POP], x[n + S.N_LOST] / y, x[S.RATE] * (x[S.DEBT] + x[S.DEBT + 1]) / y, x[n + S.N_COULD], sum(x, n + S.N_FORCE, 10), l.level(3), l.level(4), l.level(5), l.level(6), l.level(7), l.level(8), x[n + S.N_BORN], CoreAccounts.poor(l, 3.0)]
	for k in S.LINES: r.append((x[S.LEDGER + k] - before[k]) / y)      # what went through the budget in the last year
	r.append_array([x[S.INFLATION], x[S.INFLATION + 1], x[S.COIN], x[S.CREDIT], x[S.BAD], x[S.BANKS], x[S.FUND] / y, x[S.LEARNS], x[S.LEARNS + 1], x[S.RESCUE + 1]])
	return r.map(func(v: float) -> Variant: return snappedf(v, 1e-5) if is_finite(v) else 1e99)


func _init() -> void:
	var o := {"years": "60", "luck": "1", "seed": "1", "parts": "1"}
	for a in OS.get_cmdline_user_args(): o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var c := Core.new(); var t := Time.get_ticks_msec(); c.begin(int(o["seed"]), CoreTables.start(o["start"]) if o.has("start") else {}); c.world.luck = o["luck"] == "1"; c.world.parts = int(o["parts"])
	if o.has("links"):      # sizes estimated on other countries, for a fair replay
		var f: Dictionary = CoreTables._read_any(o["links"])
		for k in f["links"].size(): CoreConditions.w[k] = f["links"][k]
		for name: String in f["conditions"]: var q := CoreTables.conds.find(name); var d: Dictionary = f["conditions"][name]; CoreConditions.trend[q] = d["trend"]; CoreConditions.own[q] = d["own"]; CoreConditions.poorer[q] = d["poor"]
	var out := {}; var t1 := Time.get_ticks_msec()
	for l in c.world.lands: out[l.id] = [row(l, l.x.slice(S.LEDGER, S.LEDGER + S.LINES))]
	for y in int(o["years"]):
		if o.has("care"): _care(c)
		if o.has("hold"): _hold(c, o["hold"].split(","), y)
		var was := c.world.lands.map(func(l: CoreState.Land) -> PackedFloat64Array: return l.x.slice(S.LEDGER, S.LEDGER + S.LINES))
		for m in 12: c.step()
		for i in c.world.lands.size(): out[c.world.lands[i].id].append(row(c.world.lands[i], was[i]))
	print("start %d ms, %.1f ms a month" % [t1 - t, float(Time.get_ticks_msec() - t1) / 12.0 / maxi(1, int(o["years"]))])
	FileAccess.open(o["out"], FileAccess.WRITE).store_string(JSON.stringify({"year0": c.world.year0, "keys": KEYS, "lands": out})); quit()


## Governments that mind their money and nothing else, through the same commands as everybody: a deficit above 3 percent of output is narrowed by up to one percent a year, half by taxes on pay
## and goods, half by services; a surplus is given back the same way. Not part of the core: it shows whether the world holds when somebody governs it.
var effort := {}
func _care(c: Core) -> void:
	for l in c.world.lands:
		var n := S.NOW; var y := l.x[n + S.N_OUTPUT]; var lack := (l.x[n + S.N_SPENT] - l.x[n + S.N_TAKEN]) / y * 100.0; var e: float = effort.get(l.id, 0.0)
		var step := clampf(lack - 3.0, 0.0, 1.0) - clampf(0.0 - lack, 0.0, 1.0) * 0.5
		if step == 0.0: continue
		e += step; effort[l.id] = e; var spend := 0.0
		for k in 4: spend += l.p[CoreState.at["give"] + k] * 100.0
		for law: Dictionary in [{"act": "tax", "on": "pay", "amount": {"value": e * 0.25 / l.p[CoreState.at["wage"]], "unit": "points"}}, {"act": "tax", "on": "goods", "amount": {"value": e * 0.25 / 0.6, "unit": "points"}}]: c.command(l.id, {"do": "propose", "law": law})
		for s: String in ["health", "schools", "safety", "roads"]: c.command(l.id, {"do": "propose", "law": {"act": "provide", "service": s, "amount": {"value": maxf(-60.0, -e * 0.5 / spend * 100.0), "unit": "percent"}}})


## For finding causes: holds one suspected cause still and lets the rest run. pensions: their part of output stays. balance: a deficit before interest beyond
## what was usual is closed by a hand from outside. inflow: what the state owes grows by nothing but interest.
var was_share := {}
func _hold(c: Core, what: PackedStringArray, year: int) -> void:
	var at := CoreState.at; var n := S.NOW
	for l in c.world.lands:
		var x := l.x; var y := x[n + S.N_OUTPUT]
		if year == 0: was_share[l.id] = [0.0, x[S.GREW + 1], l.p.duplicate()]; l.p = l.p.duplicate()
		if "pensions" in what:
			var now := 0.0
			for h in S.HOMES: now += l.p[at["pension"] + h] * x[n + S.N_OLD + h] * x[n + S.N_PAY]
			now /= y
			if year == 0: was_share[l.id][0] = now
			elif now > 0.0:
				for h in S.HOMES: l.p[at["pension"] + h] *= was_share[l.id][0] / now
		if "balance" in what:
			var gap := (x[n + S.N_SPENT] - x[S.RATE] * (x[S.DEBT] + x[S.DEBT + 1]) - x[n + S.N_TAKEN]) / y; var first: PackedFloat64Array = was_share[l.id][2]
			if gap > 0.0: l.p[at["take"] + 3] = minf(0.6, l.p[at["take"] + 3] + gap)
