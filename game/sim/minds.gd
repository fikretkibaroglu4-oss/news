class_name SimMinds
extends RefCounted
## How other governments decide. Each weighs what it could do by its own interests and takes the best, if it is good enough.
## Every move toward the player states its motive, so that it can be foreseen and answered.
## Static functions over a Sim: the state stays in one place, `sim.s`.

const GOOD_ENOUGH := 0.5
const REST := 14        ## months before the same government approaches the player again
const TURNS := 6        ## each government reviews its own policy every so many months


static func step(sim: Sim) -> void:
	govern(sim)
	approach(sim)
	close_ranks(sim)


# --- At home -----------------------------------------------------------------

## What troubles a government most: [[weight, remedy], ...].
static func troubles(sim: Sim, id: String) -> Array:
	var c: Dictionary = sim.s["c"][id]
	var b: Dictionary = sim.s["b"][id]
	var vote := sim.months_to_election(id)
	return [
		[(float(c["inflation"]) - maxf(4.0, float(b["inflation"]))) * 0.3, "prices"],
		[(float(b["balance"]) - 1.5 - float(c["balance"])) * 0.6 + maxf(0.0, float(c["debt"]) - float(b["debt"]) - 12.0) * 0.04, "budget"],
		[(float(b["growth"]) - float(c["growth"])) * 0.45 + (float(c["unemployment"]) - float(b["unemployment"])) * 0.35, "jobs"],
		[(44.0 - float(c["approval"])) * 0.12 if vote > 0 and vote <= 9 else 0.0, "voters"],
		[(float(b["stability"]) - 8.0 - float(c["stability"])) * 0.12, "order"]]


const REMEDIES := {
	"prices": [[{"m": "inflation", "shift": -2.0, "for": 14, "lag": 2}, {"m": "growth", "shift": -0.5, "for": 12}], "raises interest rates", "Prices were rising too fast"],
	"budget": [[{"m": "balance", "shift": 1.4, "for": 24}, {"m": "growth", "shift": -0.5, "for": 12}, {"m": "approval", "now": -3.0}], "cuts public spending", "Its deficit had outgrown its means"],
	"jobs": [[{"m": "growth", "shift": 0.8, "for": 14, "lag": 2}, {"m": "balance", "shift": -1.0, "for": 14}], "starts a programme for jobs", "Growth had fallen short"],
	"voters": [[{"m": "approval", "now": 4.0}, {"m": "balance", "shift": -0.9, "for": 12}], "cuts taxes before the election", "The government is behind in the polls"],
	"order": [[{"m": "stability", "now": 4.0}, {"m": "freedom", "now": -1.5}], "extends police powers", "Unrest had been growing"]}


static func govern(sim: Sim) -> void:
	var month := int(sim.s["month"])
	var i := 0
	for id: String in sim.data:
		i += 1
		if (i + month) % TURNS != 0 or id == sim.s["player"]: continue
		var worst: Array = troubles(sim, id).reduce(func(x: Array, y: Array) -> Array: return y if y[0] > x[0] else x)
		if float(worst[0]) < 1.0 or sim.s["flags"].has("policy:" + id): continue
		var how: Array = REMEDIES[worst[1]]
		sim.s["flags"]["policy:" + id] = month + 15
		SimEffects.apply(sim, how[0], id, {}, "Government policy")
		if float(sim.s["c"][id]["gdp"]) > 1000.0 or id in sim.data[sim.s["player"]]["neighbors"]:
			SimWorld.report_news(sim, "%s %s." % [sim.country_name(id), how[1]], how[2], [id], 1)


# --- Toward the player -------------------------------------------------------

