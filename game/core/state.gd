class_name CoreState
extends RefCounted
## The world as numbers, and nothing else. One row of numbers for each country (`x`, changes), one of facts that stay (`p`), and its laws in force.
## A row, not a column, is the unit: trying something out means copying one row, and one country's month touches only its own.
## Money: millions of dollars with the buying power of the start date. People: heads. Time: years.

const AGES := 22         ## cohorts: 0 is being born, 1 was 0 to 4 at the last turn of five years, 21 was 100 and over. Nobody ever changes cohort: they grow older where they are
const HOMES := 10        ## kinds of household: fifth of income x 2 + (0 country, 1 town)
const SERVED := 3        ## services with staff: health, schools, safety
const CONDS := 13
const LINKS := 48        ## room for links
const DRIVERS := 29      ## what can move a condition: the 13 conditions, then the list in Conditions.OTHER
const ACCOUNTS := 13     ## who can hold money: ten kinds of household, firms with their banks, the state, abroad

# --- x: what changes -------------------------------------------------------------------------------
const HEADS := 0
const YEARS := HEADS + AGES * HOMES         ## years of school behind a member of each cohort
const LEARNT := YEARS + AGES                ## the same, counted by what was learnt: 1 = a year as good as at the start
const CAPITAL := LEARNT + AGES              ## machines and buildings of firms; roads, pipes and grids of the state
const LIVING := CAPITAL + 2                 ## what each kind of household spends in a year
const PURSE := LIVING + HOMES               ## money of each account since the start; the state's is minus its debt
const DEBT := PURSE + ACCOUNTS              ## owed at home, owed abroad
const RATE := DEBT + 2                      ## interest paid on the debt, average, a year
const STAFF := RATE + 1                     ## for each service: public staff, others in the trade, trained people doing something else, in training
const BUILT := STAFF + SERVED * 4           ## for each service: buildings and equipment
const OFFICE := BUILT + SERVED              ## how well the offices of the state are kept, log against the start
const Z := OFFICE + 1                       ## conditions, as distance from the start
const WORLD := Z + CONDS                    ## share of it from what happens everywhere
const FADE := WORLD + CONDS                 ## share of it from unexplained distance that fades, and luck
const FAR := FADE + CONDS                   ## unexplained distance still there
const POORER := FAR + CONDS                 ## distance that goes with income, still there
const PUSH := POORER + CONDS                ## share of it from each link
const HABIT := PUSH + LINKS                 ## share of the start who still smoke, unused, still send children to work
const HARM := HABIT + 3                     ## damage of smoking still in the bodies, as a share of the start
const GAP := HARM + 1                       ## output against what the country could make without strain
const PRICE := GAP + 1                      ## what has to give when there is strain: interest and prices, log
const GREW := PRICE + 1                     ## growth of output a head: last year or so, last seven years or so, log level a month ago
const PAID := GREW + 3                      ## share of its bills that the state pays
const TALKS := PAID + 1                     ## years of talks with lenders still to come; 0 = pays its interest
const ODD := TALKS + 1                       ## interest beyond or below what world rate, inflation and risk explain; dies down
const FUND := ODD + 1                        ## what the state owns in claims on others, mostly abroad
const INFLATION := FUND + 1                 ## prices, a year; then the part of it that people expect to last
const COIN := INFLATION + 2                 ## part of output that the state pays with money made for it
const CREDIT := COIN + 1                    ## owed to banks by firms and homes, as a part of output; then what it was in the last years
const BAD := CREDIT + 2                     ## part of it that is not served
const BANKS := BAD + 1                      ## what belongs to the banks themselves, as a part of what they lent
const CRUNCH := BANKS + 1                   ## what credit/output grows or shrinks by, a year
const RESCUE := CRUNCH + 1                  ## what the state still has to put into failed banks; then how often they failed
const LEARNS := RESCUE + 2                  ## know-how taken over from others since the start; then its speed, a year
const LEDGER := LEARNS + 2                   ## what went through the budget since the start, by line (Accounts.LINE)
const LINES := 27
const NOW := LEDGER + LINES                    ## what came out last month, for questions and for the next step (see N_)
const NOWS := 69
const DRIVE := NOW + NOWS                     ## drivers of conditions, now
const SIZE := DRIVE + DRIVERS

