extends SceneTree
## Investigation only. MODE [COUNTRY...]
var d: CountryData
var content: Dictionary

func _init() -> void:
	d = CountryData.load_file()
	content = d.content()
	var a := Array(OS.get_cmdline_user_args())
	call(a[0], a.slice(1))
	quit()

func game(id: String, sd := 11, quiet := true) -> Sim:
	var c := content.duplicate()
	if quiet: c["events"] = {}
	var g := Sim.new(d.countries, c)
	g.new_game(id, sd)
	if quiet: g.s["desk"] = []
	return g

func month(g: Sim) -> void:
	g.end_month()
	if not g.s["over"].is_empty(): g.continue_as_successor()

const GOOD := {"homicides": 0.5, "battle_deaths": 0.0, "unsentenced": 5.0, "extreme_poverty": 0.0, "gini": 27.0, "doctors": 45.0, "child_deaths": 3.0, "literacy": 99.5, "youth_idle": 6.0, "electricity": 100.0, "water": 100.0, "internet": 99.0, "dust": 7.0, "emissions": 1.0, "smoking": 8.0, "road_deaths": 2.0, "women_mps": 50.0, "bribery": 1.0, "household_credit": 30.0, "slums": 0.0, "disaster_deaths": 0.0}

## Solve every living problem overnight and look at the figures ten years later.
func solve(ids: Array) -> void:
	for id: String in ids:
		var g := game(id)
		var h := game(id)
		var n := 0
		for k: String in GOOD:
			if h.s["life"]["v"].has(k):
				h.s["life"]["v"][k] = GOOD[k]
				n += 1
		var most := 0.0
		for t in 120:
			h.rng.state = g.rng.state
			month(g)
			month(h)
			for m: String in ["growth", "inflation", "unemployment", "approval", "stability", "integrity", "freedom", "debt", "pop"]: most = maxf(most, absf(float(g.me()[m]) - float(h.me()[m])))
		print("SOLVE %s: %d circumstances made perfect on day one; largest difference in any figure in ten years: %.4f" % [id, n, most])

## How far each problem can be reduced in ten years by everything meant for it, at every opportunity.
func cure(args: Array) -> void:
	var ids: Array = d.countries.keys()
	var probs: Dictionary = content["needs"]["problems"]
	var sev := {}
	for id: String in ids:
		if hash(id) % 3 != 0 and not id in ["DEU", "USA", "NGA", "IND", "BRA", "SAU"]: continue
		var g := game(id)
		var now := SimNeeds.survey(g)
		for p: String in probs: (sev.get_or_add(p, []) as Array).append([float(now[p][0]), id])
	var part := int(args[0])
	var i := 0
	for p: String in probs:
		i += 1
		if i % 4 != part: continue
		var list: Array = sev[p]
		list.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
		if float(list[0][0]) <= 0.0:
			print("CURE %-16s no sign published: never seen as a problem" % p)
			continue
		var id: String = list[int(list.filter(func(x: Array) -> bool: return x[0] > 0.3).size() / 2.0)][1]
		var g := game(id)
		var start := float(SimNeeds.survey(g)[p][0])
		var tools := []
		for kind: String in ["lever", "policy", "own", "project"]:
			for x: String in content["needs"]["fits"][kind]:
				var spec: Dictionary = content["needs"]["fits"][kind][x]
				if p in (spec.get("for", []) if kind in ["policy", "project"] else spec.get("up", {}).get("for", [])): tools.append([kind, x])
		for t in 120:
			for w: Array in tools:
				if w[0] == "lever":
					if t % 6 == 0 and SimLevers.at(g, w[1]) < 4: SimLevers.move(g, w[1], 1)
				elif t % 18 == 0 and not (w[0] == "project" and t > 0) and not w[1] in ["nuclear_weapons", "emergency", "emergency_powers", "basic_income"]:
					SimLife.decided(g, {"kind": w[0], "id": w[1], "way": "up"}, 1.0)
			g.s["flags"].erase("rescue")
			month(g)
		print("CURE %-16s %s: how bad %.2f -> %.2f after ten years of %d answers at every chance" % [p, id, start, float(SimNeeds.survey(g)[p][0]), tools.size()])