## Everything a government could do about the player now: [[worth, deed, motive], ...].
static func options(sim: Sim, id: String, shield: float) -> Array:
	var pid: String = sim.s["player"]
	var out := []
	var r := sim.rel(pid, id)
	var share := sim.trade_share(pid, id) / 100.0
	var near: bool = id in sim.data[pid]["neighbors"]
	var size := float(sim.s["c"][id]["gdp"])
	var weight := size / maxf(0.01, float(sim.me()["gdp"]))
	var punishing := sim.sanctions_by(pid, id) == id
	if punishing and r > -18.0:
		out.append([0.6 + r * 0.005, "lift", "Relations have improved, and the measures cost both sides"])
	if r > 25.0 and (sim.s["flags"].has("rescue") or sim.s["flags"].has("disaster:" + pid) or sim.invaded(pid)) and weight > 0.15:
		out.append([0.35 + r * 0.006, "friend_helps", "{other} is a close partner, and your trouble would reach it too."])
	if r > 15.0 and not sim.has_link("trade", pid, id) and not _same_market(sim, pid, id):
		out.append([0.22 + minf(0.35, share * 2.0) + r * 0.0035, "trade_offer", "You are one of its important markets." if share > 0.04 else "Relations with {other} are {relation}, and it wants new markets."])
	if r > 20.0 and not sim.allied(pid, id):
		var foe := shared_threat(sim, id)
		if foe != "": out.append([0.4 + r * 0.004, "pact_offer", "Both of you have reason to fear %s." % sim.country_name(foe)])
	if r < 0.0 and (near or size > 3000.0) and not sim.data[pid].get("nuclear", false):
		var odds := sim.military(id) / maxf(0.001, shield)
		if odds > 2.0: out.append([0.18 - r * 0.0065 + minf(0.2, odds * 0.01), "demand", "{other} is far stronger than you and your allies, and expects you to give way."])
	if r < -22.0 and weight > 0.25 and sim.s.has("rival"):
		var vote := sim.months_to_election(pid)
		var soon := vote > 1 and vote <= 12
		out.append([0.16 - r * 0.004 + (0.25 if soon else 0.0), "foreign_money", "An election is near, and {other} would prefer another government." if soon else "{other} would prefer another government."])
	if r < -32.0 and not punishing and weight > 0.1:
		out.append([0.16 - r * 0.005 - share * 3.0 + (0.2 if guilty(sim) else 0.0), "sanction", "It condemns your war" if guilty(sim) else "Relations are hostile, and it trades little with you"])
	return out


static func _same_market(sim: Sim, a: String, b: String) -> bool:
	return "European Union" in sim.data[a]["blocs"] and "European Union" in sim.data[b]["blocs"]


## A strong country next to one of the two that both are at odds with, or "".
static func shared_threat(sim: Sim, id: String) -> String:
	var pid: String = sim.s["player"]
	var worst := -45.0
	var out := ""
	for foe: String in (sim.data[pid]["neighbors"] as Array) + (sim.data[id]["neighbors"] as Array):
		if foe in [pid, id]: continue
		var both := minf(sim.rel(pid, foe), 0.0) + minf(sim.rel(id, foe), 0.0)
		if both < worst and sim.rel(pid, foe) < -10.0 and sim.rel(id, foe) < -10.0 and sim.military(foe) > 0.5 * minf(sim.military(pid), sim.military(id)):
			worst = both
			out = foe
	return out


static func guilty(sim: Sim) -> bool:
	var pid: String = sim.s["player"]
	return (sim.s["wars"] as Array).any(func(w: Dictionary) -> bool: return w["a"] == pid and not w.get("old", false)) or (sim.s["held"] as Array).any(func(h: Dictionary) -> bool: return h["by"] == pid)


## The one government with the best reason to act this month does so. About one in four months brings a move.
static func approach(sim: Sim) -> void:
	var month := int(sim.s["month"])
	if sim.rng.randf() > 0.4 or int(sim.s["cool"].get("minds", -1)) > month:
		return
	var pid: String = sim.s["player"]
	var shield := sim.military(pid)
	for id: String in sim.data:
		if id != pid and sim.allied(pid, id): shield += sim.military(id) * 0.5
	var best := [GOOD_ENOUGH, "", "", ""]
	for id: String in sim.data:
		if id == pid or int(sim.s["cool"].get("mind:" + id, -1)) > month or float(sim.s["c"][id]["pop"]) < 0.3 or id in sim.at_war(pid): continue
		for o: Array in options(sim, id, shield):
			if not o[1] in ["lift", "sanction"] and (not sim.content["events"].has(o[1]) or int(sim.s["cool"].get("ev:" + o[1], -1)) > month): continue
			var v := float(o[0]) * sim.rng.randf_range(0.85, 1.15)
			if v > float(best[0]): best = [v, o[1], o[2], id]
	if best[1] == "": return
	act(sim, best[3], best[1], best[2])


