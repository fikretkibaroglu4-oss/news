class_name CoreAccounts
extends RefCounted
## Money. Ten kinds of household, firms with their banks, the state, abroad: what one pays another receives, so all claims add up to nothing at any time.
## Output is what machines, roads, schooled people and knowhow can make; what is bought moves it around that for a few years. What is bought is what
## households spend of what they earn, what firms invest, what the state buys, what foreigners buy minus what is bought from them: no multiplier is written anywhere.

const S := preload("res://core/state.gd")
const I := preload("res://core/instruments.gd")
const FIRMS := 10
const STATE := 11
const ABROAD := 12
const LINE := ["pay tax", "profit tax", "tax on goods", "customs", "other income", "aid", "tobacco tax", "health", "schools", "safety", "roads", "offices", "arms", "subsidies", "pensions", "benefits", "gifts by new laws", "meals", "interest", "eaten by inflation", "written off by lenders", "offices for new laws", "new money", "banks rescued", "taken from the wealth of the state", "debt abroad dearer", "research"]
const FUND_EARNS := 0.03        ## what the wealth of a state brings above inflation (C: 3 to 4 percent, large funds since 1998)
const ALPHA := 0.35             ## part of machines in output (Gollin 2002)
const ROADS := 0.106            ## output gained from public capital (Bom and Ligthart 2014, meta-analysis)
const WEAR := 0.05              ## machines and buildings of firms that wear out in a year
const ANSWER := 0.25            ## years until firms make what is asked for
const OKUN := 0.4               ## jobs lost for each point of output below what is possible (Ball, Leigh and Loungani 2017: 0.4 to 0.5 in rich countries, less in poor)
const GIVES := 0.5              ## speed at which a central bank goes on moving interest and the currency while strain lasts, a year: a slump of the usual kind is over in three to four years; without one only prices do it, far slower (Money)
const BANK := 1.3             ## the same for one percent of strain today, before prices move: central banks raise interest by half to one point for it, and a point costs 1.7 percent of investment (Taylor 1993; Christiano, Eichenbaum and Evans 2005)
const TRADE := 1.0              ## trade lost for one percent of price (Hooper, Johnson and Marquez 2000: about one, both ways together)
const WORKS_LESS := 0.25        ## hours and effort lost for what a tax leaves less of pay (Chetty 2012: 0.33 and 0.25)
const INVESTS_LESS := 0.5       ## investment lost for what a tax leaves less of profit
const MOST_TAX := 0.9           ## part of pay and profit that can be taken at most: beyond it nobody declares any (D)
const HIDES := 0.25             ## part of the base that goes into hiding for what a tax on goods adds (D)
const SMOKES_LESS := 0.45       ## tobacco not bought for one percent of price (IARC 2011: 0.4 rich, 0.5 poor)
const TOBACCO := 0.08           ## of what homes spend, if all smoked: nearly 2 percent in Europe, where a quarter do (C: Eurostat household accounts 2022)
const DUTY := 0.45              ## of the price of tobacco that is tax today (C: WHO, world mean about 0.6 rich, 0.35 poor)
const NORMAL := 0.03            ## growth at which households' savings keep step with income
const HABIT := [0.1, 0.1, 0.2, 0.2, 0.4, 0.4, 0.7, 0.7, 1.2, 1.2]      ## years until spending follows income: the poor at once, the rich late (C: Jappelli and Pistaferri 2010)
const WAITS := [0.0, 0.0, 0.1, 0.1, 0.2, 0.2, 0.3, 0.3, 0.35, 0.35]      ## spending put off for one percent of price, as money is dear: together a quarter of what firms put off (Christiano, Eichenbaum and Evans 2005); who has nothing set aside cannot wait (D)
const RUNS := [0.5, 0.5, 0.3, 0.3, 0.15, 0.15, 0.08, 0.08, 0.05, 0.05] ## part of savings above or below normal that is spent in a year (C: 3 to 5 cents of wealth for owners, far more for the poor)


## Output that can be made without strain.
static func could(l: CoreState.Land, work: float) -> float:
	var x := l.x; var p := l.p; var at := CoreState.at; var b: int = at["base"]; var n := S.NOW
	var roads := (x[S.CAPITAL + 1] / x[n + S.N_POP]) / (p[at["capital0"] + 1] / p[b + S.N_POP])
	return p[at["output0"]] * pow(x[S.CAPITAL] / p[at["capital0"]], ALPHA) * pow(x[n + S.N_MADE] * work / p[b + S.N_MADE], 1.0 - ALPHA) * pow(roads, ROADS) * exp(x[S.Z + 12])


