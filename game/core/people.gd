class_name CorePeople
extends RefCounted
## Heads by cohort, fifth of income, country or town. Cohorts are never mixed: people grow older where they are, so a baby boom is still one after fifty years.
## Every head that appears is born or moves in, every head that goes dies or moves out.

const S := preload("res://core/state.gd")
const SHIFT := 60                      ## months after which every cohort becomes the next
## How strongly death at an age follows death between 15 and 60: slope of changes 2000 to 2019 in all countries (World Population Prospects 2024).
const FOLLOWS := [0.0, 1.0, 1.0, 1.1, 1.2, 1.2, 1.2, 1.1, 1.0, 0.95, 0.92, 0.82, 0.72, 0.6, 0.49, 0.4, 0.32, 0.28, 0.25, 0.25, 0.25, 0.25]
const CARE := [1.4, 0.6, 0.6, 0.6, 0.7, 0.8, 0.9, 0.9, 1.0, 1.1, 1.3, 1.5, 1.8, 2.3, 3.0, 3.8, 4.5, 5.0, 5.0, 5.0, 5.0, 5.0]   ## what one person of an age costs in care (profile of the EU Ageing Report)
const STAYS := 0.4                      ## part of the moves of the last ten years that is lasting; the rest dies down within about SETTLE years
const SETTLE := 7.0                     ## (B: slope of net migration on itself 10, 15, 20 years later, 196 countries 1990 to 2025: 0.53, 0.49, 0.41)


## Value of a table by age for a cohort: tables stand at the middle of five-year groups, f is how far the cohorts have moved toward the next.
static func _age(p: PackedFloat64Array, from: int, k: int, f: float) -> float:
	if k == 0: return 0.0
	return p[from + k - 1] * (1.0 - f) + p[from + mini(k, 20)] * f


static func at_school(age: float, years: float) -> float:
	return 1.0 / (1.0 + exp((age - 6.0 - years) / 1.5))


## Years of school that somebody has in the end where pupils can expect e years in class: classes are repeated and left, far more where school is short (B: tools/core/panel.py).
static func finished(e: float) -> float:
	return e / (1.0 + pow(5.8 / maxf(1.0, e), 3.3))


## One step: births, deaths, moves, a year of school for those who go. `t` is the month, `dt` the step in years, `into` the part of the month gone by.
static func step(l: CoreState.Land, t: int, into: float, dt: float) -> void:
	var x := l.x; var p := l.p; var at := CoreState.at
	if t % SHIFT == 0 and t > 0 and into == 0.0: _turn(x)
	if t % 12 == 0 and t > 0 and into == 0.0: _fifths(x)
	var f := (float(t % SHIFT) + into) / SHIFT
	var z := S.Z
	var bend: float = p[at["bend_births"]]
	var m0: int = at["mortality"]; var mv: int = at["moves"]; var wm: int = at["women"]; var fe: int = at["fertility"]
	# Births: women of each cohort x births at their age; poorer homes have more where families are large.
	var more := l.level(2) / CoreTables.from_z(2, p[at["z0"] + 2]); var born := 0.0; var by_home := PackedFloat64Array(); by_home.resize(S.HOMES)
	var tilt := PackedFloat64Array(); tilt.resize(5); var mean := 0.0
	var women := 0.0
	for s in 5: tilt[s] = exp(-bend * (s * 0.25 - 0.5))
	for k in range(4, 10):
		for h in S.HOMES: var n := x[k * S.HOMES + h]; women += n; mean += n * tilt[h >> 1]
	mean /= maxf(1e-9, women)
	for k in range(3, 11):
		var rate := (p[fe + k - 4] * (1.0 - f) if k >= 4 else 0.0) + (p[fe + k - 3] * f if k <= 9 else 0.0)
		if rate <= 0.0: continue
		rate *= (p[wm + k - 1] if k <= 21 else 0.5) * more * dt / mean
		var a := k * S.HOMES
		for h in S.HOMES: by_home[h] += x[a + h] * rate * tilt[h >> 1]
	# Deaths before five are counted at birth: most fall in the first months.
	var lost := minf(1.0, l.level(0) * 0.001); var died := 0.0
	for h in S.HOMES:
		born += by_home[h]; died += by_home[h] * lost; x[h] += by_home[h] * (1.0 - lost)
	# Deaths by age; the poor die earlier. Killings and crashes beyond those of the start fall on those of 15 to 60.
	var za := x[z + 1]
	var violent := (exp(p[at["z0"] + 5] + x[z + 5]) - exp(p[at["z0"] + 5]) + exp(p[at["z0"] + 6] + x[z + 6]) - exp(p[at["z0"] + 6])) * 1.6e-5
	var moved := 0.0; var still := STAYS + (1.0 - STAYS) * exp(-t / 12.0 / SETTLE)
	for k in range(1, S.AGES):
		var r := _age(p, m0, k, f) if k > 1 else p[m0 + 1] * f
		r *= exp(za * (FOLLOWS[k - 1] * (1.0 - f) + FOLLOWS[k] * f))
		if k >= 4 and k <= 12: r = maxf(0.0, r + violent)
		var come := exp(_age(p, mv, k, f) * still * dt) - 1.0; var a := k * S.HOMES
		for s in 5:
			var goes: float = 1.0 - exp(-r * POOR[s] * dt)
			for h in range(a + s * 2, a + s * 2 + 2):
				var n := x[h]; var d := n * goes; var c := (n - d) * come
				died += d; moved += c; x[h] = n - d + c
	# From the country to town: the young.
	var go := 1.0 - exp(-p[at["to_town"]] * dt)
	if go > 0.0:
		for k in range(4, 8):
			for s in 5: var i := k * S.HOMES + s * 2; var n := x[i] * go; x[i] -= n; x[i + 1] += n
	# A year of school for those who go.
	var years := l.level(7); var kept := finished(years) / years; var good := exp(x[z + 8])
	for k in range(1, 7):
		var add := at_school((k - 1 + f) * 5.0 + 2.5, years) * kept * dt if (k - 1 + f) * 5.0 + 2.5 >= 5.0 else 0.0
		x[S.YEARS + k] += add; x[S.LEARNT + k] += add * good
	x[S.NOW + S.N_BORN] = born / dt; x[S.NOW + S.N_DIED] = died / dt; x[S.NOW + S.N_MOVED] = moved / dt