## Places in NOW.
const N_PER := 0         ## heads by kind of household
const N_KIDS := 10       ## under 15
const N_OLD := 20        ## 65 and over
const N_FORCE := 30      ## at work or looking for it
const N_POP := 40
const N_MADE := 41       ## work of the whole labour force, counted by schooling
const N_CARE := 42       ## need for care, in people of middle age
const N_PUPILS := 43
const N_BORN := 44       ## a year
const N_DIED := 45
const N_MOVED := 46      ## came minus left
const N_OUTPUT := 47
const N_COULD := 48      ## output without strain or slack
const N_JOBLESS := 49    ## share
const N_PAY := 50        ## usual pay of a year's work
const N_REACH := 51      ## share of what the state decides that arrives
const N_TAKEN := 52      ## what the state takes in
const N_SPENT := 53
const N_LIMIT := 54      ## what lenders would lend at most
const N_RISK := 55       ## extra interest for the danger of not being paid
const N_MOTHERS := 56    ## years of school of women of 20 to 39
const N_MEALS := 57      ## share of pupils with a meal
const N_SHORT := 58      ## places that nobody could be found for
const N_GINI := 59
const N_WORKERS := 60
const N_LOST := 61       ## debt written off by lenders since the start
const N_INVEST := 62     ## by firms
const N_TRADE := 63      ## sold abroad minus bought abroad
const N_BOUGHT := 64     ## abroad
const N_OFFERED := 65    ## what would be sold abroad if the world bought as at the start
const N_DEAR := 66       ## part of what homes spend that only pays for taxes and customs which make things dearer than at the start
const N_RESEARCH := 67   ## people who do research, counted in usual pay
const N_FISCAL := 68     ## the part of inflation that comes from new money

## Names, for saves and for questions: [name, first place, how many].
const TABLE := [["heads", HEADS, AGES * HOMES], ["years", YEARS, AGES], ["learnt", LEARNT, AGES], ["capital", CAPITAL, 2], ["living", LIVING, HOMES], ["purse", PURSE, ACCOUNTS], ["debt", DEBT, 2], ["rate", RATE, 1],
	["staff", STAFF, SERVED * 4], ["built", BUILT, SERVED], ["office", OFFICE, 1], ["z", Z, CONDS], ["world", WORLD, CONDS], ["fade", FADE, CONDS], ["far", FAR, CONDS], ["poorer", POORER, CONDS], ["push", PUSH, LINKS],
	["habit", HABIT, 3], ["harm", HARM, 1], ["gap", GAP, 1], ["price", PRICE, 1], ["grew", GREW, 3], ["paid", PAID, 1], ["talks", TALKS, 1], ["odd", ODD, 1], ["fund", FUND, 1], ["inflation", INFLATION, 2], ["coin", COIN, 1], ["credit", CREDIT, 2], ["bad", BAD, 1], ["banks", BANKS, 1], ["crunch", CRUNCH, 1], ["rescue", RESCUE, 2], ["learns", LEARNS, 2], ["ledger", LEDGER, LINES], ["now", NOW, NOWS], ["drive", DRIVE, DRIVERS]]

# --- p: facts of the start that stay. Filled by name from start.json, the rest worked out once by Core.begin ------------------------
const P := [["women", 21], ["fertility", 7], ["mortality", 21], ["moves", 21], ["work", 21], ["skill", 10], ["idle", 10], ["owners", 10], ["pay_tax", 10], ["pension", 10], ["benefit", 10], ["remit", 10], ["spend_rate", 10], ["spread", 10],
	["health", 4], ["schools", 4], ["safety", 4], ["use", 4], ["take", 5], ["give", 8], ["habits", 3], ["z0", 13], ["luck", 13], ["drift", 13], ["bend_births", 1], ["to_town", 1], ["jobless", 1], ["jobless_young", 1], ["wage", 1], ["return", 1], ["private_health", 1],
	["payout", 1], ["owners_extra", 1], ["growth_past", 1], ["swing", 1], ["inflation", 1], ["rate", 1], ["ppp", 1], ["survey", 1],
	["money", 4], ["banking", 5], ["research", 1], ["pension_law", 1], ["old0", 1], ["base", NOWS], ["base_drive", 29], ["base_living", 10], ["income0", 10], ["living0", 1], ["bought0", 1], ["interest0", 1], ["talk_years", 1], ["staff_need", 3], ["goods", 3], ["build", 3], ["built0", 3], ["staff0", 3], ["others0", 3], ["goods0", 3], ["own_part", 3], ["capital0", 2], ["profit_rate", 1], ["belief", 1], ["assets", 1], ["risk0", 1], ["output0", 1]]
static var p_size := 0
static var at := _places()       ## name -> first place in p


static func _places() -> Dictionary:
	var d := {}; var i := 0
	for r: Array in P: d[r[0]] = i; i += r[1]
	p_size = i
	return d


