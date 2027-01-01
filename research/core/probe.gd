extends SceneTree
## Same questions as tools/audit asks of the game, put to the prototype. godot --headless --path research/core -s probe.gd -- MODE

const DATA := "../../game/data"
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	call(a[0])
	quit()


func make(seed_value := 1, noise := false, acting := false) -> Core:
	var g := Core.new()
	g.setup(ProjectSettings.globalize_path("res://").path_join(DATA), seed_value)
	g.noise = noise
	g.acting = acting
	g.foresee = fore; g.by_agenda = ag
	g.growth_now.resize(g.n)
	if "v3" in OS.get_cmdline_user_args(): g.catching = 0.4; g.walk = 0.02
	return g


func run(g: Core, years: int) -> Core:
	for i in years * 12: g.step()
	return g


func med(a: Array) -> float:
	a.sort()
	return a[a.size() / 2] if not a.is_empty() else NAN


## Does solving a problem change anything? All conditions held at a good level from day one.
func solve() -> void:
	var a := make(); var b := make()
	for c in b.n:
		for k: String in Core.GOOD:
			if k in ["order"] or is_nan(b.z0[c * b.nv + b.ix[k]]): continue
			b.push[c * b.nv + b.ix[k]] = Core.to_z(b.kind[b.ix[k]], Core.GOOD[k]) - b.z0[c * b.nv + b.ix[k]]
	run(a, 10); run(b, 10)
	for id: String in ["NGA", "IND", "BRA", "DEU"]:
		var c := a.names.find(id)
		print("SOLVE %s after ten years: income %+.1f%%, order %.1f -> %.1f, homicides %.1f -> %.1f, child deaths %.1f -> %.1f" % [id, (b.gdp[c] / a.gdp[c] - 1.0) * 100.0, a.level(c, "order"), b.level(c, "order"), a.level(c, "homicides"), b.level(c, "homicides"), a.level(c, "child_deaths"), b.level(c, "child_deaths")])


## Is a decision worth more where its problem is worse? Gain in the problem's own unit, and in output and order.
func match_need() -> void:
	var base := run(make(), 5)
	for id: String in base.inst:
		var g := make()
		for c in g.n: g.enact(c, id)
		run(g, 5)
		var k: String = g.inst[id]["for"]
		var xs := []; var ys := []
		for c in g.n:
			if is_nan(g.z0[c * g.nv + g.ix[k]]): continue
			xs.append(make_need(base, c, k)); ys.append(absf(g.level(c, k) - base.level(c, k)))
		print("MATCH %-12s on %-12s rank correlation of gain with need %.2f" % [id, k, rank(xs, ys)])


func make_need(g: Core, c: int, k: String) -> float: return absf(g.level(c, k) - Core.GOOD[k])
func rank(x: Array, y: Array) -> float:
	var rx := ranks(x); var ry := ranks(y)
	var m := (x.size() - 1) / 2.0
	var a := 0.0; var b := 0.0; var d := 0.0
	for i in x.size():
		a += (rx[i] - m) * (ry[i] - m); b += (rx[i] - m) * (rx[i] - m); d += (ry[i] - m) * (ry[i] - m)
	return a / sqrt(b * d)
func ranks(x: Array) -> Array:
	var i := range(x.size()); i.sort_custom(func(a: int, b: int) -> bool: return x[a] < x[b])
	var r := []; r.resize(x.size())
	for k in i.size(): r[i[k]] = float(k)
	return r


## The same decision once and at every chance.
func repeat() -> void:
	var worst := 0.0
	for id: String in ["clinics", "open_books", "police", "free_press"]:
		var one := make(); var many := make()
		var c := one.names.find("NGA")
		one.enact(c, id)
		for m in 120:
			many.enact(c, id)
			one.step(); many.step()
		var k: String = one.inst[id]["for"]
		worst = maxf(worst, absf(one.level(c, k) - many.level(c, k)))
		print("REPEAT %s: %s once %.2f, every month %.2f" % [id, k, one.level(c, k), many.level(c, k)])


## Cuts of 30 percent in every service for 20 years, and ten years after they end.
func neglect() -> void:
	for id: String in ["NGA", "DEU"]:
		var a := make(); var b := make()
		var c := a.names.find(id)
		b.cuts[c] = -0.3; b._collect(c)
		run(a, 20); run(b, 20)
		var at := [b.level(c, "doctors"), b.level(c, "child_deaths"), b.level(c, "schooling"), b.level(c, "power"), b.level(c, "order"), b.gdp[c] / a.gdp[c]]
		var was := [a.level(c, "doctors"), a.level(c, "child_deaths"), a.level(c, "schooling"), a.level(c, "power"), a.level(c, "order"), 1.0]
		b.cuts.erase(c); b._collect(c)
		run(a, 10); run(b, 10)
		print("NEGLECT %s [doctors, child deaths, schooling, power, order, income]: without %s, after 20 years of cuts %s, ten years after they end %s" % [id, was.map(func(x: float) -> float: return snappedf(x, 0.01)), at.map(func(x: float) -> float: return snappedf(x, 0.01)),
			[b.level(c, "doctors"), b.level(c, "child_deaths"), b.level(c, "schooling"), b.level(c, "power"), b.level(c, "order"), b.gdp[c] / a.gdp[c]].map(func(x: float) -> float: return snappedf(x, 0.01))])


