class_name Core
extends RefCounted
## The door: begin, command, step, try out, ask. Nothing outside game/core needs any other file of it. Takes and gives plain data only.
## It has never heard of language, readings or models: laws come as data (data/acts.json) from whoever makes them.

const S := preload("res://core/state.gd")
const VERSION := 1
var world := CoreState.new()


# --- Start ------------------------------------------------------------------------------------------------

func begin(seed := 1, start: Dictionary = {}) -> void:
	world = CoreState.new(); world.seed = seed
	var d := start if not start.is_empty() else CoreTables.start(); world.year0 = d["year"]
	for id: String in d["countries"]:
		world.index[id] = world.index.size()
	for g: String in d["moneys"]: world.pull.append([0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
	world.front0 = d["front"]
	for id: String in d["countries"]: world.lands.append(_land(id, d["countries"][id], world.front0))
	CoreKnow.world(world); world.front = 0.0
	var bought := 0.0; var sold := 0.0
	for l in world.lands: var u: int = CoreState.at["use"]; var y := l.p[CoreState.at["output0"]]; sold += l.p[u + 1] * y; bought += l.p[u + 2] * y
	world.lopsided = sold / bought


static func _land(id: String, d: Dictionary, front: float) -> CoreState.Land:
	var l := CoreState.Land.new(); var at := CoreState.at; l.id = id; l.src = d["src"]; l.x.resize(S.SIZE); l.p.resize(CoreState.p_size)
	var given: Dictionary = d["p"]
	for r: Array in CoreState.P:
		if given.has(r[0]):
			var v: Variant = given[r[0]]
			if v is Array: for i in mini((v as Array).size(), r[2] if r.size() > 2 else r[1]): l.p[at[r[0]] + i] = v[i]
			else: l.p[at[r[0]]] = v
	var x := l.x; var p := l.p; var s: Dictionary = d["x"]; var n := S.NOW
	var whole := 0.0      # the file is rounded; shares of one whole must be one whole
	for h in S.HOMES: whole += p[at["owners"] + h]
	for h in S.HOMES: p[at["owners"] + h] /= whole
	for i in 210: x[S.HEADS + S.HOMES + i] = s["heads"][i]
	for i in 21: x[S.YEARS + 1 + i] = s["years"][i]; x[S.LEARNT + 1 + i] = s["years"][i]
	for i in 10: x[S.LIVING + i] = s["living"][i]; p[at["base_living"] + i] = s["living"][i]; p[at["living0"]] += s["living"][i]
	for i in 2: x[S.CAPITAL + i] = s["capital"][i]; p[at["capital0"] + i] = s["capital"][i]; x[S.DEBT + i] = s["debt"][i]
	x[S.FUND] = p[at["assets"]] * p[at["output0"]]; x[S.PURSE + CoreAccounts.FIRMS] = x[S.DEBT]; x[S.PURSE + CoreAccounts.ABROAD] = x[S.DEBT + 1] - x[S.FUND]; x[S.PURSE + CoreAccounts.STATE] = x[S.FUND] - x[S.DEBT] - x[S.DEBT + 1]
	x[S.INFLATION] = p[at["inflation"]]; x[S.INFLATION + 1] = p[at["inflation"]]; var bk: int = at["banking"]; x[S.CREDIT] = p[bk]; x[S.CREDIT + 1] = p[bk]; x[S.BAD] = p[bk + 1]; x[S.BANKS] = p[bk + 2]
	x[S.RATE] = p[at["rate"]]; x[S.PAID] = 1.0; x[S.HARM] = 1.0
	for i in 3: x[S.HABIT + i] = 1.0
	for c in S.CONDS: x[S.FAR + c] = given["far"][c]; x[S.POORER + c] = given["poorer"][c]
	# What present law and habit mean in places and money for each who needs them: so that the start is a state the rules themselves would keep for a month.
	CorePeople.count(l, 0, 0.0)
	var pop := x[n + S.N_POP]; var y := p[at["output0"]]; x[n + S.N_OUTPUT] = y; x[n + S.N_COULD] = y; x[n + S.N_JOBLESS] = p[at["jobless"]]
	var sum := 0.0
	for h in S.HOMES: sum += x[n + S.N_FORCE + h] * (1.0 - minf(1.0, p[at["jobless"]] * p[at["idle"] + h])) * p[at["skill"] + h]
	var pay := p[at["wage"]] * y / sum; x[n + S.N_PAY] = pay; x[n + S.N_REACH] = CoreServices.reach(l)
	var given_y := 0.0
	for k: int in [0, 1, 2, 3, 4, 5]: given_y += p[at["give"] + k] * y
	p[at["bought0"]] = given_y - 0.5 * (p[at["give"] + 4] + p[at["give"] + 5]) * y
	for s_ in S.SERVED:
		var f: int = at[CoreServices.NAMES[s_]]; var mine: float = s[CoreServices.NAMES[s_]][0]; var others: float = s[CoreServices.NAMES[s_]][1]; var i := S.STAFF + s_ * 4
		x[i] = mine; x[i + 1] = others; x[i + 2] = CoreServices.SPARE * (mine + others); x[i + 3] = CoreServices.TRAIN[s_] * (CoreServices.LEAVE[s_] * (mine + others) + CoreServices.DRIFT * x[i + 2])
		var more: float = 1.0 + CoreServices.LEAVE[s_] * CoreServices.HIRE      # a few places are always empty until somebody is found
		p[at["staff_need"] + s_] = mine * more / maxf(1e-9, CoreServices.need(l, s_)); p[at["goods"] + s_] = p[f + 2] / p[f + 1] / more; p[at["build"] + s_] = p[f + 3] / p[f + 1] / more
		var cost := mine * p[f] * pay; p[at["goods0"] + s_] = cost * p[f + 2] / p[f + 1]; p[at["staff0"] + s_] = mine + others; p[at["others0"] + s_] = others; p[at["own_part"] + s_] = mine / maxf(1e-9, mine + others)
		x[S.BUILT + s_] = cost * p[f + 3] / p[f + 1] / (CoreServices.WEAR + maxf(0.0, p[at["growth_past"]])); p[at["built0"] + s_] = x[S.BUILT + s_]; p[at["bought0"]] -= cost
	var take: int = at["take"]; var w := p[at["wage"]]
	var profit := 1.0 - w - p[take + 1] - p[take + 2] - p[take + 3] + p[at["give"] + 6]; p[at["profit_rate"]] = clampf(p[take] / maxf(1e-6, profit), 0.0, 1.0)
	p[at["interest0"]] = p[at["rate"]] * x[S.DEBT] / y
	var out := p[at["payout"]] * maxf(0.0, profit - p[take]) * y
	for h in S.HOMES:
		var own := (out + p[at["owners_extra"]] * y) * p[at["owners"] + h]; var work := x[n + S.N_FORCE + h] * (1.0 - minf(1.0, p[at["jobless"]] * p[at["idle"] + h])) * p[at["skill"] + h] * pay
		p[at["income0"] + h] = (work + own) * (1.0 - p[at["pay_tax"] + h]) + p[at["pension"] + h] * x[n + S.N_OLD + h] * pay + p[at["benefit"] + h] * x[n + h] * pay + p[at["remit"] + h] * y
	# Growth that people are used to, a head.
	var grows := (x[n + S.N_BORN] - x[n + S.N_DIED]) / pop; x[S.GREW] = p[at["growth_past"]] - grows; x[S.GREW + 1] = x[S.GREW]
	p[at["base"] + S.N_POP] = pop
	var none := PackedFloat64Array(); none.resize(S.HOMES); CoreAccounts._drivers(l, none, 0.0, 0.0)
	x[n + S.N_TAKEN] = 0.0; x[n + S.N_BOUGHT] = p[at["use"] + 2] * y; x[n + S.N_OFFERED] = p[at["use"] + 1] * y
	for k in 5: x[n + S.N_TAKEN] += p[take + k] * y
	for h in S.HOMES: var own := (out + p[at["owners_extra"]] * y) * p[at["owners"] + h]; x[n + S.N_TAKEN] += p[at["pay_tax"] + h] * (x[n + S.N_FORCE + h] * (1.0 - minf(1.0, p[at["jobless"]] * p[at["idle"] + h])) * p[at["skill"] + h] * pay + own)
	for i in S.NOWS: p[at["base"] + i] = x[n + i]
	for i in S.DRIVERS: p[at["base_drive"] + i] = x[S.DRIVE + i]
	# What lenders hold today they believe in, or they would not hold it: where the rule finds less, belief makes up the difference. The list of such countries is in docs/core/report.md.
	p[at["old0"]] = CoreAccounts._old(x); x[n + S.N_RESEARCH] = p[at["research"]] * y / pay; p[at["base"] + S.N_RESEARCH] = x[n + S.N_RESEARCH]; p[at["base"] + S.N_PAY] = pay
	var first := CoreState.new(); first.front0 = front; CoreKnow.step(first, l, p[at["use"]] * y, 0.0)
	p[at["belief"]] = 1.0; p[at["talk_years"]] = CoreLenders.TALK_YEARS
	var debt := x[S.DEBT] + x[S.DEBT + 1]; var most := CoreLenders.limit(l); var own := x[S.FUND]; var spend := 0.0
	for k in 8: spend += p[at["give"] + k] * y
	var lack := maxf(0.0, spend + p[at["rate"]] * debt - x[n + S.N_TAKEN])
	var must := debt + lack * CoreLenders.TERM * 0.5
	# Where a market sets the price (countries outside the World Bank's list of borrowers, and those that owe most of it at home), the interest itself says what lenders believe: who pays next to nothing beyond the world rate is thought safe.
	if not l.known("debt_abroad") or x[S.DEBT + 1] < debt / 3.0: must = maxf(must, CoreLenders.believed(debt, maxf(0.0005, p[at["rate"]] - CoreLenders.expected(l) - CoreLenders.WORLD_RATE), p[at["swing"]]))
	p[at["belief"]] = maxf(1.0, (must - own) / maxf(1e-9, most - own)); p[at["risk0"]] = CoreLenders.extra(debt, CoreLenders.limit(l), p[at["swing"]])
	x[S.ODD] = p[at["rate"]] - CoreLenders.expected(l) - CoreLenders.WORLD_RATE - p[at["risk0"]]
	x[n + S.N_LIMIT] = CoreLenders.limit(l); x[n + S.N_SPENT] = spend + p[at["rate"]] * debt; x[n + S.N_RISK] = p[at["risk0"]]
	p[at["base_drive"] + 27] = p[at["risk0"]]
	return l


# --- Time ------------------------------------------------------------------------------------------------------

func step() -> void:
	# What all sell abroad is what all buy: who would sell how much at his prices is scaled to what the world bought last month, with the gap of the statistics at the start.
	var bought := 0.0; var sold := 0.0; var dear := 0.0
	for l in world.lands: var b := l.x[S.NOW + S.N_BOUGHT]; bought += b; sold += l.x[S.NOW + S.N_OFFERED]; dear += b * l.x[S.PRICE]
	CoreMoney.pulls(world); CoreKnow.world(world)
	if bought > 0.0 and sold > 0.0: world.market = bought / sold * world.lopsided; world.level = dear / bought
	for i in world.lands.size(): run(world, i)
	world.month += 1


## One month of one country.
static func run(w: CoreState, i: int) -> void:
	var l := w.lands[i]; var dt := 1.0 / (12.0 * w.parts)
	for part in w.parts:
		var into := float(part) / w.parts
		CorePeople.step(l, w.month, into, dt); CorePeople.count(l, w.month, into + 1.0 / w.parts)
		var o := CoreInstruments.orders(l, w.month, dt)
		var cost := CoreServices.step(l, o, dt)
		CoreAccounts.step(l, o, cost, w, dt)
		for s in S.SERVED: l.x[S.DRIVE + 16 + s] = CoreServices.volume(l, s, cost)
		CoreConditions.step(w, i, w.month, dt)


# --- Commands ---------------------------------------------------------------------------------------------------

## {"do": "propose", "law": {...}} | {"do": "change", "id": n, "add" / "set": {...}, "end": months}. Everyone uses the same: player, ministers, other governments, treaties.
func command(country: String, c: Dictionary) -> Dictionary:
	if not world.index.has(country): return {"unknown": ["country: " + country]}
	var r := apply(world.lands[world.index[country]], c, world.month)
	world.record.append([world.month, country, c.duplicate(true)])
	return r


static func apply(l: CoreState.Land, c: Dictionary, month: int) -> Dictionary:
	match str(c.get("do", "")):
		"propose": return CoreInstruments.propose(l, c["law"], month) if c.get("law") is Dictionary else {"unknown": ["law: " + str(c.get("law"))]}
		"change":
			var how := c.duplicate(); how.erase("do"); how.erase("id"); return CoreInstruments.change(l, int(c["id"]), how, month) if CoreInstruments.number(c.get("id")) else {"unknown": ["id: " + str(c.get("id"))]}
	return {"unknown": ["do: " + str(c.get("do", ""))]}


# --- Trying out ---------------------------------------------------------------------------------------------------

## Runs copies of one country, each with its own list of commands, and compares them with a copy in which nothing is decided. The game itself is not touched.
## Same luck in all. Returns for each variant {answers, open: what came back unknown, missing or uncounted, changed: [{figure, without, with, causes}] by size, who: who lives on more or less}.
func tryout(country: String, variants: Array, months := 48, most := 12) -> Array:
	if not world.index.has(country): return [{"unknown": ["country: " + country]}]
	var place: int = world.index[country]; var base := ahead(place, [], months); var out := []
	for v: Array in variants:
		var answers := []; var l := ahead(place, v, months, answers)
		var open := []
		for a: Dictionary in answers:
			for k: String in ["unknown", "missing", "uncounted"]:
				for what: String in a.get(k, []): open.append([k, what])
		out.append({"answers": answers, "open": open, "changed": CoreWhy.compare(l, base, most), "who": CoreWhy.winners(l, base)})
	return out


func ahead(place: int, commands: Array, months: int, answers := []) -> CoreState.Land:
	var w := CoreState.new(); w.seed = world.seed; w.luck = world.luck; w.parts = world.parts; w.market = world.market; w.level = world.level; w.index = world.index; w.front = world.front; w.front0 = world.front0; w.effort0 = world.effort0; w.pull = world.pull; w.month = world.month; w.lands = world.lands.duplicate()
	w.lands[place] = world.lands[place].copy()
	for c: Dictionary in commands: answers.append(apply(w.lands[place], c, w.month))
	for m in months: run(w, place); w.month += 1
	return w.lands[place]


# --- Questions -------------------------------------------------------------------------------------------------------

## {value, unit, known, start, source year}; value null = nobody publishes it.
func figure(country: String, what: String) -> Dictionary:
	if not world.index.has(country): return {"value": null, "known": false, "unknown": ["country: " + country]}
	var l := world.lands[world.index[country]]; var v: Variant = l.figure(what); var s: Array = l.src.get(what, [null, null, 1])
	return {"value": v, "known": v != null, "unit": CoreTables.links["conditions"].get(what, {}).get("unit", ""), "start": s[0], "year": s[1], "better": CoreWhy.better(what)}


func why(country: String, what: String) -> Array:
	return CoreWhy.causes(world.lands[world.index[country]], what) if world.index.has(country) else []


func laws(country: String) -> Array:
	return world.lands[world.index[country]].laws.duplicate(true) if world.index.has(country) else []


# --- Saves --------------------------------------------------------------------------------------------------------------

func save(path: String) -> Error:
	var f := FileAccess.open_compressed(path, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null: return FileAccess.get_open_error()
	f.store_var(world.pack()); return OK


## The countries of the save must be those of this start. Returns what did not fit.
func load_from(path: String) -> PackedStringArray:
	var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null: return PackedStringArray(["file"])
	var d: Variant = f.get_var()
	return world.unpack(d) if d is Dictionary else PackedStringArray(["file"])
