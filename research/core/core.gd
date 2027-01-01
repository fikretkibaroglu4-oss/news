class_name Core
extends RefCounted
## RESEARCH PROTOTYPE, not game code. One chain for all 196 countries: instrument in force -> money and rules -> service or condition -> output, order,
## opinion -> politics -> instruments. Tests whether the proposed architecture (docs/review) removes the faults of the present one, and what it costs.
##
## No metric is ever pushed by a decision. A share moves on the log-odds scale and a level on the log scale, so the same effort closes a share of what is
## left and no limit is needed. Every start is a resting point: only changes since then act.

var names: PackedStringArray       ## countries
var v: PackedStringArray           ## variables, the column names of z
var ix := {}                       ## variable -> column
var n := 0
var nv := 0
var z: PackedFloat64Array          ## [country * nv + variable], log or log-odds, as the distance from the start
var z0: PackedFloat64Array         ## the start itself, NAN where nobody publishes it
var kind: PackedStringArray
var pace: PackedFloat64Array
var l_to: PackedInt32Array
var l_from: PackedInt32Array
var l_w: PackedFloat64Array
var inst := {}                     ## the catalogue
var force: Array = []              ## per country: {id: {"on": months in force, "size": share of GDP or 1}}
var push: PackedFloat64Array       ## per country and variable: what instruments in force add to where it tends
# economy, politics: one value per country
var gdp: PackedFloat64Array; var pop: PackedFloat64Array; var old: PackedFloat64Array; var kids: PackedFloat64Array; var gap: PackedFloat64Array; var infl: PackedFloat64Array
var infl0: PackedFloat64Array; var hope: PackedFloat64Array; var debt: PackedFloat64Array; var rate: PackedFloat64Array; var bal: PackedFloat64Array; var tax: PackedFloat64Array; var trend: PackedFloat64Array
var beside: PackedFloat64Array; var drift: PackedFloat64Array; var cash: PackedFloat64Array; var trust: PackedFloat64Array; var felt: PackedFloat64Array; var joy: PackedFloat64Array; var g_last: PackedFloat64Array; var births: PackedFloat64Array; var rates0: PackedFloat64Array; var debt0: PackedFloat64Array
var spend: PackedFloat64Array      ## [country * S + service] share of GDP now
var spend0: PackedFloat64Array
var buyers: Array = []
var lean: PackedFloat64Array       ## [country * 2]: what the government in office wants: market against state, order against openness
var due: PackedInt32Array          ## months to the next change of government that voters decide, or -1
var term: PackedInt32Array
var month := 0
var rng := RandomNumberGenerator.new()
var noise := true
var acting := true
var taken := {}                    ## decisions of governments: id -> number
var settled := 0                   ## debts cut by agreement with lenders
var changed := 0                   ## governments voted out

## What changes everywhere with medicine, machines and habit, a year: median of all countries since 2000 (research/data/real_changes.txt), on the scale of z.
const CLIMB := {"child_deaths": -0.03, "doctors": 0.015, "schooling": 0.03, "power": 0.04, "water": 0.04, "dust": -0.008, "road_deaths": -0.008, "idle_youth": -0.01, "homicides": -0.012}
var climb: PackedFloat64Array
const S := ["s_health", "s_schools", "s_police", "s_infra", "s_benefits", "s_admin"]
const WEAR := [84.0, 120.0, 60.0, 300.0, 6.0, 72.0]     ## months a service lives on what was spent: staff leave, buildings last, benefits stop at once
const OTHER := ["income", "jobless", "trust", "dear", "output"]