## Do the others live their own life? Change over ten years with governments at work, and what they chose.
func others() -> void:
	var g := make(4, true, true)
	var was := {}
	for k: String in g.v: was[k] = range(g.n).map(func(c: int) -> float: return g.level(c, k))
	run(g, 10)
	for k: String in Core.GOOD:
		var d := []
		for c in g.n: if not is_nan(g.z0[c * g.nv + g.ix[k]]): d.append(absf(g.level(c, k) - was[k][c]))
		var still := d.filter(func(x: float) -> bool: return x < 0.1).size()
		print("OTHERS %-13s median change in ten years %.2f, unmoved %d of %d" % [k, med(d), still, d.size()])
	print("OTHERS decisions ", g.taken, ", governments voted out ", g.changed)
	var sets := {}
	for c in g.n: sets[", ".join((g.force[c] as Dictionary).keys())] = true
	print("OTHERS different sets of instruments in force: %d in %d countries" % [sets.size(), g.n])


## The same government in ten countries, and ten beliefs in the same country.
func foresight() -> void:
	fore = true
	others()
	actors()
	bench()
var fore := false
var ag := false
func agenda() -> void:
	fore = true; ag = true
	others()
	actors()
	for y in [5]:
		var g := make(3, true, true)
		run(g, y)
		print("AGENDA five years, matters taken up: ", g.tabled)
		print("AGENDA instruments: ", g.taken)
	bench()


func actors() -> void:
	var g := make(1, false, true)
	for c in g.n: g.lean[c * 2] = 0.0; g.lean[c * 2 + 1] = 0.0
	g.month = 0
	for i in 12: g.govern(); g.month += 1
	print("ACTORS the same beliefs everywhere, first choice: ", g.taken, ", nothing: ", range(g.n).filter(func(c: int) -> bool: return (g.force[c] as Dictionary).is_empty()).size())
	var c := g.names.find("BRA")
	var seen := {}
	for a in [-0.8, 0.0, 0.8]:
		for b in [-0.8, 0.0, 0.8]:
			var h := make(1, false, true)
			h.lean[c * 2] = a; h.lean[c * 2 + 1] = b
			for i in 12: h.govern(); h.month += 1
			seen["%+.1f %+.1f" % [a, b]] = (h.force[c] as Dictionary).keys()
	print("ACTORS Brazil under nine beliefs [market, order]: ", seen)


## Does it run away? 60 years without governments, without and with ordinary luck, and after a shock.
func rest() -> void:
	for mode: String in ["still", "luck", "shock"]:
		var g := make(2, mode == "luck", false)
		if mode == "shock":
			for c in g.n: g.gap[c] = -8.0; g.z[c * g.nv + g.ix["order"]] = -1.0
		run(g, 60)
		var far := 0.0; var who := ""
		var bad := 0
		for c in g.n:
			for i in g.nv:
				if g.v[i] in ["income", "poverty", "housing"]: continue   # these follow incomes for 60 years
				var x := absf(g.z[c * g.nv + i])
				if is_nan(x) or x > 6.0: bad += 1
				elif x > far: far = x; who = g.names[c] + " " + g.v[i]
		var ds := range(g.n).map(func(c: int) -> float: return g.debt[c] - g.debt0[c])
		print("REST %s: %d values out of any sense, largest distance from the start %.2f (%s), debt moved by median %.1f, most %.1f, settled with lenders %d times" % [mode, bad, far, who, med(ds), ds.max(), g.settled])


func bench() -> void:
	var g := make(1, true, true)
	var t := Time.get_ticks_usec()
	run(g, 10)
	print("BENCH %.2f ms a month for %d countries, %d variables, %d links, governments included; state %d KB" % [(Time.get_ticks_usec() - t) / 120000.0, g.n, g.nv, g.l_to.size(), var_to_bytes([g.z, g.push, g.spend]).size() / 1024])
	t = Time.get_ticks_usec()
	for i in 2000: g.country(0)
	print("BENCH one country, one month: %.1f microseconds" % ((Time.get_ticks_usec() - t) / 2000.0))


