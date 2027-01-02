class_name CoreBanks
extends RefCounted
## Banks: what they lent, how much of it is served, what belongs to them. They belong to the account of firms; here only what makes them lend more or less, and fail.

const S := preload("res://core/state.gd")
const BACK := 0.145          ## speed at which credit/output returns to what is usual for the country (B: 0.145 ±0.024, 729 country-years, open countries)
const AFRAID := 0.89         ## credit growth lost for one point of loans not served (B: 0.89 ±0.15)
const SCATTER := 0.076       ## credit/output moves by so much in a year for reasons nobody has named (B)
const CLEARS := 0.35         ## speed at which bad loans are paid, written off or sold (B: 0.705 ±0.053 of them still there a year later)
const SLUMP := 0.54          ## bad loans for one point of growth below what is usual, if it lasts (B: 0.16 ±0.05 within the year)
const LOSS := 0.5            ## lost of a loan not served (C: 0.4 to 0.6, Basel and World Bank insolvency tables)
const EARNS := 0.25          ## speed at which banks rebuild what they own out of profits (D: about four years)
const HOLDS_BACK := 2.0      ## credit growth lost for one point of own capital missing (C: Mora and Logan 2012, Bridges and others 2014: 1 to 3)
const FAILS := 0.02          ## with less than this of their own, banks cannot go on and the state steps in
const RUN := 0.006           ## bank crises that begin in a year where credit has not run ahead (B: 0.6 percent; 4.0 where it rose by more than 15 points of output in five years)
const RISKY := 7.6           ## how the chance rises with credit beyond what it was: fits the two figures above
const MOVES := 0.225         ## investment for one percent more credit (B: 0.225 ±0.088)
const DAMPS := 0.4           ## investment lost for one point more of bad loans (B: 0.27 ±0.37 in all years, 14 percent a year after a crisis)
const MATTER := 101          ## for the dice


## What banks do to investment now, log.
static func help(l: CoreState.Land) -> float: return MOVES * l.x[S.CRUNCH] - DAMPS * (l.x[S.BAD] - l.p[int(CoreState.at["banking"]) + 1])


## `gone`: debts of the state struck off at home in this step, as a part of output. Returns nothing; what the state must put in waits in RESCUE.
static func step(w: CoreState, place: int, l: CoreState.Land, dear: float, gone: float, when: int, dt: float) -> void:
	var x := l.x; var b: int = CoreState.at["banking"]; var p := l.p; var usual := p[b]; var bad0 := p[b + 1]; var k0 := p[b + 2]; var holds := p[b + 3]
	var ratio := x[S.CREDIT]; var y := x[S.NOW + S.N_OUTPUT]; var lent := ratio + holds * x[S.DEBT] / y
	# More or less credit.
	var grows := BACK * log(usual / ratio) - AFRAID * (x[S.BAD] - bad0) - 0.3 * dear - HOLDS_BACK * maxf(0.0, k0 - x[S.BANKS])
	x[S.CREDIT] *= exp(grows * dt)
	if w.luck: x[S.CREDIT] *= exp(SCATTER * sqrt(1.0 / 12.0) * w.dice(place, MATTER, when) * dt * 12.0)
	x[S.CRUNCH] = grows; x[S.CREDIT + 1] += (ratio - x[S.CREDIT + 1]) * (1.0 - exp(-dt / 5.0))
	# Loans that are not served: more in a slump; many at once when trust breaks.
	var was := x[S.BAD]; var aim := maxf(0.002, bad0 - SLUMP * 1.5 * x[S.DRIVE + 23])
	x[S.BAD] += (aim - was) * (1.0 - exp(-CLEARS * dt))
	if w.luck:
		var h := RUN * exp(RISKY * (ratio - x[S.CREDIT + 1])); h = h / (1.0 + h)
		if CoreLenders.normal(w.dice(place, MATTER + 1, when)) < h * dt and x[S.BAD] < p[b + 4]: x[S.BAD] = p[b + 4]; x[S.RESCUE + 1] += 1.0
	# What it costs them. State debt struck off is lost at once.
	x[S.BANKS] += (k0 - x[S.BANKS]) * (1.0 - exp(-EARNS * dt)) - LOSS * maxf(0.0, x[S.BAD] - was) * ratio / lent - gone * holds / lent
	if x[S.BANKS] < FAILS: var need := 0.5 * k0 - x[S.BANKS]; x[S.RESCUE] += need * lent * y; x[S.BANKS] = 0.5 * k0      # deposits are backed by the state, said or unsaid
