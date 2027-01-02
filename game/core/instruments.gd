class_name CoreInstruments
extends RefCounted
## Laws in force: the only way in. A law says what shall be (who, what, how much); staff, money and the reach of the state decide month by month what comes of it.
## The same law again adds nothing, because it says what is already law. Adding is `change` with an amount: what is added is real, and so is its effect.

const S := preload("res://core/state.gd")
const Data := preload("res://core/tables.gd")
# What the laws in force ask for in a month, all as money or places a year.
const O_PLACES := 0          ## places in health, schools, safety; goods and buildings go with the place
const O_ROADS := 3
const O_GIVE := 4           ## money for each kind of household
const O_PAY_TAX := 14        ## share of pay, added for each kind of household
const O_TAX := 24            ## profit, goods, imports, tobacco (share of its price)
const O_MEALS := 28          ## worth of meals for each kind of household
const O_RUN := 38            ## running costs: offices that pay out, inspectors
const O_COVER := 39          ## share of pupils with a meal
const O_OBEY := 40           ## share who stop: smoking, unused, child work
const O_RESEARCH := 43       ## money for research
const O_COIN := 44           ## part of output to be paid with new money; below nothing: never, not even when nobody lends
const O_SIZE := 45

const START_UP := 0.75       ## years until most of those entitled are registered (D: cash programmes take one to two years)
const OFFICE_COST := 0.06    ## cost of paying out, of what is paid (Grosh and others 2008: 8 to 10 percent where means are checked, less where not)
const WILLING := 0.25        ## share who obey a ban that nobody checks (D)
const WATCHED := 1500.0      ## people among whom one inspector halves what is done in hiding (D; drink under prohibition in America fell to a third at first, later to two thirds: Miron and Zwiebel 1991)
const MEAL := 1.2            ## dollars for a school meal at the prices of the United States, food and cooking (C: about 1 to 4 in published programmes, WFP 2022); 200 days a year
const SPLIT := 0.4           ## a working child brings this part of what an adult of the same home earns (D)


## Takes a law as written. Returns {id} and, if it says nothing new, {same: true}; {amends: true} if it puts a new amount on a law in force; or {unknown, missing}: then nothing
## has happened. `uncounted`: understood but not carried out until a share is given.
static func propose(l: CoreState.Land, law: Dictionary, month: int) -> Dictionary:
	var c := check(l, law)
	if not (c["unknown"] as Array).is_empty() or not (c["missing"] as Array).is_empty(): return c
	var key := matter(law)
	for old: Dictionary in l.laws:
		if old["until"] >= 0 and old["until"] <= month or old["key"] != key: continue
		if old["law"].get("amount") == law.get("amount") and old["law"].get("inspectors") == law.get("inspectors") and old["law"].get("share") == law.get("share") and law.get("until") == null and law.get("from") == null: return {"id": old["id"], "same": true, "uncounted": old["uncounted"]}
		for k: String in ["amount", "inspectors", "share"]:
			if law.has(k): old["law"][k] = law[k].duplicate() if law[k] is Dictionary else law[k]
		if law.has("share"): old["uncounted"] = []
		if law.has("until"): old["until"] = month + int(law["until"])
		return {"id": old["id"], "amends": true, "uncounted": old["uncounted"]}
	var from := month + int(law.get("from", 0))
	l.laws.append({"id": l.next, "key": key, "law": law.duplicate(true), "since": from, "until": month + int(law["until"]) if law.has("until") else -1, "cover": 0.0, "uncounted": c["uncounted"], "costs": 0.0, "reached": 0.0})
	l.next += 1
	return {"id": l.next - 1, "uncounted": c["uncounted"]}