## One step of everybody's money. `cost`: what services cost a year, from CoreServices. Every payment has a payer and a receiver.
static func step(l: CoreState.Land, o: PackedFloat64Array, cost: PackedFloat64Array, w: CoreState, dt: float) -> void:
	var market := w.market; var level := w.level; var pull := CoreMoney.pull(w, l)
	var x := l.x; var p := l.p; var at := CoreState.at; var n := S.NOW; var b: int = at["base"]
	var flow := PackedFloat64Array(); flow.resize(S.ACCOUNTS)
	var paid := x[S.PAID]; var clean := x[n + S.N_REACH] / p[b + S.N_REACH]; var give: int = at["give"]; var take: int = at["take"]; var use: int = at["use"]; var y0 := p[at["output0"]]
	# --- who works, for how much
	var gap := x[S.GAP]; var jobless := maxf(0.0, 1.0 - (1.0 - p[at["jobless"]]) * exp(OKUN * gap))
	var keep := PackedFloat64Array(); keep.resize(S.HOMES); var weight := PackedFloat64Array(); weight.resize(S.HOMES); var sum := 0.0; var work := 0.0; var workers := 0.0
	var child := p[at["habits"] + 2] * (x[S.HABIT + 2] - 1.0) * 0.66 * I.SPLIT; var all0 := 0.0
	for h in S.HOMES:
		keep[h] = clampf(p[at["pay_tax"] + h] * clean + o[I.O_PAY_TAX + h] * clean, 0.0, MOST_TAX)
		var emp := x[n + S.N_FORCE + h] * (1.0 - minf(1.0, jobless * p[at["idle"] + h])); workers += emp
		var did := maxf(0.0, emp + x[n + S.N_KIDS + h] * child) * p[at["skill"] + h]; all0 += emp * p[at["skill"] + h]
		weight[h] = did; sum += did; work += did * pow((1.0 - keep[h]) / (1.0 - p[at["pay_tax"] + h]), WORKS_LESS)
	work /= maxf(1e-9, all0)
	var can := could(l, work); var y := can * (1.0 + gap); var wages := p[at["wage"]] * y; var pay := wages / maxf(1e-9, sum)
	x[n + S.N_COULD] = can; x[n + S.N_OUTPUT] = y; x[n + S.N_JOBLESS] = jobless; x[n + S.N_WORKERS] = workers
	var idx := x[n + S.N_POP] * pay / (p[b + S.N_POP] * p[b + S.N_PAY])      # present law: so much for each head, in step with pay
	# --- what the state buys and pays
	var line := PackedFloat64Array(); line.resize(S.LINES)
	for s in S.SERVED: line[7 + s] = cost[s * 3] + cost[s * 3 + 1] + cost[s * 3 + 2]
	line[10] = maxf(0.0, p[give + 3] * y0 * idx + o[I.O_ROADS]) * paid; line[11] = p[give + 4] * y0 * idx * paid; line[12] = p[give + 5] * y0 * idx * paid; line[13] = p[give + 6] * y * paid; line[21] = o[I.O_RUN] * paid
	line[26] = o[I.O_RESEARCH] * paid; var old0 := p[at["old0"]]; var aged := pow(maxf(1.0, _old(x) / old0), p[at["pension_law"]] - 1.0)      # present law already has people work longer and pensions grow slower as more of them are old (Ageing Report)
	var public_pay := cost[0] + cost[3] + cost[6] + 0.5 * (line[11] + line[12]) + line[21] + 0.5 * line[26]
	var bought := 0.0
	for k in range(7, 13): bought += line[k]
	bought += line[21] + line[26] - public_pay
	# --- households: earn, receive, pay tax
	var income := PackedFloat64Array(); income.resize(S.HOMES); var kind := PackedFloat64Array(); kind.resize(S.HOMES); var spent := 0.0; var smoke: float = x[S.HABIT]
	for h in S.HOMES:
		spent += x[S.LIVING + h]
		var pens := p[at["pension"] + h] * x[n + S.N_OLD + h] * pay * paid * aged; var ben := p[at["benefit"] + h] * x[n + h] * pay * paid; var gift := o[I.O_GIVE + h] * paid
		line[14] += pens; line[15] += ben; line[16] += gift; kind[h] = o[I.O_MEALS + h] * paid; line[17] += kind[h]
		income[h] = weight[h] * pay + pens + ben + gift + p[at["remit"] + h] * y
	bought += line[17]
	# --- taxes on what is bought. Dearer goods leave less for the same money; part of the trade hides, all of it where the state is weak.
	var t0 := p[take + 1] * y0 / p[at["living0"]]; var add := o[I.O_TAX + 1]; var goods_rate := (t0 * clean + maxf(-t0, add * clean * exp(-HIDES * absf(add) * 4.0))) / (1.0 + add)
	var tob := o[I.O_TAX + 3]; var tob_base := TOBACCO * spent * p[at["habits"]] * minf(smoke, 1.0 / (TOBACCO * (1.0 + maxf(-0.9, tob)))); line[6] = tob_base * tob * clean - TOBACCO * spent * p[at["habits"]] * (1.0 - smoke) * DUTY
	line[2] = goods_rate * spent
	var before := could(l, 1.0)      # what trade and investment go by: size of the economy
	var price := x[S.PRICE]; var dear := CoreMoney.dear(l, gap, pull); var customs := maxf(-p[take + 2] / p[use + 2], o[I.O_TAX + 2])      # a tax can be lowered to nothing; less would be a gift
	var invest := p[use] * before * exp(x[S.Z + 11] - dear + CoreBanks.help(l)) * pow(maxf(0.0, 1.0 - maxf(-p[at["profit_rate"]], o[I.O_TAX]) / maxf(0.05, 1.0 - p[at["profit_rate"]])), INVESTS_LESS)
	var offered := p[use + 1] * before * exp(-TRADE * (price - level)); var sold := offered * market
	var wedge := line[2] + line[6] - t0 * spent
	var home := (spent - wedge) + invest + bought; var home0 := (p[use + 3] + p[use]) * y0 + p[at["bought0"]]
	var part := p[use + 2] * y0 / (home0 + p[use + 1] * y0); var cheap := part * exp(TRADE * (price - level))
	var imports := (home + sold) * cheap / (1.0 - part + cheap) / (1.0 + customs)      # the part of all that is sold here and from here that comes from abroad: more when it is cheaper, never more than all. Customs: the same money buys less
	line[3] = imports * maxf(0.0, p[take + 2] / p[use + 2] + customs) * clean; var dearer := line[3] - imports * p[take + 2] / p[use + 2] * clean
	home -= dearer; wedge += dearer
	# When everybody works, no more can be made, whatever is paid for it: the rest comes from abroad.
	var room := maxf(0.03, p[at["jobless"]]) / OKUN; imports += maxf(0.0, home + sold - imports + public_pay - can * (1.0 + room))
	line[4] = p[take + 3] * y; var earns := FUND_EARNS * (x[S.FUND] - p[at["assets"]] * y); line[4] += earns; line[22] = x[S.COIN] * y; line[23] = x[S.RESCUE]      # banks are put back on their feet within about a year
	x[S.RESCUE] -= line[23] * dt
	line[5] = p[take + 4] * y0 * x[n + S.N_POP] / p[b + S.N_POP]
	# --- firms: what is left is profit, part of it goes to the owners
	var interest := x[S.RATE] * maxf(0.0, x[S.DEBT] + x[S.DEBT + 1]); var home_part := x[S.DEBT] / maxf(1e-9, x[S.DEBT] + x[S.DEBT + 1])
	var profit := y + wedge - wages - line[2] - line[6] - line[3] - (line[4] - earns) + line[13]
	line[1] = maxf(0.0, profit) * clampf(p[at["profit_rate"]] * clean + o[I.O_TAX] * clean, 0.0, MOST_TAX)
	var out := p[at["payout"]] * maxf(0.0, profit - line[1] + interest * home_part * (1.0 if x[S.TALKS] <= 0.0 else 0.0) - p[at["interest0"]] * y)
	# --- write it down: from, to
	flow[FIRMS] += spent + bought + sold + line[13] - (wages - public_pay) - line[2] - line[6] - line[3] - (line[4] - earns) - line[1] - imports - out + line[23]
	flow[ABROAD] += imports - sold - line[5] - earns
	flow[STATE] -= bought + public_pay + line[13] + line[23]
	for h in S.HOMES:
		var own := out * p[at["owners"] + h] + p[at["owners_extra"]] * y * p[at["owners"] + h]; var tax := keep[h] * (weight[h] * pay + own)
		var lost := line[22] * x[S.LIVING + h] / spent      # new money is paid by all who hold money, as it buys less
		line[0] += tax; income[h] += own - tax - lost
		flow[h] += income[h] - x[S.LIVING + h]; flow[ABROAD] -= p[at["remit"] + h] * y + p[at["owners_extra"]] * y * p[at["owners"] + h]
		var aim: float = p[at["spend_rate"] + h] * income[h] * (1.0 + NORMAL * HABIT[h]); var usual := (1.0 - p[at["spend_rate"] + h]) / NORMAL
		aim *= exp(-WAITS[h] * dear)
		aim += RUNS[h] * (x[S.PURSE + h] + usual * (p[at["income0"] + h] - income[h]))
		x[S.LIVING + h] += (maxf(0.0, aim) - x[S.LIVING + h]) * (1.0 - exp(-dt / HABIT[h]))
	flow[STATE] += line[0] + line[1] + line[2] + line[3] + line[4] + line[5] + line[6] + line[22] - line[14] - line[15] - line[16]
	line[18] = interest
	# --- the state's debt and who holds it
	var struck := x[n + S.N_LOST]; var due := CoreAccounts._borrow(l, o, line, flow, interest, home_part, dt); struck = (x[n + S.N_LOST] - struck) * home_part / y
	for a in S.ACCOUNTS: x[S.PURSE + a] += flow[a] * dt
	for k in S.LINES: x[S.LEDGER + k] += line[k] * dt
	var tight := 1.0 / (1.0 - minf(0.95, gap * OKUN / maxf(0.01, p[at["jobless"]]))) if gap > 0.0 else 1.0      # the fewer are left to hire, the more goes into prices (bent Phillips curve: Benigno and Eggertsson 2023)
	# --- what is made follows what is asked for; strain drives up what money and goods cost
	var asked := home + sold - imports + public_pay
	x[S.GAP] += (asked / can - 1.0 - gap) * (1.0 - exp(-dt / ANSWER)); var was := x[S.PRICE]; CoreMoney.step(l, gap, tight, pull, dt)
	if CoreLenders.foreign(l) and CoreMoney.own(l): _revalue(l, was - x[S.PRICE])
	x[n + S.N_RESEARCH] = (CoreKnow.searches(l) + line[26]) / pay
	CoreKnow.step(w, l, invest, dt); CoreBanks.step(w, w.index[l.id], l, dear, struck, w.month, dt)
	x[S.CAPITAL] += invest * dt - x[S.CAPITAL] * (1.0 - exp(-WEAR * dt)); x[S.CAPITAL + 1] += line[10] * dt * clampf(clean, 0.0, 1.5) - x[S.CAPITAL + 1] * (1.0 - exp(-CoreServices.WEAR_ROADS * dt))
	# --- habits that tax and ban move
	for i: int in [0, 2]:
		var aim := 1.0 - o[I.O_OBEY + i]
		if i == 0: aim *= pow(1.0 + maxf(-0.9, tob), -SMOKES_LESS)
		x[S.HABIT + i] += (aim - x[S.HABIT + i]) * (1.0 - exp(-dt / 1.0))
	x[S.HARM] += (x[S.HABIT] - x[S.HARM]) * (1.0 - exp(-dt / 12.0))      # half the extra danger is gone after about eight to ten years without (Jha and others 2013)
	x[n + S.N_PAY] = pay; x[n + S.N_INVEST] = invest; x[n + S.N_TRADE] = sold - imports; x[n + S.N_BOUGHT] = imports; x[n + S.N_OFFERED] = offered; x[n + S.N_MEALS] = o[I.O_COVER]
	x[n + S.N_TAKEN] = line[0] + line[1] + line[2] + line[3] + line[4] + line[5] + line[6]; x[n + S.N_SPENT] = due
	x[n + S.N_DEAR] = wedge / maxf(1e-9, spent)
	_drivers(l, kind, x[n + S.N_DEAR], dt)


