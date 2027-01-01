class_name SimPolitics
extends RefCounted
## Elections, the fall of governments, and the goals a government is judged on.
## Static functions over a Sim: the state stays in one place, `sim.s`.


const GRACE := 10   ## months a new government is given before unrest can end it
const GOALS := 3        ## open at once
const DROP_COST := 2.0  ## approval points for giving up a promise


static func step(sim: Sim) -> void:
	var pid: String = sim.s["player"]
	var now := int(sim.s["month"])   # the vote is counted when its own month ends
	for id: String in sim.data:
		var e: Dictionary = sim.data[id].get("election", {})
		if id == pid and sim.invaded(id) and not e.is_empty() and Sim.months_until(e, now) == 0:
			sim.s["vote_at"] = 99999   # owed: held four months after the fighting stops
		if not sim.votes(id):
			continue
		if id == pid and int(sim.s["vote_at"]) == 99999:
			sim.s["vote_at"] = now + 4
		var at := (int(e["year"]) - 2026) * 12 + int(e["month"]) - 1
		var every := int(e["term"]) * 12
		var late: bool = id == pid and int(sim.s["vote_at"]) >= 0
		if (late and now != int(sim.s["vote_at"])) or (not late and (now < at or (now - at) % every != 0)):
			continue
		if late: sim.s["vote_at"] = -1
		var c: Dictionary = sim.s["c"][id]
		var win := sim.rng.randf() < win_chance(sim, id)
		SimParliament.vote(sim, id, "apart" if not (sim.data[id].get("renewal", {}) as Dictionary).is_empty() and win else ("kept" if win else "lost"))
		if id == pid:
			sim.s["report"]["election"] = win
			if win:
				sim.s["terms"] = int(sim.s["terms"]) + 1
				sim._outcome("Election", "Voters returned your government to office.", "done")
				SimEffects.bump(sim, pid, "approval", 4.0, "Election victory")
				SimLegacy.award(sim, "Won the election", 8)
				SimRival.setup(sim, 42.0)   # the loser goes, and somebody new steps forward
			else:
				end_term(sim, "election", "You lost the election", "Voters chose a new government. Approval stood at %d percent on polling day." % roundi(float(c["approval"])))
		else:
			if not win:
				c["approval"] = 54.0
				SimEffects.shift_rel(sim, id, pid, sim.rng.randf_range(-8.0, 8.0))
			SimWorld.report_news(sim, SimText.vary(sim, id, ["%s: the government wins re-election.", "%s returns its government to office.", "%s: voters stay with the government."] if win else ["%s: the government loses the election.", "%s votes its government out.", "%s: the opposition wins the election."]) % sim.country_name(id),
				"Approval was %d percent" % roundi(float(c["approval"])) if win else _reason(sim, id), [id], 2 + int(float(c["gdp"]) > 1500.0))
	SimParliament.step(sim)
	var mine: Dictionary = sim.me()
	# Fragile states live with little order; what topples a government is a fall below what people are used to.
	var short := breaking_point(sim) - float(mine["stability"])
	sim.s["strain"] = int(sim.s.get("strain", 0)) + 1 if short > 0.0 else 0
	# Nobody falls overnight: the briefing warns first, and there are two months to steady things.
	if sim.s["over"].is_empty() and int(sim.s["strain"]) > 2 and int(sim.s["office"]) >= GRACE and sim.rng.randf() < short * 0.02:
		end_term(sim, "ousted", "Your government has fallen", "Public order had broken down and the government could no longer carry out its decisions.")
	lenders(sim)


## What weighed most on a government that lost.
static func _reason(sim: Sim, id: String) -> String:
	var c: Dictionary = sim.s["c"][id]
	var b: Dictionary = sim.s["b"][id]
	if float(c["inflation"]) > maxf(5.0, float(b["inflation"]) + 2.0): return "Prices had risen faster than wages"
	if float(c["unemployment"]) > float(b["unemployment"]) + 1.0: return "Too many people had lost their jobs"
	if float(c["growth"]) < float(b["growth"]) - 1.0: return "The economy had slowed"
	return SimText.vary(sim, id, ["Voters wanted a change", "The campaign turned on trust in the government", "Turnout among its own supporters fell"])


## Lenders ask for more as the deficit and the debt grow. Three months at a price no state can pay, and it has to ask for a rescue.
static func lenders(sim: Sim) -> void:
	var pid: String = sim.s["player"]
	var over := maxf(0.0, minf(-3.0, float(sim.s["b"][pid]["balance"])) - float(sim.me()["balance"]))
	sim.s["credit"] = int(sim.s.get("credit", 0)) + 1 if SimBudget.risk(sim, pid) > SimBudget.CRISIS and not sim.s["flags"].has("rescue") else 0
	if int(sim.s["credit"]) <= 3:
		return
	sim.s["credit"] = 0
	if sim.s["flags"].has("default"):   # nobody is trusted with a second rescue
		end_term(sim, "ousted", "Your government has fallen", "Lenders stopped for the second time in five years. The price of another rescue was a new government.")
		return
	sim.s["flags"]["rescue"] = int(sim.s["month"]) + 18
	sim.s["flags"]["default"] = int(sim.s["month"]) + 60
	sim._outcome("Lenders stop lending", "Nobody would buy the government’s bonds at a rate it could pay. Spending was cut at once as the price of a rescue.", "failed")
	SimEffects.apply(sim, [{"m": "balance", "shift": over + 1.0, "for": 24}, {"m": "growth", "shift": -1.5, "for": 12}, {"m": "unemployment", "shift": 2.0, "for": 18}, {"m": "approval", "now": -12.0}, {"m": "approval", "shift": -10.0, "for": 24}, {"m": "stability", "now": -6.0}], pid, {}, "Lenders stop lending")