## {"add": {...}} on top of what is law, {"set": {...}} instead of it, for amount (a number in the law's own unit) and inspectors; {"end": months}.
static func change(l: CoreState.Land, id: int, how: Dictionary, month: int) -> Dictionary:
	for old: Dictionary in l.laws:
		if old["id"] != id or (old["until"] >= 0 and old["until"] <= month): continue
		var odd := []; var new: Dictionary = old["law"].duplicate(true); var end: int = old["until"]; var counted := false
		for k: String in how:
			if k == "end" and number(how[k]) and how[k] >= 0: end = month + int(how[k]); continue
			if k not in ["add", "set"] or not how[k] is Dictionary: odd.append(k); continue
			for a: String in how[k]:
				var v: Variant = how[k][a]
				if not number(v): odd.append("%s: %s" % [a, v]); continue
				if a == "amount" and new.has("amount"):
					new["amount"]["value"] = float(v) + (float(new["amount"]["value"]) if k == "add" else 0.0)
					if new["act"] == "give" and new["amount"]["value"] < 0.0: odd.append("amount: less than nothing (that is a tax)")
				elif a == "inspectors" and new["act"] == "forbid": new["inspectors"] = maxf(0.0, float(v) + (float(new.get("inspectors", 0.0)) if k == "add" else 0.0))
				elif a == "share" and k == "set" and v >= 0 and v <= 1: new["share"] = float(v); counted = true
				else: odd.append(a)
		if not odd.is_empty(): return {"unknown": odd}      # all of it or nothing
		old["law"] = new; old["until"] = end
		if counted: old["uncounted"] = []
		return {"id": id}
	return {"unknown": ["law %d" % id]}


