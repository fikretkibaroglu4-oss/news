class_name CoreMoney
extends RefCounted
## Prices and what money costs. Three kinds of country: with a money and a central bank of their own; sharing the money of others; tying theirs to it. Which one a country is
## stands in its yearly exchange rates (tools/core/build.py). Only the first kind has interest that answers to its own troubles, and only it can pay bills with new money.

const S := preload("res://core/state.gd")
const SPEED := 0.63           ## how fast prices follow what drives them: 0.53 of this year's inflation is still there next year (B: 1,924 calm country-years 1997 to 2019, open countries, ±0.05)
const SLOPE := 0.12           ## inflation for one percent of strain that lasts (B: 0.06 ±0.04 in the same years; C: 0.1 to 0.3, Ball and Mazumder 2019, Hazell and others 2022)
const TRUST := 0.2            ## speed at which people return to what the central bank aims at, and at which they learn from what they see (D, same for both)
const IMPORTED := 0.1         ## inflation from a currency that loses one percent (B: 0.10 ±0.04 calm, 0.21 ±0.03 above 8 percent)
const HEED := 0.5             ## real interest for one point of inflation beyond the aim (Taylor 1993)
const PER_POINT := 1.7        ## investment lost for one point of interest (Christiano, Eichenbaum and Evans 2005)
const LOWEST := 0.02          ## how far below nothing interest and bond buying together can go (Wu and Xia 2016: shadow rate about -3, -2)
const SHED := 0.5             ## semi-elasticity: money that people give up for a doubling of prices in a year (C: Cagan 1956 and later, 0.5 to 1.5 on yearly logs)
const SCARES := 0.11          ## investment lost when inflation above ten percent doubles in log (B: 0.110 ±0.016 within countries, 1995 to 2019)
const AWAY := 10.0            ## percent of inflation from which it does harm (Khan and Senhadji 2001: about 11 in poorer, 1 to 3 in rich countries)


static func own(l: CoreState.Land) -> bool: return l.p[CoreState.at["money"]] > 0.5


## What interest does to investment now, as a log: dearer above zero. `pull`: of the money the country uses, empty if its own.
static func dear(l: CoreState.Land, gap: float, pull: Array) -> float:
	var x := l.x; var aim := l.p[CoreState.at["inflation"]]; var beyond := x[S.INFLATION] - aim; var v := 0.0
	if own(l): v = 0.5 * x[S.PRICE] + CoreAccounts.BANK * gap + PER_POINT * HEED * (beyond - x[S.NOW + S.N_FISCAL])
	elif not pull.is_empty(): v = 0.5 * pull[2] + CoreAccounts.BANK * pull[0] + PER_POINT * (HEED * (pull[1] - pull[3]) - (beyond - pull[1]))      # one interest for all: where prices rise faster, money is cheaper
	else: v = -PER_POINT * beyond
	var nominal := maxf(0.0, CoreLenders.WORLD_RATE + x[S.INFLATION + 1])
	v = maxf(v, -PER_POINT * (nominal + LOWEST))      # interest cannot fall far below nothing
	return v + (0.5 * x[S.PRICE] if own(l) else 0.0) + scare(l)


static func scare(l: CoreState.Land) -> float:
	return SCARES * (maxf(0.0, log(maxf(1e-3, l.x[S.INFLATION] * 100.0) / AWAY)) - maxf(0.0, log(maxf(1e-3, l.p[CoreState.at["inflation"]] * 100.0) / AWAY)))


## Most that the state can get in a year by making money, as a part of output: more, and people flee from money faster than it is made.
static func most(l: CoreState.Land) -> float: return l.p[int(CoreState.at["money"]) + 2] / SHED * exp(-1.0) if own(l) else 0.0


## Inflation at which people give up just so much of their money each year: the lower of the two answers of s = i * m * exp(-shed * i).
static func needed(l: CoreState.Land, s: float) -> float:
	if s <= 0.0: return 0.0
	var m := l.p[int(CoreState.at["money"]) + 2]; var v := minf(s / m, 0.3679 / SHED); var i := v
	for k in 30:
		var new := v * exp(SHED * i)
		if absf(new - i) < 1e-7: break
		i = new
	return minf(i, 1.0 / SHED)


## Prices, a step further. `tight`: how much more strain counts when nobody is left to hire.
static func step(l: CoreState.Land, gap: float, tight: float, pull: Array, dt: float) -> void:
	var x := l.x; var mine := own(l); var used := not mine and not pull.is_empty(); var theirs: float = pull[1] - pull[3] if used else 0.0; var aim := l.p[CoreState.at["inflation"]] + theirs; var fiscal: float = needed(l, x[S.COIN]) if mine else pull[3] if used else 0.0; var coming := 0.0
	if mine:
		var rise := CoreAccounts.GIVES * gap * tight; x[S.PRICE] += rise * dt; coming = -IMPORTED * 0.5 * rise      # strain makes money and goods dearer; half of it is a currency worth more, and cheaper imports
	else:      # the currency moves with that of the others, beyond that a country gets dearer or cheaper only as its prices drift from theirs
		x[S.PRICE] += (x[S.INFLATION] - x[S.NOW + S.N_FISCAL] - aim + (0.5 * CoreAccounts.GIVES * pull[0] if not pull.is_empty() else 0.0)) * dt
	var old := x[S.NOW + S.N_FISCAL]; x[S.NOW + S.N_FISCAL] += (fiscal - old) * (1.0 - exp(-dt * 2.0)); var now := x[S.NOW + S.N_FISCAL]
	x[S.INFLATION] += now - old
	var core := x[S.INFLATION] - now; var felt := x[S.INFLATION + 1] - old
	x[S.INFLATION] += (felt + SLOPE * gap * tight + coming - core) * (1.0 - exp(-SPEED * dt))
	x[S.INFLATION + 1] = felt + (TRUST * (core - felt) + TRUST * (aim - felt)) * dt + now      # new money is expected to go on as long as it goes on


## What each money that others use looks like from outside: of those who make it, counted by output. Once a month, from last month.
static func pulls(w: CoreState) -> void:
	for g: Array in w.pull: g[0] = 0.0; g[1] = 0.0; g[2] = 0.0; g[3] = 0.0; g[5] = 0.0
	var m: int = CoreState.at["money"]; var aim: int = CoreState.at["inflation"]
	for l in w.lands:
		var k := int(l.p[m + 1])
		if k < 0 or l.p[m + 3] <= 0.0: continue
		var y := l.x[S.NOW + S.N_OUTPUT]; var g: Array = w.pull[k]
		g[0] += y * l.x[S.GAP]; g[1] += y * (l.x[S.INFLATION] - l.p[aim]); g[3] += y * l.x[S.NOW + S.N_FISCAL]; g[5] += y
	for g: Array in w.pull:
		if g[5] > 0.0: g[0] /= g[5]; g[1] /= g[5]; g[3] /= g[5]
		g[4] += CoreAccounts.GIVES * g[0] / 12.0; g[2] = g[4]


static func pull(w: CoreState, l: CoreState.Land) -> Array:
	var k := int(l.p[int(CoreState.at["money"]) + 1]); return [] if own(l) or k < 0 else w.pull[k]