## One country.
class Land extends RefCounted:
	var id := ""
	var x := PackedFloat64Array()
	var p := PackedFloat64Array()
	var laws: Array = []         ## instruments, see Instruments
	var next := 1                ## number of the next law
	var src := {}                ## for each published figure: [value, year, 1 published or 0 nobody publishes it]

	func copy() -> Land:
		var c := Land.new(); c.id = id; c.x = x.duplicate(); c.p = p; c.laws = laws.duplicate(true); c.next = next; c.src = src
		return c

	## Whether anybody publishes this figure for this country. If not, a stand-in is used inside and nobody outside is told a value.
	func known(what: String) -> bool:
		return not src.has(what) or int(src[what][2]) == 1

	## A condition as people would read it.
	func level(c: int) -> float:
		return CoreTables.from_z(c, p[int(CoreState.at["z0"]) + c] + x[Z + c])

	## A figure that laws and questions can name; null if nobody knows it.
	## What money spent still buys, against the start: less when goods are dearer through taxes or customs.
	func buys() -> float: return maxf(1e-6, 1.0 - x[NOW + N_DEAR])


	func figure(what: String) -> Variant:
		match what:
			"output": return x[NOW + N_OUTPUT]
			"debt": return (x[DEBT] + x[DEBT + 1]) / x[NOW + N_OUTPUT] * 100.0 if known("debt") else null
			"balance": return (x[NOW + N_TAKEN] - x[NOW + N_SPENT]) / x[NOW + N_OUTPUT] * 100.0
			"unemployment": return x[NOW + N_JOBLESS] * 100.0 if known("unemployment") else null
			"poverty": return CoreAccounts.poor(self, 3.0) * 100.0 if known("poverty") else null
			"inflation": return x[INFLATION] * 100.0
			"wealth": return x[FUND] / x[NOW + N_OUTPUT] * 100.0 if known("assets") else null
			"bad_loans": return x[BAD] * 100.0 if known("bad_loans") else null
			"population": return x[NOW + N_POP]
		var c := CoreTables.conds.find(what)
		return null if c < 0 or not known(what) else level(c)


var lands: Array[Land] = []
var index := {}                  ## id -> place in lands
var month := 0                   ## months since the start
var year0 := 2026
var seed := 1
var luck := true                 ## false: no dice, for comparing causes
var market := 1.0                ## what the world buys, against what all would sell it at their prices: links the trade of all countries (Core.step)
var level := 0.0                 ## the price of all countries together, each counted by what it buys abroad: trade goes by who is dearer than the others, not by all being dear
var lopsided := 1.0              ## what the statistics of the start have sold against bought, a fact of the start
var front := 0.0                 ## best practice of the world, log against the start: moved by all who do research (Know)
var front0 := 0.0                ## where it stood at the start, on the scale of know-how
var effort0 := 0.0               ## how many did research at the start
var pull: Array = []             ## for each money that others use or follow: [strain, inflation beyond its start, what strain did to it so far, inflation from new money] of those who make it
var parts := 1                   ## steps a month; 2 is for checking that the story does not hang on the step
var record: Array = []           ## every command, so that a game can be played again


## Chance that belongs to one country, one matter and one month, and to nothing else: new dice elsewhere change no game. Mean 0, deviation 1.
func dice(land: int, matter: int, when: int) -> float:
	var h := _mix(_mix(_mix(seed * 1000003 + land) + matter) + when)
	var u := (float(h & 0xFFFFFFFFFFFFF) + 0.5) / 4503599627370496.0
	var v := float(_mix(h + 1) & 0xFFFFFFFFFFFFF) / 4503599627370496.0
	return sqrt(-2.0 * log(u)) * cos(TAU * v)


static func _mix(v: int) -> int:      # splitmix64; the product may overflow, which is meant
	v += -7046029254386353131
	v = (v ^ ((v >> 30) & 0x3FFFFFFFF)) * -4658895280553007687
	v = (v ^ ((v >> 27) & 0x1FFFFFFFFF)) * -7723592293110705685
	return v ^ ((v >> 31) & 0x1FFFFFFFF)


# --- Saves: by name, so that a later version can add and drop ------------------------------------------------------

const FORMAT := 2

func pack() -> Dictionary:
	var d := {"format": FORMAT, "month": month, "year0": year0, "seed": seed, "luck": luck, "parts": parts, "market": market, "level": level, "front": front, "record": record.duplicate(true), "lands": {}}
	for l in lands:
		var c := {"laws": l.laws.duplicate(true), "next": l.next}
		for t: Array in TABLE: c[t[0]] = l.x.slice(t[1], t[1] + t[2])
		d["lands"][l.id] = c
	return d


## Puts a saved game into this state, which must already hold the same countries (facts of the start are not saved, they come with the game).
## Returns what did not fit, by name; empty = everything.
func unpack(d: Dictionary) -> PackedStringArray:
	var odd := PackedStringArray()
	if int(d.get("format", 0)) != FORMAT: odd.append("format"); return odd
	month = d["month"]; year0 = d["year0"]; seed = d["seed"]; luck = d["luck"]; parts = d["parts"]; market = d["market"]; level = d["level"]; front = d["front"]; record = (d["record"] as Array).duplicate(true)
	for id: String in d["lands"]:
		if not index.has(id): odd.append(id); continue
		var l := lands[index[id]]; var c: Dictionary = d["lands"][id]
		l.laws = (c["laws"] as Array).duplicate(true); l.next = c["next"]
		for t: Array in TABLE:
			var v: Variant = c.get(t[0])
			if v == null or (v as PackedFloat64Array).size() != t[2]: odd.append("%s.%s" % [id, t[0]]); continue
			for i: int in t[2]: l.x[t[1] + i] = v[i]
	return odd
