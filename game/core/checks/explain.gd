extends SceneTree
## Runs whose outcome has to be explained, not passed (E and R in docs/core/expectations.md). Writes numbers; tools/core/explain.py reads them.
## godot --headless --path game -s res://core/checks/explain.gd -- GROUP out=FILE part=0 of=4
const S := preload("res://core/state.gd")
const TOOLS := {
	"health staff": [{"act": "provide", "service": "health", "amount": {"value": 20, "unit": "percent"}}],
	"teachers": [{"act": "provide", "service": "schools", "amount": {"value": 20, "unit": "percent"}}],
	"cash for the poor": [{"act": "give", "amount": {"value": 10, "unit": "percent of pay"}, "who": {"income_below": {"value": 3, "unit": "dollars a day"}}}],
	"tax on tobacco": [{"act": "tax", "on": "tobacco", "amount": {"value": 50, "unit": "percent of price"}, "share": 1.0}],
	"ban on tobacco": [{"act": "forbid", "what": "smoking", "inspectors": 2000}],
	"roads": [{"act": "provide", "service": "roads", "amount": {"value": 30, "unit": "percent"}}]}
var o := {"part": "0", "of": "4"}
var c := Core.new()


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for s in a.slice(1): o[s.get_slice("=", 0)] = s.get_slice("=", 1)
	c.begin(); c.world.luck = false; var out := {}
	for i in c.world.lands.size(): if i % int(o["of"]) == int(o["part"]): out[c.world.lands[i].id] = call(a[0], i)
	FileAccess.open(o["out"], FileAccess.WRITE).store_string(JSON.stringify({"names": Array(CoreTables.conds), "keys": KEYS, "lands": out})); quit()


const KEYS := ["pop", "output", "debt", "living", "born", "died", "pensions", "workers", "deficit", "staff health", "staff schools", "staff safety", "built health", "built schools", "roads", "price", "reach", "poor", "risk", "habit"]
## What is kept of a country at a moment: conditions, then KEYS.
func look(l: CoreState.Land) -> Array:
	var x := l.x; var n := S.NOW; var live := 0.0
	for h in S.HOMES: live += x[S.LIVING + h] * l.buys()
	return Array(x.slice(S.Z, S.Z + S.CONDS)) + [x[n + S.N_POP], x[n + S.N_OUTPUT], x[S.DEBT] + x[S.DEBT + 1], live, x[n + S.N_BORN], x[n + S.N_DIED], x[S.LEDGER + 14], x[n + S.N_WORKERS], x[n + S.N_SPENT] - x[n + S.N_TAKEN], x[S.STAFF] + x[S.STAFF + 1], x[S.STAFF + 4] + x[S.STAFF + 5], x[S.STAFF + 8] + x[S.STAFF + 9],
		x[S.BUILT], x[S.BUILT + 1], x[S.CAPITAL + 1], x[S.PRICE], x[n + S.N_REACH], CoreAccounts.poor(l, 3.0), x[n + S.N_RISK], x[S.HABIT]]


## Runs a country on and looks at the years asked for. `act` is called every month before the step with (land, month).
func run(l: CoreState.Land, years: Array, act := Callable()) -> Array:
	var w := CoreState.new(); w.lands = [l]; w.luck = false; w.lopsided = c.world.lopsided; var out := []
	for m in int(years.max()) * 12:
		if act.is_valid(): act.call(l, m)
		Core.run(w, 0); w.month += 1
		if (m + 1) % 12 == 0 and (m + 1) / 12 in years: out.append(look(l))
	return out


static var _best := PackedFloat64Array()
## The level that the best tenth of countries has reached, for conditions that have a better and a worse; the top tenth for the others.
func best(k: int) -> float:
	if _best.is_empty():
		for q in S.CONDS:
			var v := []; var good: float = CoreTables.links["conditions"][CoreTables.conds[q]].get("better", 1)
			for l in c.world.lands: v.append(l.p[CoreState.at["z0"] + q])
			v.sort(); _best.append(v[int(v.size() * (0.1 if good < 0.0 else 0.9))])
	return _best[k]