const POOR := [1.19, 1.09, 1.0, 0.91, 0.84]     ## deaths of each fifth against the middle: about 40 percent between poorest and richest (C: life tables by income, rich countries)


## Who is there now, in the groups that the rest of the core asks for.
static func count(l: CoreState.Land, t: int, into: float) -> void:
	var x := l.x; var p := l.p; var at := CoreState.at; var n := S.NOW
	var f := (float(t % SHIFT) + into) / SHIFT
	for i in 40: x[n + i] = 0.0
	var pop := 0.0; var made := 0.0; var care := 0.0; var pupils := 0.0; var women := 0.0; var taught := 0.0
	var ret: float = p[at["return"]]; var wk: int = at["work"]; var wm: int = at["women"]
	var years := l.level(7); var years0 := CoreTables.from_z(7, p[at["z0"] + 7])
	for k in S.AGES:
		var a := k * S.HOMES; var all := 0.0
		for h in S.HOMES: all += x[a + h]; x[n + h] += x[a + h]
		pop += all
		var kid := 1.0 if k <= 2 else (1.0 - f if k == 3 else 0.0)
		var old := 1.0 if k >= 14 else (f if k == 13 else 0.0)
		var work := _age(p, wk, k, f)
		if k >= 3 and k <= 7 and work > 0.0:      # who sits in class is not at work: longer schooling takes the young out of the labour force
			var mid := (k - 1 + f) * 5.0 + 2.5; work *= (1.0 - at_school(mid, years)) / (1.0 - at_school(mid, years0))
		if kid > 0.0:
			for h in S.HOMES: x[n + S.N_KIDS + h] += x[a + h] * kid
		if old > 0.0:
			for h in S.HOMES: x[n + S.N_OLD + h] += x[a + h] * old
		if work > 0.0:
			for h in S.HOMES: x[n + S.N_FORCE + h] += x[a + h] * work
			made += all * work * exp(ret * x[S.LEARNT + k])
		care += all * (CARE[maxi(0, k - 1)] * (1.0 - f) + CARE[k] * f)
		if k >= 1 and k <= 7:
			var age := (k - 1 + f) * 5.0 + 2.5
			if age >= 5.0: pupils += all * at_school(age, years)
		if k >= 5 and k <= 8: var w := all * p[wm + k - 1]; women += w; taught += w * x[S.YEARS + k]
	x[n + S.N_POP] = pop; x[n + S.N_MADE] = made; x[n + S.N_CARE] = care; x[n + S.N_PUPILS] = pupils; x[n + S.N_MOTHERS] = taught / maxf(1e-9, women)


## After five years every cohort becomes the next; the two oldest become one.
static func _turn(x: PackedFloat64Array) -> void:
	var top := S.AGES - 1
	var a := top * S.HOMES; var n0 := 0.0; var n1 := 0.0
	for h in S.HOMES: n0 += x[a + h]; n1 += x[a - S.HOMES + h]; x[a + h] += x[a - S.HOMES + h]
	for c: int in [S.YEARS, S.LEARNT]:
		x[c + top] = (x[c + top] * n0 + x[c + top - 1] * n1) / maxf(1e-9, n0 + n1)
		for k in range(top - 1, 0, -1): x[c + k] = x[c + k - 1]
		x[c] = 0.0
	for k in range(top - 1, 0, -1):
		for h in S.HOMES: x[k * S.HOMES + h] = x[(k - 1) * S.HOMES + h]
	for h in S.HOMES: x[h] = 0.0


## Fifths stay fifths. Well-paid work does not grow with the children of the poor: where the lower fifths have more children, some of them move up into places
## that the upper ones leave empty, and the other way round. Once a year, with their money, neighbour to neighbour.
static func _fifths(x: PackedFloat64Array) -> void:
	var n := PackedFloat64Array(); n.resize(5); var all := 0.0
	for k in S.AGES:
		for h in S.HOMES: n[h >> 1] += x[k * S.HOMES + h]; all += x[k * S.HOMES + h]
	var was := PackedFloat64Array(); was.resize(S.HOMES)
	for h in S.HOMES:
		for k in S.AGES: was[h] += x[k * S.HOMES + h]
	for s in 4:
		var over := n[s] - all * 0.2; var from := s if over > 0.0 else s + 1; var to := s + 1 if over > 0.0 else s
		if n[from] <= 0.0: continue
		var share := minf(1.0, absf(over) / n[from])
		for k in S.AGES:
			for u in 2: var i := k * S.HOMES + from * 2 + u; var v := x[i] * share; x[i] -= v; x[k * S.HOMES + to * 2 + u] += v
		for u in 2: var v := x[S.PURSE + from * 2 + u] * share; x[S.PURSE + from * 2 + u] -= v; x[S.PURSE + to * 2 + u] += v
		n[from] -= absf(over); n[to] += absf(over)
	for h in S.HOMES:      # who joins lives as those there do
		var now := 0.0
		for k in S.AGES: now += x[k * S.HOMES + h]
		if was[h] > 0.0: x[S.LIVING + h] *= now / was[h]