## A number that can be meant: no text, and not more than a thousand times everything that is made on earth in a year, in dollars.
static func number(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(v) and absf(v) <= 1e17


## What two laws must share to be about the same thing: everything but how much, when, and the words.
static func matter(law: Dictionary) -> String:
	var d := law.duplicate(true)
	for k: String in ["amount", "inspectors", "share", "from", "until"] + Data.acts["kept_unread"]: d.erase(k)
	return JSON.stringify(_plain(d), "", true)


static func _plain(v: Variant) -> Variant:       # 14 and 14.0 are the same number
	if v is int: return float(v)
	if v is Array: return (v as Array).map(_plain)
	if v is Dictionary:
		var d := {}
		for k: Variant in v: d[k] = _plain(v[k])
		return d
	return v


## What the core cannot carry out, by name: `unknown` is not in the list of acts, `missing` has to be said, `uncounted` is understood but no figure says how many.
static func check(l: CoreState.Land, law: Dictionary) -> Dictionary:
	var unknown := []; var missing := []; var uncounted := []
	var spec: Variant = Data.acts["acts"].get(str(law.get("act", "")))
	if spec == null: return {"unknown": ["act: " + str(law.get("act", ""))], "missing": [], "uncounted": []}
	var takes: Dictionary = spec["arguments"]
	for k: String in law:
		if k == "act" or k in Data.acts["kept_unread"]: continue
		if k == "who":
			if spec["who"] is bool and not spec["who"]: unknown.append("who"); continue
			if not law["who"] is Dictionary: unknown.append("who: %s" % str(law["who"])); continue
			for w: String in law["who"]:
				if not Data.acts["who"].has(w) or (spec["who"] is Array and w not in spec["who"]): unknown.append("who." + w); continue
				var t: Dictionary = Data.acts["who"][w]; var v: Variant = law["who"][w]
				if t["type"] == "one of" and v not in t["values"]: unknown.append("who.%s: %s" % [w, v])
				elif t["type"] == "amount" and (not v is Dictionary or v.get("unit") not in t["units"] or not number(v.get("value"))): unknown.append("who.%s: %s" % [w, v])
				elif t["type"] == "range" and (not v is Array or (v as Array).size() != 2 or not number(v[0]) or not number(v[1]) or v[0] > v[1]): unknown.append("who.%s: %s" % [w, v])
				elif t["type"] == "yes" and not v is bool: unknown.append("who.%s: %s" % [w, v])
			continue
		if Data.acts["common"].has(k):
			if k == "only_if":
				for c: Variant in law[k] if law[k] is Array else [law[k]]:
					if not c is Dictionary or c.get("figure") not in Data.acts["figures"] or c.get("is") not in ["above", "below"] or not number(c.get("value")): unknown.append("only_if: %s" % str(c.get("figure", c) if c is Dictionary else c))
				if law[k] is Dictionary: unknown.append("only_if: a list is needed")
			elif not number(law[k]) or law[k] < 0 or (k == "share" and law[k] > 1): unknown.append("%s: %s" % [k, law[k]])
			continue
		if not takes.has(k): unknown.append(k); continue
		var a: Dictionary = takes[k]; var v: Variant = law[k]
		if a["type"] == "one of" and v not in a["values"]: unknown.append("%s: %s" % [k, v])
		elif a["type"] == "amount":
			if not v is Dictionary or v.get("value") == null: missing.append(k + ".value")
			elif not number(v["value"]): unknown.append("%s.value: %s" % [k, v["value"]])
			elif v.get("unit") not in a["units"]: unknown.append("%s.unit: %s" % [k, v.get("unit")])
			elif law["act"] == "give" and float(v["value"]) < 0.0: unknown.append(k + ".value: less than nothing (that is a tax)")
			elif not _fits(law, v["unit"]): unknown.append("%s.unit: %s" % [k, v["unit"]])
		elif a["type"] == "number" and (not number(v) or v < 0): unknown.append("%s: %s" % [k, v])
	for k: String in takes:
		if takes[k]["needed"] and not law.has(k): missing.append(k)
	if law.get("act") == "forbid" and law.get("what") in ["smoking", "child work"] and not law.has("share") and not l.known("smoking" if law["what"] == "smoking" else "child_work"): uncounted.append("what: %s, share of people who do it" % law["what"])
	if law.get("act") == "tax" and law.get("on") == "tobacco" and not law.has("share") and not l.known("smoking"): uncounted.append("on: tobacco, share of people who smoke")
	return {"unknown": unknown, "missing": missing, "uncounted": uncounted}


static func _fits(law: Dictionary, unit: String) -> bool:
	match str(law["act"]):
		"provide": return unit in {"roads": ["dollars a year", "percent"], "research": ["dollars a year", "percent"], "meals": ["meals a day"]}.get(law.get("service"), ["places", "dollars a year", "percent"])
		"tax": return (unit == "percent of price") == (law.get("on") == "tobacco")
	return true


## How many of each kind of household are meant, as heads. Income is what a person lives on without the gifts of this law, spread within each fifth.
static func meant(l: CoreState.Land, who: Dictionary, month: int, without: PackedFloat64Array) -> PackedFloat64Array:
	var x := l.x; var out := PackedFloat64Array(); out.resize(S.HOMES); var f := float(month % CorePeople.SHIFT) / CorePeople.SHIFT
	var age: Array = who.get("age", [0, 200]); var school: bool = who.get("pupils", false); var years := l.level(7)
	if not who.has("age") and not school:
		for h in S.HOMES: out[h] = x[S.NOW + h]
	else:
		for k in S.AGES:
			var a := (k - 1 + f) * 5.0 if k > 0 else 0.0; var wide := 5.0 if k > 0 else maxf(1e-9, f * 5.0)
			var part := clampf((float(age[1]) + 1.0 - a) / wide, 0.0, 1.0) - clampf((float(age[0]) - a) / wide, 0.0, 1.0)
			if k == S.AGES - 1 and float(age[1]) >= 100.0: part = 1.0 - clampf((float(age[0]) - a) / wide, 0.0, 1.0)
			if school: part *= CorePeople.at_school(a + 2.5, years) if k >= 1 and k <= 7 and a + 2.5 >= 5.0 else 0.0
			if part > 0.0:
				for h in S.HOMES: out[h] += x[k * S.HOMES + h] * part
	if who.has("place"):
		for s in 5: out[s * 2 + (0 if who["place"] == "town" else 1)] = 0.0
	for side: String in ["income_below", "income_above"]:
		if not who.has(side): continue
		var line := line_of(l, who[side])
		for h in S.HOMES:
			if out[h] <= 0.0: continue
			var share := CoreLenders.normal(log(maxf(1e-9, line) / maxf(1e-9, (x[S.LIVING + h] - without[h]) * 1e6 * l.p[CoreState.at["survey"]] / x[S.NOW + h])) / l.p[CoreState.at["spread"] + h])
			out[h] *= share if side == "income_below" else 1.0 - share
	return out


## A line of income as dollars of the country a year. Dollars a day are meant as buying power in the United States in 2021, like the poverty line.
static func line_of(l: CoreState.Land, a: Dictionary) -> float:
	if a["unit"] == "dollars a day": return float(a["value"]) * 365.0 * 1.2 / l.p[CoreState.at["ppp"]] / l.buys()
	var all := 0.0
	for h in S.HOMES: all += l.x[S.LIVING + h]
	return float(a["value"]) * 0.01 * all * 1e6 * l.p[CoreState.at["survey"]] / l.x[S.NOW + S.N_POP]


static func in_force(law: Dictionary, month: int) -> bool:
	return month >= law["since"] and (law["until"] < 0 or month < law["until"]) and (law["uncounted"] as Array).is_empty()


## Adds up what all laws in force ask for this month. `dt` moves registration on.
static func orders(l: CoreState.Land, month: int, dt: float) -> PackedFloat64Array:
	var o := PackedFloat64Array(); o.resize(O_SIZE)
	if l.laws.is_empty(): return o
	var x := l.x; var p := l.p; var at := CoreState.at; var n := S.NOW; var reach := x[n + S.N_REACH]; var pay := x[n + S.N_PAY]
	for law: Dictionary in l.laws:
		var d: Dictionary = law["law"]; var on := in_force(law, month)
		if on and d.has("only_if"): on = _holds(l, d["only_if"])
		if not on:
			law["cover"] *= exp(-dt / 0.25); law["costs"] = 0.0; law["reached"] = 0.0      # what is not law any more is not paid
			continue
		law["cover"] += (1.0 - law["cover"]) * (1.0 - exp(-dt / START_UP))
		var v := float((d.get("amount", {"value": 0.0}) as Dictionary)["value"]); var unit: String = (d.get("amount", {"unit": ""}) as Dictionary).get("unit", ""); var part: float = d.get("share", 1.0)
		match str(d["act"]):
			"give":
				var got: PackedFloat64Array = law.get("gave", PackedFloat64Array()); if got.size() != S.HOMES: got = PackedFloat64Array(); got.resize(S.HOMES)
				var heads := meant(l, d.get("who", {}), month, got); var each := v * 12e-6 if unit == "dollars a month" else v * 0.01 * pay
				var sum := 0.0; var count := 0.0
				for h in S.HOMES: var who: float = heads[h] * part * law["cover"] * reach; var m: float = who * each; o[O_GIVE + h] += m; got[h] = m; sum += m; count += who
				law["gave"] = got; law["reached"] = count; law["costs"] = sum * (1.0 + OFFICE_COST); o[O_RUN] += sum * OFFICE_COST
			"tax":
				var on_what: String = d["on"]
				if on_what == "pay":
					var all := PackedFloat64Array(); all.resize(S.HOMES); var heads := meant(l, d.get("who", {}), month, all)
					for h in S.HOMES: o[O_PAY_TAX + h] += v * 0.01 * part * (heads[h] / x[n + h] if x[n + h] > 0.0 else 0.0)
				else: o[O_TAX + ["profit", "goods", "imports", "tobacco"].find(on_what)] += v * 0.01 * part
			"provide":
				var s := ["health", "schools", "safety"].find(d["service"])
				if s >= 0:
					var each: float = p[int(at[CoreServices.NAMES[s]])] * pay; var goods := p[at["goods"] + s]; var build := p[at["build"] + s]
					var places := v
					if unit == "percent": places = v * 0.01 * p[at["staff_need"] + s] * CoreServices.need(l, s)
					elif unit == "dollars a year": places = v * 1e-6 / (each * (1.0 + goods + build))
					o[O_PLACES + s] += places
					law["costs"] = places * each * (1.0 + goods + build); law["reached"] = places
				elif d["service"] == "research":
					var m := maxf(0.0, v * 1e-6) if unit == "dollars a year" else maxf(0.0, v) * 0.01 * p[at["research"]] * x[n + S.N_OUTPUT]
					o[O_RESEARCH] += m; law["costs"] = m; law["reached"] = m / pay
				elif d["service"] == "roads":
					var m := v * 1e-6 if unit == "dollars a year" else v * 0.01 * p[at["give"] + 3] * p[at["output0"]] * _index(l)
					o[O_ROADS] += m; law["costs"] = m
				else:
					var who: Dictionary = (d.get("who", {}) as Dictionary).duplicate(); who["pupils"] = true
					var got: PackedFloat64Array = law.get("gave", PackedFloat64Array()); if got.size() != S.HOMES: got = PackedFloat64Array(); got.resize(S.HOMES)
					var heads := meant(l, who, month, got); var sum := 0.0; var count := 0.0
					for h in S.HOMES: var c: float = heads[h] * part * law["cover"] * reach; var m: float = c * v * MEAL * 200e-6 / p[at["ppp"]]; o[O_MEALS + h] += m; got[h] = m; sum += m; count += c
					law["gave"] = got; o[O_COVER] += count / maxf(1e-9, x[n + S.N_PUPILS]); law["reached"] = count; law["costs"] = sum
			"print":
				if v <= 0.0: o[O_COIN] = -1.0
				elif o[O_COIN] >= 0.0: o[O_COIN] += v * 0.01
				law["costs"] = 0.0
			"forbid":
				var i := 0 if d["what"] == "smoking" else 2; var doers: float = part * (1.0 if d.has("share") else p[at["habits"] + i]) * (x[n + S.N_POP] if i == 0 else 1.0)
				if i == 2:
					var kids := 0.0
					for h in S.HOMES: kids += x[n + S.N_KIDS + h] * 0.66      # those of 5 to 14
					doers *= kids
				var staff := maxf(0.0, float(d.get("inspectors", 0.0)))
				o[O_OBEY + i] = 1.0 - (1.0 - o[O_OBEY + i]) * (1.0 - WILLING) / (1.0 + staff * reach * WATCHED / maxf(1.0, doers))      # the last ones are the hardest to find
				law["costs"] = staff * pay * 1.5; o[O_RUN] += law["costs"]; law["reached"] = doers * (1.0 - x[S.HABIT + i])
	var sum := maxf(0.0, o[O_ROADS]) + o[O_RUN]
	for h in S.HOMES: sum += o[O_GIVE + h] + o[O_MEALS + h]
	for s in S.SERVED:      # nobody can cut more than there is
		var there := p[at["staff_need"] + s] * CoreServices.need(l, s); var each := p[int(at[CoreServices.NAMES[s]])] * pay
		o[O_PLACES + s] = maxf(o[O_PLACES + s], -there); sum += maxf(0.0, o[O_PLACES + s]) * each * (1.0 + p[at["goods"] + s] + p[at["build"] + s])
	if sum > x[n + S.N_OUTPUT]: x[S.PAID] = minf(x[S.PAID], x[n + S.N_OUTPUT] / sum)      # nobody can hand out more in a year than is made in one
	o[O_COVER] = minf(1.0, o[O_COVER])
	return o


## Budget lines of present law follow heads and pay.
static func _index(l: CoreState.Land) -> float:
	var b: int = CoreState.at["base"]
	return l.x[S.NOW + S.N_POP] * l.x[S.NOW + S.N_PAY] / (l.p[b + S.N_POP] * l.p[b + S.N_PAY])


static func _holds(l: CoreState.Land, list: Array) -> bool:
	for c: Dictionary in list:
		var v: Variant = l.figure(c["figure"])
		if v == null or (float(v) > float(c["value"])) != (c["is"] == "above"): return false
	return true
