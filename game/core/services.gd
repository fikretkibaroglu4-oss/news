class_name CoreServices
extends RefCounted
## Health, schools, safety, roads: people who do the work, things they work with, buildings. Money only hires, buys and repairs; what people get is staff, goods
## and buildings for each who needs them, as far as the state gets them there. Trained people are counted: they come out of training, which takes years.

const S := preload("res://core/state.gd")
const NAMES := ["health", "schools", "safety"]
const TRAIN := [4.0, 3.0, 0.75]          ## years of training, mix of doctors and nurses; teachers; police (D, usual lengths)
const LEAVE := [0.05, 0.06, 0.05]        ## share of staff who retire or leave the trade in a year (C: OECD, UNESCO; a fifth more or less)
const DRIFT := 0.10                      ## share of trained people outside the trade who lose touch with it in a year (D)
const SPARE := 0.15                      ## trained people outside the trade, against those in it, in quiet times (D)
const WEAR := 0.03                       ## buildings and equipment that wear out in a year; the state's roads, pipes and grids below
const WEAR_ROADS := 0.04
const HIRE := 0.25                       ## years to fill a place when somebody can be found; to let somebody go
const DISMISS := 0.5


## What the law in force asks for in each service: places. Present law keeps staff in step with need.
static func wanted(l: CoreState.Land, o: PackedFloat64Array, s: int) -> float:
	return maxf(0.0, l.p[CoreState.at["staff_need"] + s] * need(l, s) + o[CoreInstruments.O_PLACES + s])


static func need(l: CoreState.Land, s: int) -> float:
	return l.x[S.NOW + (S.N_CARE if s == 0 else S.N_PUPILS if s == 1 else S.N_POP)]


## Staff for one step, and how much each service gives for each who needs it. Returns what it costs a year: pay and training, goods, buildings for each service.
static func step(l: CoreState.Land, o: PackedFloat64Array, dt: float) -> PackedFloat64Array:
	var x := l.x; var p := l.p; var at := CoreState.at; var n := S.NOW
	var paid := x[S.PAID]; var pay := x[n + S.N_PAY]; var out := PackedFloat64Array(); out.resize(9)
	var hire := 1.0 - exp(-dt / HIRE); var drop := 1.0 - exp(-dt / DISMISS); var short := 0.0
	var spend := 0.0; var spend0 := 0.0
	for h in S.HOMES: spend += x[S.LIVING + h]; spend0 += p[at["base_living"] + h]
	var richer := spend / spend0 * p[at["base"] + S.N_PAY] / pay      # private patients: what homes spend, in places it can pay
	for s in S.SERVED:
		var i := S.STAFF + s * 4; var facts: int = at[NAMES[s]]
		var law := wanted(l, o, s); var want := law * paid
		var own := x[i]; var others := x[i + 1]; var idle := x[i + 2]; var learn := x[i + 3]
		var wish := p[at["others0"] + s] * richer
		# Who leaves the trade for good, who comes out of training.
		var gone := 1.0 - exp(-LEAVE[s] * dt); var ready := learn * (1.0 - exp(-dt / TRAIN[s]))
		own -= own * gone; others -= others * gone; idle += ready - idle * (1.0 - exp(-DRIFT * dt)); learn -= ready
		# Who is let go, who is hired: the state and the others draw on the same people.
		for who in 2:
			var have := own if who == 0 else others; var aim := want if who == 0 else wish
			var move := (aim - have) * (drop if aim < have else hire)
			if move > 0.0: move = minf(move, idle * hire)
			idle -= move
			if who == 0: own += move
			else: others += move
		# Who starts training: those who replace the ones that leave, and more when places stay empty. Young people see the vacancies.
		var aimed := (law + wish) * (1.0 + SPARE); var leaving: float = LEAVE[s] * (own + others) + DRIFT * idle
		var start := maxf(0.0, leaving + (aimed - own - others - idle - (learn - TRAIN[s] * leaving)) / TRAIN[s])
		learn += start * dt
		x[i] = own; x[i + 1] = others; x[i + 2] = idle; x[i + 3] = learn
		short += maxf(0.0, want - own)
		var each := p[facts] * pay
		out[s * 3] = own * each + maxf(0.0, learn - TRAIN[s] * leaving) * 0.4 * each * paid      # more training than usual costs the state four tenths of a place (D)
		out[s * 3 + 1] = (p[at["goods"] + s] * each * law + o[CoreInstruments.O_GOODS + s]) * paid
		out[s * 3 + 2] = (p[at["build"] + s] * each * law + o[CoreInstruments.O_BUILD + s]) * paid
		x[S.BUILT + s] += out[s * 3 + 2] * dt - x[S.BUILT + s] * (1.0 - exp(-WEAR * dt))
	x[n + S.N_SHORT] = short
	# The offices of the state: kept by the money for them, or they decay; then less of everything arrives.
	x[S.OFFICE] += (log(maxf(0.05, paid)) - x[S.OFFICE]) * (1.0 - exp(-dt / 3.0))
	x[n + S.N_REACH] = reach(l)
	return out


## Share of what the state decides that arrives: staff who come to work, money that is not diverted, people who are registered. Asked every month.
## C: absent health workers 35 percent and teachers 19 percent in poor countries (Chaudhury and others 2006), grants that reached schools in Uganda 13, later 80 percent
## (Reinikka and Svensson 2004), against the index of honesty. The line through them is judgement.
static func reach(l: CoreState.Land) -> float:
	var honest := l.p[CoreState.at["z0"] + 9] + l.x[S.Z + 9]
	return 1.0 / (1.0 + exp(-1.6 - 0.8 * honest)) * minf(1.0, exp(0.5 * l.x[S.OFFICE]))


## How much each service gives for each who needs it, log against the start.
static func volume(l: CoreState.Land, s: int, cost: PackedFloat64Array) -> float:
	var x := l.x; var p := l.p; var at := CoreState.at; var facts: int = at[NAMES[s]]
	var grown := need(l, s) / p[at["base"] + (S.N_CARE if s == 0 else S.N_PUPILS if s == 1 else S.N_POP)]
	var mine := p[at["own_part"] + s]; var staff := (x[S.STAFF + s * 4] + x[S.STAFF + s * 4 + 1]) / maxf(1e-9, p[at["staff0"] + s])
	var spend := 0.0; var spend0 := 0.0
	if mine < 1.0:
		for h in S.HOMES: spend += x[S.LIVING + h]; spend0 += p[at["base_living"] + h]
	var goods := mine * cost[s * 3 + 1] / maxf(1e-9, p[at["goods0"] + s]) + ((1.0 - mine) * spend / spend0 if mine < 1.0 else 0.0)
	var built := x[S.BUILT + s] / maxf(1e-9, p[at["built0"] + s])
	return p[facts + 1] * log(maxf(0.01, staff / grown)) + p[facts + 2] * log(maxf(0.01, goods / grown)) + p[facts + 3] * log(maxf(0.01, built / grown)) + log(x[S.NOW + S.N_REACH] / p[at["base"] + S.N_REACH])