func setup(data: String, seed_value := 1) -> void:
	rng.seed = seed_value
	var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://links.json"))
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(data + "/countries.json"))["countries"]
	var life: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(data + "/circumstances.json"))["countries"]
	inst = spec["instruments"]
	var vars: Dictionary = spec["variables"]
	v = PackedStringArray(vars.keys() + S + OTHER)
	nv = v.size()
	for i in nv: ix[v[i]] = i
	names = PackedStringArray(d.keys())
	n = names.size()
	kind.resize(nv); pace.resize(nv)
	climb.resize(nv)
	for i in nv:
		climb[i] = float(CLIMB.get(v[i], 0.0))
		kind[i] = vars[v[i]][0] if vars.has(v[i]) else "log"
		pace[i] = 1.0 / float(vars[v[i]][1]) if vars.has(v[i]) else 0.0
	var ls: Array = spec["links"]
	ls.sort_custom(func(a: Array, b: Array) -> bool: return ix[a[0]] < ix[b[0]])
	for l: Array in ls:
		l_to.append(ix[l[0]]); l_from.append(ix[l[1]]); l_w.append(l[2])
	z.resize(n * nv); z0.resize(n * nv); push.resize(n * nv)
	for a: PackedFloat64Array in [z, push]: a.fill(0.0)
	z0.fill(NAN)
	for a: String in ["gdp", "pop", "old", "kids", "gap", "infl", "infl0", "hope", "debt", "rate", "bal", "tax", "trend", "beside", "drift", "cash", "trust", "felt", "joy", "g_last", "births", "rates0", "debt0"]:
		var p := PackedFloat64Array(); p.resize(n); set(a, p)
	spend.resize(n * S.size()); spend0.resize(n * S.size()); lean.resize(n * 2); due.resize(n); term.resize(n)
	for c in n:
		var x: Dictionary = d[names[c]]
		var st: Dictionary = x["start"]
		var lv: Dictionary = x["facts"]["levels"]
		var at := func(k: String, other: float) -> float: return float(lv[k]["v"]) if lv.has(k) and lv[k].get("v") != null else other
		for k: String in vars:
			var src: String = vars[k][3]
			var raw: Variant = float(st[src.substr(1)]) if src.begins_with("=") else (life.get(names[c], {}).get(src, [null])[0])
			if k == "fighting" and raw == null: raw = 0.0
			if raw != null: z0[c * nv + ix[k]] = to_z(vars[k][0], float(raw))
		gdp[c] = st["gdp"]; pop[c] = st["pop"]; infl[c] = st["inflation"]; infl0[c] = st["inflation"]; hope[c] = st["inflation"]; debt[c] = st["debt"]; bal[c] = st["balance"]; trend[c] = clampf(float(st.get("trend", st["growth"])), -2.0, 7.0)
		debt0[c] = debt[c]
		old[c] = float(life.get(names[c], {}).get("old", [9.0])[0]); births[c] = float(life.get(names[c], {}).get("births", [2.3])[0]); kids[c] = clampf(8.0 + births[c] * 7.0, 11.0, 48.0)
		g_last[c] = trend[c]
		var owed: float = at.call("interest", 2.0)
		rate[c] = clampf(owed / maxf(5.0, debt[c]) * 100.0, 0.5, 14.0); rates0[c] = rate[c]
		var sp: Array = [at.call("health", 3.0), at.call("schools", 3.5), 1.5, maxf(0.5, at.call("investment", 2.5)), minf(25.0, at.call("transfers", 6.0)), 1.5]
		for s in S.size():
			spend[c * S.size() + s] = maxf(0.15, sp[s]); spend0[c * S.size() + s] = spend[c * S.size() + s]
		tax[c] = 0.0
		# What moves the debt beside the deficit in a usual year, so that the start rests.
		beside[c] = 0.0
		buyers.append((x.get("buyers", []) as Array).filter(func(p: Array) -> bool: return p[0] in d).map(func(p: Array) -> Array: return [names.find(p[0]), float(p[1]) / 100.0]))
		# A stand-in for party positions (V-Party has real ones for most countries): spread around the middle, fixed by the seed.
		lean[c * 2] = rng.randfn(0.0, 0.5); lean[c * 2 + 1] = rng.randfn((50.0 - float(st["freedom"])) / 60.0, 0.4)
		var e: Dictionary = x.get("election", {})
		due[c] = ((int(e["year"]) - 2026) * 12 + int(e["month"]) - 1) if not e.is_empty() and float(st["freedom"]) >= 42.0 else -1
		term[c] = int(e["term"]) * 12 if not e.is_empty() else 60
		while due[c] >= 0 and due[c] < 1: due[c] += term[c]
		force.append({})


