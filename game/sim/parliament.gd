class_name SimParliament
extends RefCounted
## The legislature: who sits in it, who backs the government, and how votes redraw it. Parties and seats at the start are the
## real ones of each country; where none are published the government is taken to hold half, so nothing else changes.
## Static functions over a Sim: the state stays in one place, `sim.s`. `s.house[id]` is {seats, gov, deals}, in the order of the data.

const LOOSE := ["Others", "Independents"]   ## gathered members without a common leadership: nobody can speak for them
const DEAL_MONTHS := 12


static func setup(sim: Sim) -> void:
	sim.s["house"] = {}
	for id: String in sim.data:
		var p: Array = sim.data[id].get("parliament", {}).get("parties", [])
		if not p.is_empty():
			sim.s["house"][id] = {"seats": p.map(func(x: Array) -> int: return int(x[2])), "gov": p.map(func(x: Array) -> int: return int(x[3])), "deals": {}}


static func known(sim: Sim, id: String) -> bool:
	return (sim.s["house"] as Dictionary).has(id)


## Every party with a seat: [{i, name, short, seats, role}], the government first, then those who agreed to back it, then the rest.
static func parties(sim: Sim, id: String) -> Array:
	var h: Dictionary = sim.s["house"][id]
	var out := []
	var names: Array = sim.data[id]["parliament"]["parties"]
	for i in names.size():
		if int(h["seats"][i]) > 0:
			out.append({"i": i, "name": names[i][0], "short": names[i][1], "seats": int(h["seats"][i]),
				"role": "government" if int(h["gov"][i]) == 1 else ("support" if backs(sim, id, i) else "opposition")})
	var order := ["government", "support", "opposition"]
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["role"] != b["role"]: return order.find(a["role"]) < order.find(b["role"])
		if (a["name"] in LOOSE) != (b["name"] in LOOSE): return b["name"] in LOOSE
		return a["seats"] > b["seats"] if a["seats"] != b["seats"] else a["i"] < b["i"])
	return out


static func backs(sim: Sim, id: String, i: int) -> bool:
	return int(sim.s["house"][id]["deals"].get(str(i), -1)) > int(sim.s["month"])


static func total(sim: Sim, id: String) -> int:
	return (sim.s["house"][id]["seats"] as Array).reduce(func(a: int, b: int) -> int: return a + b, 0)


## Share of the seats held by the government and those who agreed to back it.
static func share(sim: Sim, id: String) -> float:
	if not known(sim, id):
		return 0.5
	var mine := 0
	for p: Dictionary in parties(sim, id):
		if p["role"] != "opposition": mine += int(p["seats"])
	return float(mine) / maxf(1.0, total(sim, id))


## The leading party of the government.
static func leader(sim: Sim, id: String) -> int:
	var h: Dictionary = sim.s["house"][id]
	var best := -1
	for i in (h["seats"] as Array).size():
		if int(h["gov"][i]) == 1 and (best < 0 or int(h["seats"][i]) > int(h["seats"][best])): best = i
	return best


## The smallest partner in a government of several parties, or -1.
static func partner(sim: Sim, id: String) -> int:
	if not known(sim, id):
		return -1
	var h: Dictionary = sim.s["house"][id]
	var out := -1
	for i in (h["seats"] as Array).size():
		if int(h["gov"][i]) == 1 and i != leader(sim, id) and int(h["seats"][i]) > 0 and (out < 0 or int(h["seats"][i]) < int(h["seats"][out])): out = i
	return out


static func party_name(sim: Sim, id: String, i: int) -> String:
	return String(sim.data[id]["parliament"]["parties"][i][0])


# --- Winning a party over ---------------------------------------------------

## What a party asks for a year of votes: money for its causes, more the larger it is. Some of your own voters dislike it.
static func price(sim: Sim, i: int) -> Array:
	var weight := float(sim.s["house"][sim.s["player"]]["seats"][i]) / maxf(1.0, total(sim, sim.s["player"]))
	return [{"m": "balance", "shift": -snappedf(0.1 + weight * 0.9, 0.1), "for": DEAL_MONTHS}, {"m": "approval", "now": -snappedf(0.5 + weight * 4.0, 0.5)}]


## The strongest opponent hopes to replace you, so it seldom helps. Nobody ties themselves to an unpopular government.
static func deal_chance(sim: Sim, i: int) -> float:
	var pid: String = sim.s["player"]
	var rival := true
	for p: Dictionary in parties(sim, pid):
		if p["role"] == "opposition" and not p["name"] in LOOSE and int(p["seats"]) > int(sim.s["house"][pid]["seats"][i]): rival = false
	return clampf(0.5 + (float(sim.me()["approval"]) - 45.0) * 0.012 - (0.3 if rival else 0.0), 0.05, 0.9)


static func why_not(sim: Sim, i: int) -> String:
	var pid: String = sim.s["player"]
	if not sim.is_democracy(pid) or not known(sim, pid):
		return "The legislature follows the government already."
	if party_name(sim, pid, i) in LOOSE:
		return "These members sit on their own. There is no one to agree with."
	if int(sim.s["house"][pid]["gov"][i]) == 1:
		return "Already in government."
	if backs(sim, pid, i):
		return "Already backing you."
	if int(sim.s["cool"].get("party:%d" % i, -1)) > int(sim.s["month"]):
		return "They turned you down recently. Give it time."
	return ""