## For each decision: how its benefit varies over all countries, and whether it is larger where the problem is worse.
func match(args: Array) -> void:
	var rows := {}
	var n := 0
	for id: String in d.countries:
		n += 1
		if n % 2 != int(args[0]): continue
		var g := game(id)
		var now := SimNeeds.survey(g)
		for kind: Array in [["policies", "policy"], ["measures", "own"], ["levers", "lever"], ["projects", "project"]]:
			for x: String in g.content[kind[0]]:
				var it: Dictionary = g.content[kind[0]][x]
				var eff: Array = it["effects"] if it.has("effects") else it.get("up", {}).get("effects", [])
				var list: Array = SimNeeds.spec(g, kind[1], x, "up").get("for", [])
				if list.is_empty(): continue
				var bad := -1.0
				for p: String in list: bad = maxf(bad, float(now[p][0]))
				if bad < 0.0: continue
				var v := 0.0
				for f: Array in SimEffects.forecast(eff): v += maxf(0.0, float(f[1]) * float(Sim.BETTER.get(f[0], 1))) if f[0] in ["stability", "approval", "integrity", "freedom", "growth", "unemployment"] else 0.0
				if v > 0.0: (rows.get_or_add(kind[1] + ":" + x, []) as Array).append([bad, v])
	for k: String in rows:
		var r: Array = rows[k]
		var mx := 0.0
		var my := 0.0
		for q: Array in r:
			mx += q[0] / r.size()
			my += q[1] / r.size()
		var sxy := 0.0
		var sxx := 0.0
		var syy := 0.0
		for q: Array in r:
			sxy += (q[0] - mx) * (q[1] - my)
			sxx += pow(q[0] - mx, 2)
			syy += pow(q[1] - my, 2)
		var none: Array = r.filter(func(q: Array) -> bool: return q[0] <= 0.0)
		var worst: Array = r.filter(func(q: Array) -> bool: return q[0] >= 0.6)
		var mean := func(l: Array) -> float: return -1.0 if l.is_empty() else l.reduce(func(s: float, q: Array) -> float: return s + float(q[1]), 0.0) / l.size()
		print("MATCH %s|%d|%.3f|%.3f|%d|%.3f|%d" % [k, r.size(), sxy / sqrt(sxx * syy) if sxx * syy > 1e-9 else 0.0, mean.call(none), none.size(), mean.call(worst), worst.size()])

## One decision, once or whenever the rules allow it again. What is left of it, and what the repeats add.
func repeat(args: Array) -> void:
	var id: String = args[0]
	for x: Array in [["policy", "police_reform"], ["policy", "anti_corruption"], ["policy", "education"], ["policy", "health"], ["policy", "infrastructure"], ["policy", "digital_state"], ["policy", "media_freedom"], ["policy", "business_tax_cut"], ["policy", "cash_transfers"], ["own", "integration"], ["own", "cyber"], ["own", "lobbying"], ["own", "courts"], ["own", "minimum_wage"], ["own", "unions"], ["own", "equality"], ["own", "pension_age"], ["own", "privatise"], ["own", "roads"]]:
		var base := game(id)
		var once := game(id)
		var more := game(id)
		var it: Dictionary = once.content["policies"][x[1]] if x[0] == "policy" else once.content["measures"][x[1]]["up"]
		var eff: Array = it["effects"]
		var wait := int(it.get("cooldown", 18)) if x[0] == "policy" else 10
		var main := ""
		for e: Dictionary in eff:
			if e.has("shift") and e["m"] in ["stability", "integrity", "freedom", "growth", "approval", "balance", "unemployment"] and (main == "" or main == "balance"): main = e["m"]
		if main == "": main = "debt"
		var top1 := 0.0
		var topn := 0.0
		var end1 := 0.0
		var endn := 0.0
		var times := 0
		for t in 180:
			for g: Sim in [once, more]: g.rng.state = base.rng.state
			if t == 0 or (t < 120 and t % wait == 0):
				times += 1
				for g: Sim in ([once, more] if t == 0 else [more]): SimEffects.apply(g, eff, id, {}, it["title"])
			for g: Sim in [base, once, more]:
				g.s["flags"].erase("rescue")
				month(g)
			var a := float(once.me()[main]) - float(base.me()[main])
			var b := float(more.me()[main]) - float(base.me()[main])
			if absf(a) > absf(top1): top1 = a
			if absf(b) > absf(topn): topn = b
			end1 = a
			endn = b
		print("REPEAT %s %-18s %-10s once: peak %+.2f, after 15 years %+.2f | %2d times in 10 years: peak %+.2f, five years after the last %+.2f | peak x%.1f" % [id, x[1], main, top1, end1, times, topn, endn, topn / top1 if absf(top1) > 0.001 else 0.0])