static func to_z(k: String, x: float) -> float:
	match k:
		"log": return log(maxf(0.01, x))
		"log1": return log(1.0 + x)
	return log(clampf(x, 0.05, 99.95) / (100.0 - clampf(x, 0.05, 99.95)))


static func from_z(k: String, x: float) -> float:
	match k:
		"log": return exp(x)
		"log1": return maxf(0.0, exp(x) - 1.0)
	return 100.0 / (1.0 + exp(-x))


func level(c: int, k: String) -> float:
	return from_z(kind[ix[k]], z0[c * nv + ix[k]] + z[c * nv + ix[k]])


func capacity(c: int) -> float:
	return clampf(0.3 + 0.007 * level(c, "integrity"), 0.3, 1.0)


# --- Instruments: the only way in ---------------------------------------------------

## Puts an instrument in force. The same one again changes its size, it never stacks; a rule in force stays in force until it is repealed.
func enact(c: int, id: String, size := 1.0) -> void:
	(force[c] as Dictionary)[id] = {"on": 0, "size": size}
	_collect(c)


func repeal(c: int, id: String) -> void:
	(force[c] as Dictionary).erase(id)
	_collect(c)


func _collect(c: int) -> void:
	for i in nv: push[c * nv + i] = 0.0
	for s in S.size(): spend[c * S.size() + s] = spend0[c * S.size() + s] * (1.0 + cuts.get(c, 0.0))
	for id: String in force[c]:
		var spec: Dictionary = inst[id]
		var size: float = force[c][id]["size"]
		if spec.has("push"):
			for k: String in spec["push"]: push[c * nv + ix[k]] += float(spec["push"][k]) * size   # how well it is carried out is asked every month, not once
		if spec.has("on"): spend[c * S.size() + S.find(spec["on"])] += float(spec["per"]) * size
var cuts := {}


## What is spent beyond the start, as a share of GDP.
func extra(c: int) -> float:
	var e := 0.0
	for s in S.size(): e += spend[c * S.size() + s] - spend0[c * S.size() + s]
	for id: String in force[c]:
		if inst[id].has("push") and inst[id].has("per"): e += float(inst[id]["per"]) * float(force[c][id]["size"])
	return e


# --- A month ---------------------------------------------------------------------------

func step() -> void:
	if acting: govern()
	for c in n: country(c)
	for c in n: g_last[c] = growth_now[c]
	month += 1
var growth_now: PackedFloat64Array