static func seek(sim: Sim, i: int) -> void:
	var pid: String = sim.s["player"]
	var who := party_name(sim, pid, i)
	if sim.rng.randf() < deal_chance(sim, i):
		sim.s["house"][pid]["deals"][str(i)] = int(sim.s["month"]) + DEAL_MONTHS + 1
		sim._outcome("Support from " + who, "They will back the government’s bills for a year, in return for money for their causes.", "done")
		SimEffects.apply(sim, price(sim, i), pid, {}, "Agreement with " + who)
	else:
		sim.s["cool"]["party:%d" % i] = int(sim.s["month"]) + 5
		sim._outcome("Support from " + who, "They heard the offer and said no.", "failed")


## A partner walks out and sits with the opposition.
static func walk_out(sim: Sim, id: String) -> void:
	var i := partner(sim, id)
	if i >= 0:
		sim.s["house"][id]["gov"][i] = 0


# --- Elections --------------------------------------------------------------

## Redraws the seats after a vote. `outcome` is "kept", "lost", or "apart" when the government itself was not up for election.
static func vote(sim: Sim, id: String, outcome: String) -> void:
	if not known(sim, id):
		return
	var h: Dictionary = sim.s["house"][id]
	var n := (h["seats"] as Array).size()
	var all := total(sim, id)
	var was := 0.0
	var mood := exp(clampf((float(sim.s["c"][id]["approval"]) - 47.0) * 0.022, -0.6, 0.35))
	var w := []
	for i in n:
		w.append(float(h["seats"][i]) * exp(sim.rng.randfn(0.0, 0.12)) * (mood if int(h["gov"][i]) == 1 else 1.0))
		if int(h["gov"][i]) == 1: was += float(h["seats"][i]) / all
	var mine := 0.0
	var sum := 0.0
	for i in n:
		sum += w[i]
		if int(h["gov"][i]) == 1: mine += w[i]
	# A government that stays has the seats it needs; one that goes has lost its majority.
	var now := mine / maxf(0.001, sum)
	var want := maxf(now, minf(was, 0.51)) if outcome == "kept" else (minf(now, 0.46) if outcome == "lost" else now)
	if want != now and now > 0.0 and now < 1.0:
		var up := want / (1.0 - want) * (1.0 - now) / now
		for i in n:
			if int(h["gov"][i]) == 1: w[i] *= up
	h["seats"] = _rounded(w, all)
	h["deals"] = {}
	if outcome == "lost":
		form(sim, id)


## A new government: the largest party that was not in the last one leads. Under a parliament it gathers partners until it has a majority.
static func form(sim: Sim, id: String) -> void:
	var h: Dictionary = sim.s["house"][id]
	var names: Array = sim.data[id]["parliament"]["parties"]
	var old := leader(sim, id)
	var order := range(names.size()).filter(func(i: int) -> bool: return int(h["seats"][i]) > 0 and not names[i][0] in LOOSE and i != old)
	order.sort_custom(func(a: int, b: int) -> bool:
		if int(h["gov"][a]) != int(h["gov"][b]): return int(h["gov"][a]) < int(h["gov"][b])
		return int(h["seats"][a]) > int(h["seats"][b]) if h["seats"][a] != h["seats"][b] else a < b)
	if order.is_empty():
		return   # a single party, whoever leads it
	var gov := []
	gov.resize(names.size())
	gov.fill(0)
	var have := 0
	for i: int in order:
		gov[i] = 1
		have += int(h["seats"][i])
		if have * 2 > total(sim, id) or sim.data[id].get("election", {}).get("office", "") == "president": break
	h["gov"] = gov


## Seats in proportion to weights, adding up exactly.
static func _rounded(w: Array, all: int) -> Array:
	var sum: float = w.reduce(func(a: float, b: float) -> float: return a + b, 0.0)
	var out := []
	var rest := []
	var given := 0
	for i in w.size():
		var x := float(w[i]) / sum * all
		out.append(floori(x))
		given += floori(x)
		rest.append([x - floorf(x), i])
	rest.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] if a[0] != b[0] else a[1] < b[1])
	for k in all - given:
		out[rest[k][1]] += 1
	return out


## Months until the legislature is renewed on a day of its own, or 999.
static func months_to_renewal(sim: Sim, id: String) -> int:
	var e: Dictionary = sim.data[id].get("renewal", {})
	if e.is_empty() or not known(sim, id) or not sim.votes(id):
		return 999
	return Sim.months_until(e, int(sim.s["month"]))


static func step(sim: Sim) -> void:
	var pid: String = sim.s["player"]
	for id: String in sim.s["house"]:
		if months_to_renewal(sim, id) != 0:
			continue
		var before := share(sim, id)
		vote(sim, id, "apart")
		var now := share(sim, id)
		if id == pid:
			sim._outcome("Legislative election", "The government’s side now holds %d percent of the seats, %s %d before." % [roundi(now * 100.0), "up from" if now > before else "against", roundi(before * 100.0)], "done" if now >= minf(before, 0.5) else "failed")
		else:
			SimWorld.report_news(sim, SimText.vary(sim, id, ["%s elects a new legislature.", "Legislative elections in %s.", "A new legislature for %s."]) % sim.country_name(id), "The government’s side holds %d percent of the seats" % roundi(now * 100.0), [id], 2 + int(float(sim.s["c"][id]["gdp"]) > 1500.0))