## How likely the sitting government is to win a vote held today.
static func win_chance(sim: Sim, id: String) -> float:
	# Where voting is not free, the field tilts toward the government: it can lose, but only when it is deeply unpopular.
	var tilt := maxf(0.0, Sim.FREE - float(sim.s["c"][id]["freedom"])) * 0.55
	var rival := (float(sim.s["rival"]["standing"]) - 50.0) * 0.1 if id == sim.s["player"] and sim.s.has("rival") else 0.0
	return 1.0 / (1.0 + exp(-(float(sim.s["c"][id]["approval"]) - 46.0 + tilt - rival) / 5.5))   # approval tells much about a vote, not everything


## Stability below which a government can fall. Fragile states live with little order, so theirs is lower.
static func breaking_point(sim: Sim) -> float:
	return minf(18.0, float(sim.s["b"][sim.s["player"]]["stability"]) * 0.55)


## What could end the government, while there is time to act: [[title, text, area to look at, urgent], ...].
static func warnings(sim: Sim) -> Array:
	var out := []
	var pid: String = sim.s["player"]
	var margin := float(sim.me()["stability"]) - breaking_point(sim)
	if margin < 0.0:
		out.append(["Your government could fall", "Public order is breaking down. Steady it within two months.", "security", true])
	elif margin < 4.0:
		out.append(["Order is wearing thin", "A little less stability and the government would be in danger.", "security", true])
	var risk := SimBudget.risk(sim, pid)
	if risk > SimBudget.CRISIS:
		out.append(["Lenders are losing patience", "They ask more than the state can pay. Cut the deficit within %d months or %s" % [maxi(1, 4 - int(sim.s.get("credit", 0))), "your government will fall." if sim.s["flags"].has("default") else "they will stop."], "economy", true])
	elif risk > 4.0:
		out.append(["Borrowing is getting dear", "Lenders ask %s more than usual, and firms and families pay it too." % SimText.percent(risk), "economy", risk > 8.0])
	var left := sim.months_to_election(pid)
	if left <= 6:
		var when := "this month" if left == 0 else "in %d month%s" % [left, "" if left == 1 else "s"]
		var odds := win_chance(sim, pid)
		out.append(["Election " + when, "On today’s approval, winning is %s." % Sim.chance_word(odds).to_lower(), "politics", odds < 0.4])
	var renewal := SimParliament.months_to_renewal(sim, pid)
	if renewal <= 6:
		out.append(["Legislative election " + ("this month" if renewal == 0 else "in %d month%s" % [renewal, "" if renewal == 1 else "s"]), "The seats behind you decide which bills pass. You hold %d percent." % roundi(SimParliament.share(sim, pid) * 100.0), "politics", false])
	return out


static func end_term(sim: Sim, kind: String, title: String, text: String) -> void:
	sim.s["over"] = {"kind": kind, "title": title, "text": text, "months": int(sim.s["month"]) + 1}


## The three promises a government starts with, the most pressing first. The player can trade them for others.
static func make_goals(sim: Sim) -> Array:
	return goal_pool(sim).slice(0, GOALS)