static func _old(x: PackedFloat64Array) -> float:
	var a := 0.0; var f := 0.0
	for h in S.HOMES: a += x[S.NOW + S.N_OLD + h]; f += x[S.NOW + S.N_FORCE + h]
	return a / maxf(1e-9, f)


## Debt in the money of others weighs more when one's own is worth less, and the other way round: a gain or loss between the state and those abroad.
static func _revalue(l: CoreState.Land, fell: float) -> void:
	var x := l.x; var d := x[S.DEBT + 1] * (exp(fell * 0.5) - 1.0)      # half of what PRICE moves is the currency (Money)
	x[S.DEBT + 1] += d; x[S.PURSE + STATE] -= d; x[S.PURSE + ABROAD] += d; x[S.LEDGER + 25] += d


## The state's purse: what it lacks it takes from its wealth and borrows, as far as somebody lends; then, if the money is its own, it makes some. Returns all it spends, interest included.
static func _borrow(l: CoreState.Land, o: PackedFloat64Array, line: PackedFloat64Array, flow: PackedFloat64Array, interest: float, home_part: float, dt: float) -> float:
	var x := l.x; var p := l.p; var at := CoreState.at; var n := S.NOW; var y := x[n + S.N_OUTPUT]; var swing := p[at["swing"]]
	var taken := line[0] + line[1] + line[2] + line[3] + line[4] + line[5] + line[6]; var spend := 0.0
	for k in range(7, 18): spend += line[k]
	spend += line[21] + line[26]
	x[n + S.N_TAKEN] = taken
	var debt := x[S.DEBT] + x[S.DEBT + 1]; var most := CoreLenders.limit(l); var full := spend / maxf(1e-6, x[S.PAID]); var talks := x[S.TALKS] > 0.0; var own := CoreMoney.own(l)
	# Interest. In talks it is not paid but written on top of what is owed.
	flow[FIRMS] += interest * home_part; flow[ABROAD] += interest * (1.0 - home_part); flow[STATE] -= interest
	var lack := spend + interest + line[23] - taken - line[22]
	# Inflation pays part of every debt: of what is owed abroad in the money of others only what that loses.
	var rise := x[S.INFLATION]; var far_rise := minf(rise, CoreLenders.ABROAD_LOSES) if CoreLenders.foreign(l) else rise
	var eaten0 := x[S.DEBT] * rise; var eaten1 := x[S.DEBT + 1] * far_rise; var eaten := eaten0 + eaten1
	flow[FIRMS] -= eaten0; flow[ABROAD] -= eaten1; flow[STATE] += eaten; line[19] = eaten
	# What can be paid next month: all of it, or what comes in, what there is, what is lent and what can be made.
	var aim := 1.0; var coin := minf(o[I.O_COIN], CoreMoney.most(l)) if own else 0.0; var fund := maxf(0.0, x[S.FUND]); var sell := 0.0
	var can := (maxf(0.0, most - fund - debt * (1.0 - dt / CoreLenders.TERM)) if not talks else 0.0) / dt + fund / dt
	var want := full + line[23] - taken + (interest + debt / CoreLenders.TERM if not talks else 0.0)
	if want > can:
		sell = 1.0      # nobody lends more: what the state owns goes first
		if own and o[I.O_COIN] >= 0.0: coin = clampf((want - can) / y, coin, CoreMoney.most(l))      # a state that makes its own money does not leave its soldiers unpaid
		var short := want - can - coin * y
		if short > 0.0:
			aim = maxf(0.0, 1.0 - short / full)
			var hardest := 1.0 - CoreLenders.TURN_OVER      # below this it no longer turns over what it takes in, it stops paying interest instead
			if not talks and aim * full < taken * hardest: x[S.TALKS] = p[at["talk_years"]]; aim = clampf((taken + coin * y) / full, 0.0, 1.0)
	x[S.PAID] += (aim - x[S.PAID]) * (1.0 - exp(-dt / 0.25)); x[S.COIN] += (coin - x[S.COIN]) * (1.0 - exp(-dt / 0.25))
	# Wealth and debt share what is lacking, and a surplus, by their size. Who lends the rest: at home and abroad as before.
	var more := (lack - eaten) * dt; var part := fund / maxf(1e-9, fund + debt); var moved := more * (maxf(part, sell) if more > 0.0 else part)
	if more < 0.0 and more - moved < -debt: moved = more + debt      # no more can be paid back than is owed
	moved = minf(moved, fund); x[S.FUND] -= moved; line[24] = moved / dt; more -= moved
	var abroad := x[S.DEBT + 1] / debt if debt > 1e-9 else 0.0
	x[S.DEBT] += more * (1.0 - abroad); x[S.DEBT + 1] += more * abroad
	# The price of lending follows the danger, as old debt is replaced by new.
	var risk := CoreLenders.extra(debt, most, swing)
	x[S.ODD] *= exp(-CoreLenders.CALM * dt)
	x[S.RATE] += (maxf(0.0, CoreLenders.expected(l) + CoreLenders.WORLD_RATE + risk + x[S.ODD]) - x[S.RATE]) * (1.0 - exp(-dt / CoreLenders.TERM))
	x[n + S.N_LIMIT] = most; x[n + S.N_RISK] = risk
	if talks:
		x[S.TALKS] -= dt
		if x[S.TALKS] <= 1e-9:
			x[S.TALKS] = 0.0
			var left := CoreLenders.settle(most, swing); debt = x[S.DEBT] + x[S.DEBT + 1]
			if left < debt:
				var gone := debt - left; line[20] = gone / dt; x[n + S.N_LOST] += gone; var home := x[S.DEBT] / debt
				flow[FIRMS] -= gone * home / dt; flow[ABROAD] -= gone * (1.0 - home) / dt; flow[STATE] += gone / dt
				x[S.DEBT] *= left / debt; x[S.DEBT + 1] *= left / debt
	return spend + interest + line[23]


