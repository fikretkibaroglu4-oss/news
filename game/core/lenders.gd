class_name CoreLenders
extends RefCounted
## Who lends to a state, how much at most and at what price. No written ceiling: lenders ask what the state could at most turn over to them each year, and how
## much output may swing until the debt falls due. They lend as long as some promise is worth what they give for it. Above that no interest is high enough,
## since a higher rate makes failure likelier (Collard, Habib and Rochet 2015; debt intolerance: Reinhart, Rogoff and Savastano 2003).

const S := preload("res://core/state.gd")
const TERM := 6.0             ## years until a debt falls due, on average (OECD 7 to 8, poorer countries 4 to 6 for what is traded)
const WORLD_RATE := 0.01     ## what money earns without risk, above inflation (C: linked bonds 2023 to 2025 pay 1 to 2 percent; what 149 states really paid settled at 0.7)
const TURN_OVER := 0.125      ## largest part of its income that a state can turn over to lenders for years: sustained surpluses of 3 to 5 percent of GDP at takings of 30 to 40 (Eichengreen and Panizza 2016)
const LOSS := 0.37            ## what lenders lose in a settlement, mean of 180 since 1970 (Cruces and Trebesch 2013)
const OTHER_SWINGS := 0.05    ## what moves a debt ratio in a year beside growth: banks to rescue, exchange rates, hidden debts (B: residual of debt ratios, IMF 2016)
const TALK_YEARS := 2.33      ## length of talks, mean of 28 months (Das, Papaioannou and Trebesch 2012)
const CALM := 0.08            ## speed at which what a state pays beyond or below world rate and risk returns to them: 0.45 of it is still there after ten years (B: effective real rates of 149 states, 2000 to 2020)
## Inflation that lenders ask to be paid for: that of the country for what is owed at home; for what is owed abroad, in other people's money, only what that loses.
static func expected(l: CoreState.Land) -> float:
	var all := l.x[S.DEBT] + l.x[S.DEBT + 1]; var away := clampf(l.x[S.DEBT + 1] / all, 0.0, 1.0) if all > 1e-9 else 0.0; var own := l.x[S.INFLATION + 1]
	if not foreign(l): return own
	return own * (1.0 - away) + minf(own, ABROAD_LOSES) * away


## Whether what is owed abroad is owed in the money of others: so for all that borrow from the World Bank and publish it. Richer states owe in the money they use themselves.
static func foreign(l: CoreState.Land) -> bool: return l.known("debt_abroad")


const ABROAD_LOSES := 0.02     ## what the money in which states borrow abroad loses in a year: what its central banks aim at
static var _gain := PackedFloat64Array()


static func normal(v: float) -> float:       # Abramowitz and Stegun 26.2.17, error below 1e-7
	var t := 1.0 / (1.0 + 0.2316419 * absf(v))
	var q := 0.3989422804014327 * exp(-0.5 * v * v) * t * (0.319381530 + t * (-0.356563782 + t * (1.781477937 + t * (-1.821255978 + t * 1.330274429))))
	return 1.0 - q if v >= 0.0 else q


## Best promise for a given uncertainty: the largest x times the chance that output carries x.
static func gain(wide: float) -> float:
	if _gain.is_empty():
		for i in 101:
			var best := 0.0
			for j in 400: var k := -5.0 + j * 0.01; best = maxf(best, exp(i * 0.01 * k) * (1.0 - normal(k)))
			_gain.append(best)
	var v := minf(wide * 100.0, 99.0); var i := int(v)
	return _gain[i] + (_gain[i + 1] - _gain[i]) * (v - i)


## The most that lenders would hold, in millions.
static func limit(l: CoreState.Land) -> float:
	var x := l.x; var p := l.p; var at := CoreState.at; var n := S.NOW
	# What lenders expect of growth: not the last years (they fade: Pritchett and Summers 2014) but what it is made of, know-how taken over and the machines that follow it, and people. Who will be missing at work is born, or not, already.
	var swing := p[at["swing"]]; var people := (x[n + S.N_BORN] - x[n + S.N_DIED] + x[n + S.N_MOVED]) / x[n + S.N_POP]
	var beyond := x[S.LEARNS + 1] / (1.0 - CoreAccounts.ALPHA) - WORLD_RATE + people * (0.3 if people > 0.0 else 1.0)
	var g := minf(0.999, gain(swing * sqrt(TERM)) * exp(beyond * TERM))
	return p[at["belief"]] * TURN_OVER * maxf(0.0, x[n + S.N_TAKEN]) * TERM * g / (1.0 - g) + maxf(0.0, x[S.FUND])


## Chance that the debt outgrows what lenders carry before it falls due, and the extra interest that makes up for it.
static func chance(debt: float, most: float, swing: float) -> float:
	return 0.0 if debt <= 0.0 else normal(log(debt / maxf(1e-9, most)) / (sqrt(TERM) * sqrt(swing * swing + OTHER_SWINGS * OTHER_SWINGS)))


static func extra(debt: float, most: float, swing: float) -> float:
	return -log(1.0 - LOSS * chance(debt, most, swing)) / TERM


## The limit at which the rule would ask for just this much extra interest: what the market must believe if that is all it asks for.
static func believed(debt: float, more: float, swing: float) -> float:
	var chance_ := clampf((1.0 - exp(-TERM * more)) / LOSS, 1e-6, 0.999); var lo := -6.0; var hi := 6.0
	for i in 50:
		var mid := 0.5 * (lo + hi)
		if normal(mid) < chance_: lo = mid
		else: hi = mid
	return debt / exp(lo * sqrt(TERM) * sqrt(swing * swing + OTHER_SWINGS * OTHER_SWINGS))


## What lenders agree to after a failure: the debt from which they can expect most. More on paper would be worth less (Krugman 1988).
static func settle(most: float, swing: float) -> float:
	var best := 0.0; var at := 0.0
	for i in range(1, 40):
		var d := most * i * 0.04; var v := d * (1.0 - chance(d, most, swing))
		if v > best: best = v; at = d
	return at