func country(c: int) -> void:
	if growth_now.size() != n: growth_now.resize(n)
	var at := c * nv
	var ns := S.size()
	# Services: what is there wears out, what is paid builds it up. In real terms, per person and year of need.
	var g_i := ix["income"] as int
	for s in ns:
		var i: int = ix[S[s]]
		var paid := spend[c * ns + s] * (1.0 - cash[c]) / spend0[c * ns + s]
		var works := 1.0
		if paid > 1.0: works = capacity(c)   # a weak state loses part of every new programme
		z[at + i] += (log(maxf(0.02, 1.0 + (paid - 1.0) * works)) - z[at + i]) / WEAR[s]
	# Conditions: each moves toward where its causes lead.
	var t := PackedFloat64Array(); t.resize(nv)
	var able := capacity(c)
	for i in nv: t[i] = push[at + i] * able + climb[i] * month / 12.0
	if catching > 0.0: _catch_up(c, t)
	for k in l_to.size(): t[l_to[k]] += l_w[k] * z[at + l_from[k]]
	for i in nv:
		if pace[i] > 0.0 and not is_nan(z0[at + i]): z[at + i] += (t[i] - z[at + i]) * pace[i]
	# Output: the lasting level follows conditions slowly, demand moves it around that.
	var out_i: int = ix["output"]
	var closing := (t[out_i] - z[at + out_i]) / 600.0      # two percent of the distance a year, the usual finding on convergence
	var rich := gdp[c] * 1000.0 / maxf(0.001, pop[c])
	var ahead := 1.3 + clampf(2.0 * log(maxf(1.0, 85000.0 / maxf(300.0, rich))) * 0.35, 0.0, 3.5)   # catching up: fast where income is low, over where it is high
	trend[c] += (ahead - trend[c]) / 240.0
	z[at + out_i] += closing
	var ex := extra(c) - tax[c]
	var impulse := ex - joy[c]
	joy[c] += impulse / 12.0
	var abroad := 0.0
	for b: Array in buyers[c]: abroad += float(b[1]) * (g_last[b[0]] - trend[b[0]])
	var fear := risk(c)
	gap[c] += (-gap[c] / 14.0) + 0.5 * impulse / 12.0 + 0.25 * abroad / 12.0 - 0.18 * fear / 12.0 + (rng.randfn(0.0, 0.28) if noise else 0.0)
	var potential := trend[c] / 12.0 + closing * 100.0
	var young := (births[c] - 2.1)
	old[c] += (clampf(38.0 - births[c] * 9.0, 2.5, 34.0) - old[c]) / 420.0      # the age pyramid catches up with births
	var heads := 0.55 * young / 12.0 - maxf(0.0, old[c] - 12.0) * 0.03 / 12.0
	var was := gap[c]
	growth_now[c] = trend[c] + closing * 1200.0 - was / 14.0 * 12.0 + 0.5 * impulse + 0.25 * abroad
	gdp[c] *= 1.0 + (potential + (impulse * 0.5 - gap[c] / 14.0) / 12.0) / 100.0
	pop[c] *= 1.0 + heads / 100.0
	drift[c] += trend[c] / 1200.0 - heads / 100.0
	z[at + g_i] = z[at + out_i] + gap[c] / 100.0 + drift[c]
	# Prices: expectations follow what people see; faster where nobody trusts the bank.
	infl[c] += ((hope[c] + 0.35 * gap[c]) - infl[c]) / 6.0
	hope[c] += (lerpf(infl[c], infl0[c], 0.5) - hope[c]) / 18.0
	z[at + ix["dear"]] = (infl[c] - infl0[c]) / 30.0
	z[at + ix["jobless"]] += (-0.06 * gap[c] - z[at + ix["jobless"]]) / 5.0
	# Money: everything in one sum.
	rate[c] += (rates0[c] + fear - rate[c]) / 60.0
	var start_b := bal_start(c)
	bal[c] = start_b - ex + 0.35 * gap[c] - (debt[c] * rate[c] - debt0[c] * rates0[c]) / 100.0
	# What nobody lends cannot be spent. The state pays less for everything, and every service feels it. Past a point it settles with its lenders.
	var all := 0.0
	for s in ns: all += spend[c * ns + s]
	var lent := maxf(0.0, 4.0 - fear) * 3.0 + maxf(0.0, -start_b)
	cash[c] += (clampf((-bal[c] - lent) / maxf(1.0, all), 0.0, 0.8) - cash[c]) / 6.0
	bal[c] += cash[c] * all
	if debt[c] > maxf(150.0, debt0[c] + 90.0): debt[c] *= 0.65; gap[c] -= 4.0; settled += 1
	var wider := (growth_now[c] + clampf(infl[c], -2.0, 12.0)) / 1200.0
	var usual := (trend[c] + clampf(infl0[c], -2.0, 12.0)) / 1200.0
	debt[c] = (debt[c] - (bal[c] - start_b) / 12.0) / (1.0 + wider - usual)
	opinion(c)
	if due[c] >= 0:
		due[c] -= 1
		if due[c] < 0:
			due[c] = term[c]
			if rng.randf() > 1.0 / (1.0 + exp(-(felt[c] * 9.0 + 0.1))): new_government(c)