## The limits on adding up: how often they bite, and how much they take away.
func caps(args: Array) -> void:
	for id: String in args:
		var g := game(id, 21, false)
		var hit := {}
		for t in 96:
			for x: Dictionary in SimCouncil.proposals(g).slice(0, 3): g.choose(x["p"])
			month(g)
			SimEffects.index_mods(g)
			for m: String in g.mods_by.get(id, {}):
				var sum := 0.0
				for mod: Dictionary in g.mods_by[id][m]: sum += float(mod["v"])
				var f := SimEconomy.diminish(g, id, m, sum)
				var h: Array = hit.get_or_add(m, [0, 0, 0.0, 0.0])
				h[0] += 1
				if f < 0.8: h[1] += 1
				h[2] += absf(sum) * (1.0 - f)
				h[3] = maxf(h[3], absf(sum))
		print("CAPS %s %s" % [id, ", ".join(hit.keys().map(func(m: String) -> String: return "%s: bites in %d%% of months, takes %.1f on average of sums up to %.1f" % [m, 100 * hit[m][1] / hit[m][0], hit[m][2] / hit[m][0], hit[m][3]]))])

## The same trouble in every country: how many different answers?
func answers(_args: Array) -> void:
	var g := game("NZL")
	for tr: Array in [["prices", {"inflation": 6.0}], ["jobs", {"growth": -4.0, "unemployment": 3.0}], ["budget", {"balance": -6.0}], ["order", {"stability": -25.0}]]:
		var got := {}
		var idle := 0
		for id: String in d.countries:
			if id == "NZL": continue
			var c: Dictionary = g.s["c"][id]
			var was := c.duplicate()
			for m: String in g.s["b"][id]:
				if c.has(m) and m in ["inflation", "growth", "unemployment", "balance", "stability", "debt"]: c[m] = float(g.s["b"][id][m])
			for m: String in tr[1]: c[m] = clampf(float(c[m]) + float(tr[1][m]), 1.0 if m == "stability" else -50.0, 200.0)
			var r := SimMinds.remedy(g, id, SimMinds.troubles(g, id))
			if r == "": idle += 1
			else: got[r] = int(got.get(r, 0)) + 1
			for m: String in was: c[m] = was[m]
		print("ANSWERS to the same trouble (%s): %s, nothing %d" % [tr[0], got, idle])

## Advice: does the same cabinet say the same in every country, and how often do five ministers agree?
func advice(_args: Array) -> void:
	var said := {}
	var distinct := [0, 0, 0, 0, 0, 0]
	var second := 0
	var cases := 0
	for id: String in ["DEU", "USA", "NGA", "IND", "BRA", "SAU", "UKR", "JPN", "EGY", "ETH"]:
		var g := game(id, 5, false)
		g.content = g.content.duplicate()
		for cab in 5:
			var leans := ["thrift", "growth", "people", "order", "rights"]
			for i in 5:
				var m := SimCabinet.at(g, SimCabinet.POSTS[i])
				m["lean"] = leans[(i + cab) % 5]
				m["name"] = "M%d%d" % [cab, i]
				m["skill"] = 60.0
				m["loyalty"] = 60.0
			for eid: String in content["events"]:
				var ev: Dictionary = content["events"][eid]
				if (ev.get("options", []) as Array).size() < 2 or ev.get("topic", "") == "": continue
				var out := SimCabinet.advice(g, eid, ev["topic"], ev["options"])
				cases += 1
				second += int(out.size() > 1)
				(said.get_or_add("%s %d" % [eid, cab], {}) as Dictionary)[out[0][1]] = 1
	var same := (said.values() as Array).filter(func(x: Dictionary) -> bool: return x.size() == 1).size()
	print("ADVICE: %d cases; a second minister speaks up in %d%%; the responsible minister says the same in all ten countries for %d%% of requests" % [cases, 100 * second / cases, 100 * same / said.size()])

## How many countries have each problem, and how many publish no sign.
func cover(args: Array) -> void:
	var n := 0
	var out := {}
	for id: String in d.countries:
		n += 1
		if n % 4 != int(args[0]): continue
		var g := game(id)
		var now := SimNeeds.survey(g)
		for p: String in now:
			var o: Array = out.get_or_add(p, [0, 0, 0])
			o[0 if float(now[p][0]) < 0.0 else (1 if float(now[p][0]) < 0.1 else 2)] += 1
	for p: String in out: print("COVER %s|%d|%d|%d" % [p, out[p][0], out[p][1], out[p][2]])