## Each condition moved by a tenth of its distance to the best, toward it and away from it. Nothing else touched.
func moved(i: int) -> Array:
	var l := c.world.lands[i]; var out := [run(l.copy(), [1, 5, 20])]
	for k in S.CONDS:
		var d := (best(k) - l.p[CoreState.at["z0"] + k]) * 0.1
		if absf(d) < 0.02: d = 0.02 * (1.0 if d >= 0.0 else -1.0)
		for way: float in [1.0, -1.0]: var t := l.copy(); t.x[S.FADE + k] += d * way; t.x[S.Z + k] += d * way; out.append([d * way, run(t, [1, 5, 20])])
	return out


func solved(i: int) -> Array:
	var l := c.world.lands[i]; var t := l.copy()
	for k in S.CONDS:
		var good: float = CoreTables.links["conditions"][CoreTables.conds[k]].get("better", 1)
		if good != 0.0 and CoreTables.conds[k] != "knowhow": var d := best(k) - l.p[CoreState.at["z0"] + k]; if d * good > 0.0: t.x[S.FADE + k] += d; t.x[S.Z + k] += d
	return [run(l.copy(), [1, 5, 15, 30]), run(t, [1, 5, 15, 30])]


func neglect(i: int) -> Array:
	var years := [1, 2, 5, 10, 20, 21, 22, 25, 30, 40]; var t := c.world.lands[i].copy()
	for s: String in ["health", "schools", "safety", "roads"]: Core.apply(t, {"do": "propose", "law": {"act": "provide", "service": s, "amount": {"value": -30, "unit": "percent"}, "until": 240}}, 0)
	return [run(c.world.lands[i].copy(), years), run(t, years)]


func tools(i: int) -> Array:
	var years := [1, 3, 10, 20]; var out := [run(c.world.lands[i].copy(), years)]
	for k: String in TOOLS:
		var t := c.world.lands[i].copy(); var r: Dictionary
		for law: Dictionary in TOOLS[k]: r = Core.apply(t, {"do": "propose", "law": law.duplicate(true)}, 0)
		var seen := run(t, years); out.append([k, r.get("uncounted", []), t.laws[0]["reached"], t.laws[0]["costs"], seen])
	return out + [[c.world.lands[i].level(0), c.world.lands[i].x[S.NOW + S.N_REACH], CoreAccounts.poor(c.world.lands[i], 3.0), c.world.lands[i].p[CoreState.at["habits"]]]]


## Every link of grade C or D at the ends of its range: what the tools do then, after ten years.
func ranges(i: int) -> Array:
	var all: Array = CoreTables.links["links"]; var out := []; var l := c.world.lands[i]
	var look_at := func() -> Array:
		var r := [run(l.copy(), [10])[0]]
		for k: String in TOOLS: var t := l.copy(); Core.apply(t, {"do": "propose", "law": (TOOLS[k][0] as Dictionary).duplicate(true)}, 0); r.append(run(t, [10])[0])
		return r
	out.append(["as it is", 0, look_at.call()])
	for k in all.size():
		if all[k]["grade"] not in ["C", "D"]: continue
		var was := CoreConditions.w[k]
		for end: String in ["low", "high"]: CoreConditions.w[k] = all[k][end]; out.append(["%s on %s" % [all[k]["from"], all[k]["to"]], end, look_at.call()])
		CoreConditions.w[k] = was
	return out


## The worst year since 1990 (from the swing of each country: three deviations) as output that nobody asks for and, half of it, as machines lost. Alone.
func shock(i: int) -> Array:
	var years := range(1, 61); var t := c.world.lands[i].copy(); var size := 3.0 * t.p[CoreState.at["swing"]]; var hit := func(l: CoreState.Land, m: int) -> void: _hit(l, m, size)
	var keep := func(r: Array) -> Array: return r.map(func(v: Array) -> Array: return [v[S.CONDS + 1] / v[S.CONDS], v[S.CONDS + 2] / v[S.CONDS + 1]])
	return [size, keep.call(run(c.world.lands[i].copy(), years)), keep.call(run(t, years, hit))]


func _hit(l: CoreState.Land, m: int, size: float) -> void:
	if m != 12: return
	l.x[S.GAP] -= size; l.x[S.CAPITAL] *= 1.0 - size * 0.5
	for h in S.HOMES: l.x[S.LIVING + h] *= 1.0 - size