static func act(sim: Sim, id: String, deed: String, motive: String) -> void:
	var pid: String = sim.s["player"]
	var month := int(sim.s["month"])
	sim.s["cool"]["minds"] = month + 2
	sim.s["cool"]["mind:" + id] = month + REST
	match deed:
		"lift":
			sim.s["links"].erase("sanction:" + Sim.key(pid, id))
			SimEffects.shift_rel(sim, pid, id, 6.0)
			SimWorld.report_news(sim, "%s lifts its sanctions against you." % sim.country_name(id), motive, [id, pid], 5)
		"sanction":
			sim.s["links"]["sanction:" + Sim.key(pid, id)] = {"by": id, "since": month}
			SimEffects.shift_rel(sim, pid, id, -6.0)
			SimWorld.report_news(sim, "%s imposes sanctions on you." % sim.country_name(id), motive, [id, pid], 5)
		_: sim.s["queue"].append({"id": deed, "at": month + 1, "vars": {"other": id, "motive": motive}})


## Neighbours of a country that starts wars seek protection from each other. Attacking them becomes harder.
static func close_ranks(sim: Sim) -> void:
	if not guilty(sim) or sim.rng.randf() > 0.12: return
	var pid: String = sim.s["player"]
	var afraid: Array = (sim.data[pid]["neighbors"] as Array).filter(func(n: String) -> bool: return sim.rel(pid, n) < 25.0 and not n in sim.at_war(pid) and float(sim.s["c"][n]["pop"]) > 0.3)
	if afraid.is_empty(): return
	var a: String = afraid[sim.rng.randi() % afraid.size()]
	var top := 0.0
	var b := ""
	for id: String in sim.data:
		if id in [a, pid] or sim.allied(a, id) or sim.rel(a, id) < 5.0 or sim.rel(pid, id) > 25.0: continue
		var v := sqrt(sim.military(id)) * (60.0 + sim.rel(a, id)) * (2.0 if id in afraid else 1.0)
		if v > top:
			top = v
			b = id
	if b == "": return
	sim.s["links"]["defence:" + Sim.key(a, b)] = {"by": a, "since": int(sim.s["month"])}
	SimWorld.report_news(sim, "%s and %s agree to defend each other." % [sim.country_name(a), sim.country_name(b)], "Your war has alarmed them", [a, b], 4)


# --- Toward each other -------------------------------------------------------

## The neighbour a government has most on its mind: usually the one it quarrels with, otherwise the one it likes.
static func concern(sim: Sim, id: String) -> String:
	var near: Array = sim.data[id]["neighbors"]
	var hostile := sim.rng.randf() < 0.5
	var best: String = near[0]
	var top := -INF
	for n: String in near:
		var r := sim.rel(id, n)
		var v := (-r if hostile else r) + sim.rng.randf_range(0.0, 30.0) + 4.0 * log(1.0 + float(sim.s["c"][n]["gdp"]))
		if v > top:
			top = v
			best = n
	return best


## Partners of a country that imposes sanctions may join it.
static func follow(sim: Sim, leader: String, target: String) -> void:
	var joined := []
	for id: String in sim.data:
		if joined.size() >= 3: break
		if id in [leader, target, sim.s["player"]] or not sim.allied(leader, id) or sim.sanctions_by(id, target) != "": continue
		if sim.rel(id, target) < -25.0 and sim.trade_share(id, target) < 5.0 and sim.rng.randf() < 0.25:
			sim.s["links"]["sanction:" + Sim.key(id, target)] = {"by": id, "since": int(sim.s["month"])}
			joined.append(id)
	if not joined.is_empty():
		SimWorld.report_news(sim, "%s join%s the sanctions against %s." % [_list(sim, joined), "s" if joined.size() == 1 else "", sim.country_name(target)], "They follow their ally", joined + [target], 2)


static func _list(sim: Sim, ids: Array) -> String:
	var names: Array = ids.map(func(i: String) -> String: return sim.country_name(i))
	return names[0] if names.size() == 1 else ", ".join(names.slice(0, -1)) + " and " + names[-1]