## Every promise that makes sense for the country as it stands.
static func goal_pool(sim: Sim) -> Array:
	var c := sim.me()
	var b: Dictionary = sim.s["b"][sim.s["player"]]
	var pool := []
	if float(c["inflation"]) > 5.0:
		pool.append([float(c["inflation"]) * 2.0, {"m": "inflation", "op": "<", "v": snappedf(maxf(3.0, float(c["inflation"]) * 0.65), 0.1), "title": "Lower inflation"}])
	if float(c["unemployment"]) > 4.0:
		pool.append([float(c["unemployment"]) * 1.6, {"m": "unemployment", "op": "<", "v": snappedf(float(c["unemployment"]) - maxf(0.5, float(c["unemployment"]) * 0.1), 0.1), "title": "Lower unemployment"}])
	if float(c["debt"]) > 30.0 and float(c["balance"]) > -4.0:   # with a wider deficit than this, the deficit comes first
		pool.append([float(c["debt"]) * 0.18, {"m": "debt", "op": "<", "v": snappedf(float(c["debt"]) - 3.0, 0.1), "title": "Lower public debt"}])
	if float(c["balance"]) < -2.0:
		pool.append([-float(c["balance"]) * 3.0, {"m": "balance", "op": ">", "v": snappedf(float(c["balance"]) * 0.6, 0.1), "title": "Cut the deficit"}])
	if float(c["stability"]) < 85.0:
		pool.append([60.0 - float(c["stability"]), {"m": "stability", "op": ">", "v": snappedf(float(c["stability"]) + 7.0, 1.0), "title": "Raise stability"}])
	pool.append([12.0 - float(c["growth"]), {"m": "growth", "op": ">", "v": snappedf(maxf(1.5, maxf(float(b["growth"]) + 0.8, float(c["growth"]) + 0.5)), 0.1), "title": "Raise growth"}])
	pool.append([5.0, {"m": "approval", "op": ">", "v": minf(75.0, maxf(55.0, snappedf(maxf(float(b["approval"]), float(c["approval"])) + 5.0, 1.0))), "title": "Raise approval"}])
	if float(c["integrity"]) < 75.0:
		pool.append([4.0, {"m": "integrity", "op": ">", "v": snappedf(float(c["integrity"]) + 8.0, 1.0), "title": "Reduce corruption"}])
	if float(c["freedom"]) < 75.0:
		pool.append([3.0, {"m": "freedom", "op": ">", "v": snappedf(float(c["freedom"]) + 8.0, 1.0), "title": "Widen freedom"}])
	# No promise that is true already, and none that was settled less than two years ago.
	pool = pool.filter(func(x: Array) -> bool:
		var g: Dictionary = x[1]
		return int(sim.s["cool"].get("goal:" + String(g["m"]), -1)) <= int(sim.s["month"]) and not ((float(c[g["m"]]) < float(g["v"])) if g["op"] == "<" else (float(c[g["m"]]) > float(g["v"]))))
	pool.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	return pool.map(func(x: Array) -> Dictionary:
		var g: Dictionary = x[1]
		g["from"] = float(c[g["m"]])
		g["since"] = int(sim.s["month"])
		g["by"] = int(sim.s["month"]) + 30
		g["state"] = "open"
		return g)


static func open_goals(sim: Sim) -> Array:
	return (sim.s["goals"] as Array).filter(func(g: Dictionary) -> bool: return g["state"] == "open")


## Goals the player could still promise: none that is open already.
static func goals_to_add(sim: Sim) -> Array:
	var busy := open_goals(sim).map(func(g: Dictionary) -> String: return g["m"])
	return goal_pool(sim).filter(func(g: Dictionary) -> bool: return not g["m"] in busy)


static func adopt(sim: Sim, m: String) -> void:
	if open_goals(sim).size() >= GOALS:
		return
	for g: Dictionary in goals_to_add(sim):
		if g["m"] == m:
			sim.s["goals"] = open_goals(sim) + [g]
			sim.s["agenda"] = SimDesk.make_agenda(sim)
			return


## A promise made this month can be taken back freely. An older one costs some trust.
static func drop(sim: Sim, m: String) -> void:
	for g: Dictionary in open_goals(sim):
		if g["m"] == m:
			sim.s["goals"].erase(g)
			if int(g["since"]) < int(sim.s["month"]):
				sim.me()["approval"] = maxf(2.0, float(sim.me()["approval"]) - DROP_COST)


## How far a goal has come, 0 to 1.
static func progress(sim: Sim, g: Dictionary) -> float:
	var from := float(g.get("from", g["v"]))
	var way := float(g["v"]) - from
	return 1.0 if g["state"] == "met" or absf(way) < 0.001 else clampf((float(sim.me()[g["m"]]) - from) / way, 0.0, 1.0)


static func check_goals(sim: Sim) -> void:
	for g: Dictionary in sim.s["goals"]:
		if g["state"] != "open":
			continue
		var v := float(sim.me()[g["m"]])
		if (v < float(g["v"])) if g["op"] == "<" else (v > float(g["v"])):
			g["hold"] = int(g.get("hold", 0)) + 1
			if int(g["hold"]) >= 3:
				g["state"] = "met"
				sim.s["cool"]["goal:" + String(g["m"])] = int(sim.s["month"]) + 24
				SimLegacy.award(sim, "Promise kept: " + String(g["title"]).to_lower(), 5)
				sim._outcome(g["title"], "Goal reached and held for three months.", "done")
				SimEffects.bump(sim, sim.s["player"], "approval", 5.0, "Goal met: " + String(g["title"]))
		else:
			g["hold"] = 0
			if int(sim.s["month"]) >= int(g["by"]):
				g["state"] = "missed"
				sim.s["cool"]["goal:" + String(g["m"])] = int(sim.s["month"]) + 12
				SimLegacy.award(sim, "Promise broken: " + String(g["title"]).to_lower(), -4)
				SimRival.shift(sim, 5.0)
				sim._outcome(g["title"], "The deadline passed without the promised result.", "failed")
				SimEffects.bump(sim, sim.s["player"], "approval", -5.0, "Goal missed: " + String(g["title"]))