## Where a shock goes: one country, year by year.
func trace() -> void:
	var g := make(2, false, false)
	for c in g.n: g.gap[c] = -8.0; g.z[c * g.nv + g.ix["order"]] = -1.0
	var c := g.names.find("BRA")
	for y in 60:
		if y in [0, 1, 2, 3, 5, 10, 20, 30, 40, 59]: print("y%d gap %.2f growth %.2f infl %.1f debt %.0f bal %.1f rate %.1f felt %.2f order %.2f fighting %.2f income %.2f" % [y, g.gap[c], g.growth_now[c] if g.growth_now.size() else 0.0, g.infl[c], g.debt[c], g.bal[c], g.rate[c], g.felt[c], g.z[c * g.nv + g.ix["order"]], g.z[c * g.nv + g.ix["fighting"]], g.z[c * g.nv + g.ix["income"]]])
		run(g, 1)


## Loop gains: the largest eigenvalue of the month-to-month matrix of conditions, by repeated multiplication. Above 1 the links alone would run away.
func loops() -> void:
	var g := make()
	var x := PackedFloat64Array(); x.resize(g.nv); x.fill(1.0)
	var r := 0.0
	for i in 3000:
		var t := PackedFloat64Array(); t.resize(g.nv); t.fill(0.0)
		for k in g.l_to.size(): t[g.l_to[k]] += absf(g.l_w[k]) * absf(x[g.l_from[k]])
		var y := x.duplicate(); var m := 0.0
		for q in g.nv:
			var p := g.pace[q] if g.pace[q] > 0.0 else (1.0 / 180.0 if g.v[q] == "output" else 0.0)
			y[q] = x[q] + (t[q] - x[q]) * p if p > 0.0 else (x[g.ix["output"]] if g.v[q] == "income" else (1.5 * x[g.ix["order"]] * 0.0))
			m = maxf(m, absf(y[q]))
		r = m / maxf(1e-300, 1.0)
		for q in g.nv: x[q] = y[q] / m
	print("LOOPS largest monthly factor with every loop taken as reinforcing: %.5f (below 1 = dies out)" % r)


## Starts in 2000 with the real figures and the real income of each country, and asks in 2018: did those conditions move more than elsewhere that did so in reality? The world trend is taken out on both sides,
## so 0 = no better than "everywhere the same". "links" = the prototype, "gap" = the plain rule that whoever is behind catches up, for comparison.
func replay() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://../data/start2000.json"))
	var with := _replay(d, 1.0)
	for k: String in ["child_deaths", "doctors", "homicides", "poverty", "power", "water", "schooling", "road_deaths", "idle_youth", "dust", "integrity", "freedom", "order"]:
		var real := []; var ours := []; var gap := []
		var g: Core = with
		var i: int = g.ix[k]
		for c in g.n:
			var x: Dictionary = d[g.names[c]]
			if x["a"][k] == null or x["b"][k] == null or null in x["income"]: continue
			var was := Core.to_z(g.kind[i], x["a"][k])
			real.append(Core.to_z(g.kind[i], x["b"][k]) - was); ours.append(g.z[c * g.nv + i]); gap.append(-was)
		dump[k] = [real.duplicate(), ours.duplicate(), gap.duplicate()]
		if real.size() < 20: print("REPLAY %-13s too few countries (%d)" % [k, real.size()]); continue
		print("REPLAY %-13s %3d countries  links %+.2f  gap %+.2f  median change, real %+.2f ours %+.2f  spread, real %.2f ours %.2f" % [k, real.size(), rank(ours, real), rank(gap, real), med(real.duplicate()), med(ours.duplicate()), spread(real), spread(ours)])
	FileAccess.open("res://results/replay.json", FileAccess.WRITE).store_string(JSON.stringify(dump))
var dump := {}
func spread(a: Array) -> float:
	var m := med(a.duplicate())
	return med(a.map(func(x: float) -> float: return absf(x - m)))
func _replay(d: Dictionary, _w: float) -> Core:
	var g := make(1, false, false)
	for c in g.n:
		var a: Dictionary = d[g.names[c]]["a"]
		for k: String in a:
			if g.ix.has(k) and k not in ["income", "s_health"] and not (a[k] == null and k in ["integrity", "freedom", "order"]): g.z0[c * g.nv + g.ix[k]] = Core.to_z(g.kind[g.ix[k]], a[k]) if a[k] != null else NAN
		if a["gdp"] != null: g.gdp[c] = a["gdp"] / 1e9
		if a["pop"] != null: g.pop[c] = a["pop"] / 1e6
		if a["births"] != null: g.births[c] = a["births"]
		if a["old"] != null: g.old[c] = a["old"]
	for m in 18 * 12:
		g.step()
		for c in g.n:
			var p: Array = d[g.names[c]]["income"]
			if null in p: continue
			var y := m / 12
			g.z[c * g.nv + g.ix["income"]] = log(lerpf(p[y], p[y + 1], (m % 12) / 12.0) / p[0])
			var h: Variant = d[g.names[c]]["a"]["s_health"]; var e: Variant = d[g.names[c]]["b"]["s_health"]
			if h != null and e != null: g.spend[c * 6] = g.spend0[c * 6] * lerpf(1.0, clampf(float(e) / maxf(0.1, h), 0.3, 4.0), m / 216.0)
	return g