## Everything the conditions ask of money, as logs against the start.
static func _drivers(l: CoreState.Land, kind: PackedFloat64Array, wedge: float, dt: float) -> void:
	var x := l.x; var p := l.p; var at := CoreState.at; var n := S.NOW; var d := S.DRIVE; var pop := x[n + S.N_POP]; var b: int = at["base"]
	var per := PackedFloat64Array(); per.resize(S.HOMES); var all := 0.0; var young := 0.0; var kids := 0.0; var mean := 0.0
	for h in S.HOMES:
		var heads := x[n + h]
		if heads <= 0.0: continue
		per[h] = maxf(1e-12, (x[S.LIVING + h] * (1.0 - wedge) + kind[h]) / heads); var v := log(per[h]); all += heads * v; young += x[n + S.N_KIDS + h] * v; kids += x[n + S.N_KIDS + h]; mean += heads * per[h]
	x[d + 13] = all / pop; x[d + 14] = young / maxf(1e-9, kids)
	var now := log(x[n + S.N_OUTPUT] / pop); x[d + 15] = now
	var g := 0.0; var pairs := 0.0
	for i in S.HOMES:
		if x[n + i] > 0.0:
			for j in i:
				if x[n + j] > 0.0: pairs += x[n + i] * x[n + j] * absf(per[i] - per[j])
	g = clampf(pairs / (pop * mean), 1e-4, 0.9999); x[n + S.N_GINI] = g; x[d + 22] = log(g / (1.0 - g))
	x[d + 19] = log((x[S.CAPITAL + 1] / pop) / (p[at["capital0"] + 1] / p[b + S.N_POP])); x[d + 20] = x[n + S.N_MOTHERS]
	x[d + 21] = log(maxf(0.002, x[n + S.N_JOBLESS]))
	if dt > 0.0:
		var grew := (now - x[S.GREW + 2]) / dt; x[S.GREW] += (grew - x[S.GREW]) * (1.0 - exp(-dt / 1.5)); x[S.GREW + 1] += (grew - x[S.GREW + 1]) * (1.0 - exp(-dt / 7.0))
	x[S.GREW + 2] = now; x[d + 23] = x[S.GREW] - x[S.GREW + 1]
	var s: float = p[at["habits"]]; x[d + 24] = log(1.0 + s * x[S.HARM] * 1.5); x[d + 25] = p[at["habits"] + 2] * (x[S.HABIT + 2] - 1.0)
	x[d + 26] = x[n + S.N_MEALS]; x[d + 27] = x[n + S.N_RISK]


## Share of people who live on less than so many dollars a day (buying power of 2021).
static func poor(l: CoreState.Land, line: float) -> float:
	var sum := 0.0; var at := CoreState.at; var cut := line * 365.0 * 1.2 / l.p[at["ppp"]] / l.buys()
	for h in S.HOMES:
		var heads := l.x[S.NOW + h]
		if heads > 0.0: sum += heads * CoreLenders.normal(log(cut / maxf(1e-9, l.x[S.LIVING + h] * 1e6 * l.p[at["survey"]] / heads)) / l.p[at["spread"] + h])
	return sum / l.x[S.NOW + S.N_POP]