var _b0: PackedFloat64Array
func bal_start(c: int) -> float:
	if _b0.size() != n: _b0 = bal.duplicate()
	return _b0[c]


func risk(c: int) -> float:
	var wide := maxf(0.0, bal_start(c) - 1.0 - bal[c])
	var deep := maxf(0.0, debt[c] - maxf(60.0, debt0[c])) / 30.0
	return 0.25 * wide + deep


## People judge what changed for them lately against what they have got used to, not the level, and not what a decision claims.
func opinion(c: int) -> void:
	var at := c * nv
	var life := 1.2 * z[at + ix["income"]] - 0.8 * z[at + ix["jobless"]] - 2.0 * z[at + ix["dear"]] - 0.25 * z[at + ix["homicides"]] - 0.2 * z[at + ix["child_deaths"]] - 0.25 * z[at + ix["poverty"]] \
		- 0.15 * z[at + ix["housing"]] + 0.15 * z[at + ix["power"]] + 0.2 * z[at + ix["integrity"]] - 0.08 * z[at + ix["fighting"]] + 0.2 * z[at + ix["freedom"]] * (1.0 - lean[c * 2 + 1]) - 0.05 * maxf(0.0, tax[c])
	felt[c] = life - trust[c]
	trust[c] += felt[c] / 48.0
	z[at + ix["trust"]] = felt[c]


func new_government(c: int) -> void:
	changed += 1
	lean[c * 2] = clampf(-lean[c * 2] + rng.randfn(0.0, 0.3), -1.0, 1.0)
	lean[c * 2 + 1] = clampf(-lean[c * 2 + 1] + rng.randfn(0.0, 0.3), -1.0, 1.0)
	trust[c] += felt[c] * 0.5
	for id: String in (force[c] as Dictionary).keys():   # what it does not believe in goes
		if taste(c, id) < -0.45: repeal(c, id)


# --- Governments ---------------------------------------------------------------------------

## What a government in office thinks of an instrument as such: money spent by the state, and order bought with freedom.
func taste(c: int, id: String) -> float:
	var s := -lean[c * 2] * (0.5 if inst[id]["kind"] == "programme" else 0.1)
	match id:
		"curfew", "police": s += lean[c * 2 + 1] * 0.8
		"free_press", "open_books": s -= lean[c * 2 + 1] * 0.6
		"cash": s -= lean[c * 2] * 0.4
	return s


## How grave something is here, 0 where it is as good as anywhere: distance to a good level, and how far it has slid.
func need(c: int, k: String) -> float:
	var i: int = ix[k]
	if is_nan(z0[c * nv + i]): return 0.0
	var good: float = GOOD[k]
	var dir := -1.0 if k in ["child_deaths", "homicides", "poverty", "housing", "road_deaths", "idle_youth", "dust", "fighting"] else 1.0
	return maxf(0.0, dir * (to_z(kind[i], good) - z0[c * nv + i] - z[c * nv + i])) + maxf(0.0, -dir * z[c * nv + i])
const GOOD := {"child_deaths": 5.0, "schooling": 98.0, "homicides": 1.0, "power": 99.5, "poverty": 1.0, "integrity": 80.0, "freedom": 85.0, "order": 75.0, "dust": 8.0, "road_deaths": 4.0, "idle_youth": 8.0, "fighting": 0.0, "housing": 2.0}


## A twelfth of the governments review what they do each month: what is worst here, what would help, what it costs, what they believe in.
func govern() -> void:
	for c in n:
		if (c + month) % 12 != 0: continue
		if foresee:
			if by_agenda: agenda(c)
			else: weigh(c)
			continue
		var best := ""
		var top := 0.28
		var broke := risk(c)
		for id: String in inst:
			if (force[c] as Dictionary).has(id): continue
			var spec: Dictionary = inst[id]
			var cost := float(spec.get("per", 0.0))
			var u := 0.35 * need(c, spec["for"]) * capacity(c) * weight(c, spec["for"]) + taste(c, id) - cost * (0.25 + 0.5 * broke + maxf(0.0, lean[c * 2]) * 0.3)
			if u > top: top = u; best = id
		if best != "":
			enact(c, best)
			taken[best] = int(taken.get(best, 0)) + 1
		elif broke > 2.5:   # savings start with what it believes in least
			var worst := ""
			var low := INF
			for id: String in force[c]:
				if inst[id].has("per") and taste(c, id) + 0.3 * need(c, inst[id]["for"]) < low: low = taste(c, id) + 0.3 * need(c, inst[id]["for"]); worst = id
			if worst != "": repeal(c, worst)
			else: tax[c] += 0.5


func weight(c: int, k: String) -> float:
	match k:
		"freedom": return 0.3 if due[c] < 0 else 0.8
		"order", "homicides": return 1.0 + 0.5 * lean[c * 2 + 1]
		"poverty": return 1.0 - 0.4 * lean[c * 2]
	return 0.8


# --- The same with a forecast ------------------------------------------------------------------

var foresee := false
const KEEP := ["gdp", "pop", "old", "gap", "infl", "hope", "debt", "rate", "bal", "trend", "drift", "cash", "trust", "felt", "joy"]

## What a country looks like in some years if this instrument is in force, and nothing else changes: [conditions, trust felt, risk]. The same rules as the game.
func ahead_of(c: int, id: String, months := 24) -> Array:
	var was_z := z.slice(c * nv, c * nv + nv); var was_push := push.slice(c * nv, c * nv + nv); var was_spend := spend.slice(c * S.size(), (c + 1) * S.size())
	var was := KEEP.map(func(k: String) -> float: return get(k)[c])
	var m0 := month; var luck := noise; var d0 := due[c]; var s0 := settled
	noise = false; due[c] = -1
	if id != "": enact(c, id)
	for i in months:
		country(c)
		month += 1
	var out := [z.slice(c * nv, c * nv + nv), felt[c] + trust[c], risk(c)]
	if id != "": (force[c] as Dictionary).erase(id)
	for i in nv: z[c * nv + i] = was_z[i]; push[c * nv + i] = was_push[i]
	for s in S.size(): spend[c * S.size() + s] = was_spend[s]
	for i in KEEP.size():
		var a: PackedFloat64Array = get(KEEP[i]); a[c] = was[i]; set(KEEP[i], a)
	month = m0; noise = luck; due[c] = d0; settled = s0
	return out


## One forecast for all, different judgement: what its voters would feel, what the country lacks, what it believes in, what it can pay.
func weigh(c: int) -> void:
	var list := []
	for id: String in inst:
		if not (force[c] as Dictionary).has(id): list.append([need(c, inst[id]["for"]) * weight(c, inst[id]["for"]) + taste(c, id), id])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var base := ahead_of(c, "")
	var best := ""; var top := 0.06
	for x: Array in list.slice(0, 4):
		var f := ahead_of(c, x[1])
		var u := 1.2 * (float(f[1]) - float(base[1])) * (1.0 if due[c] >= 0 else 0.4) - 0.5 * (float(f[2]) - float(base[2])) + 0.25 * taste(c, x[1])
		for k: String in GOOD:
			var i: int = ix[k]
			if is_nan(z0[c * nv + i]) or need(c, k) <= 0.0: continue
			var dir := -1.0 if k in ["child_deaths", "homicides", "poverty", "housing", "road_deaths", "idle_youth", "dust", "fighting"] else 1.0
			u += weight(c, k) * 0.5 * dir * (f[0][i] - base[0][i])
		if u > top: top = u; best = x[1]
	if best != "":
		enact(c, best)
		taken[best] = int(taken.get(best, 0)) + 1


# --- Third way, the one proposed: first what is on the table, then a forecast among what could help with it ----------------------

var by_agenda := false
## What an instrument costs those who lose by it, as trust: drivers, owners, officials who took money, people kept at home. D: judgement. In the real design it comes from the population table.
const LOSE := {"open_books": 0.05, "free_press": 0.05, "curfew": 0.06, "clean_air": 0.04, "speed_limit": 0.02, "inspectors": 0.03}

func helps(id: String, k: String) -> bool:
	var spec: Dictionary = inst[id]
	if spec["for"] == k or (spec.get("push", {}) as Dictionary).has(k): return true
	for i in l_to.size():
		if spec.has("on") and v[l_from[i]] == spec["on"] and v[l_to[i]] == k and absf(l_w[i]) >= 0.1: return true
	return false


## The gravest matters are likelier to be taken up, none is certain to be. Then: what helps with it here, by forecast over a term; minus what it costs; and no one does what would bring them down or what nobody lends for.
func agenda(c: int) -> void:
	var all := 0.0; var s := {}
	for k: String in GOOD:
		var x := pow(need(c, k) * weight(c, k), 2.0)
		if x > 0.02: s[k] = x; all += x
	if s.is_empty(): return
	var r := rng.randf() * all; var matter := ""
	for k: String in s:
		r -= s[k]; matter = k
		if r <= 0.0: break
	tabled[matter] = int(tabled.get(matter, 0)) + 1
	var months := 48
	var base := ahead_of(c, "", months)
	var i: int = ix[matter]
	var dir := -1.0 if matter in ["child_deaths", "homicides", "poverty", "housing", "road_deaths", "idle_youth", "dust", "fighting"] else 1.0
	var best := ""; var top := 0.02
	for id: String in inst:
		if (force[c] as Dictionary).has(id) or not helps(id, matter): continue
		var f := ahead_of(c, id, months)
		var risky := float(f[2]) - float(base[2])
		var like := float(f[1]) - float(base[1])
		if risky > 1.2 - 0.25 * float(base[2]): continue
		var u: float = 0.6 * dir * (f[0][i] - base[0][i]) * sqrt(float(s[matter])) + 0.25 * taste(c, id) + (0.8 if due[c] >= 0 else 0.3) * like - 0.25 * risky - float(LOSE.get(id, 0.0))
		if u > top: top = u; best = id
	if best != "":
		enact(c, best)
		taken[best] = int(taken.get(best, 0)) + 1
var tabled := {}


# --- Catching up and luck, added after the replay of 2000 to 2018 showed countries moving far too alike ----------------

var catching := 0.0        ## one number for every condition: how far the long-run level is drawn to what is usual for countries of this income
var walk := 0.0            ## one number: the monthly walk of all that no link explains
var hidden: PackedFloat64Array
var usual: PackedFloat64Array

func _catch_up(c: int, t: PackedFloat64Array) -> void:
	if usual.is_empty(): _usual()
	for i in nv:
		if pace[i] <= 0.0 or is_nan(z0[c * nv + i]): continue
		if noise: hidden[c * nv + i] += rng.randfn(0.0, walk)
		t[i] += catching * (usual[c * nv + i] - z0[c * nv + i] + climb[i] * month / 12.0 - z[c * nv + i]) + hidden[c * nv + i]


## A straight line through all countries: condition against income, at the start.
func _usual() -> void:
	usual.resize(n * nv); usual.fill(0.0); hidden.resize(n * nv); hidden.fill(0.0)
	for i in nv:
		var s := [0.0, 0.0, 0.0, 0.0, 0.0]
		for c in n:
			if is_nan(z0[c * nv + i]): continue
			var x := log(maxf(0.1, gdp[c] * 1000.0 / maxf(0.001, pop[c]))); var y := z0[c * nv + i]
			s[0] += 1.0; s[1] += x; s[2] += y; s[3] += x * x; s[4] += x * y
		var b: float = (s[0] * s[4] - s[1] * s[2]) / maxf(1e-9, s[0] * s[3] - s[1] * s[1])
		for c in n: usual[c * nv + i] = (s[2] - b * s[1]) / maxf(1.0, s[0]) + b * log(maxf(0.1, gdp[c] * 1000.0 / maxf(0.001, pop[c])))
