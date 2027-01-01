class_name SimWar
extends RefCounted
## The player's wars: how they are fought, what falls, who helps, what peace costs, and the neighbours who might start one.
## Static functions over a Sim: the state stays in one place, `sim.s`. `s.orders[foe]` is {stance, level}.

const STANCE := ["Hold the line", "Press steadily", "All-out offensive"]
const LEVEL := ["Professional forces", "Reserves called up", "Full mobilisation"]
const DRIFT := [0.55, 1.0, 1.55]     ## how far strength turns into ground, by stance
const LUCK := [0.6, 1.0, 1.7]        ## and how much is left to chance


static func orders(sim: Sim, foe: String) -> Dictionary:
	return sim.s["orders"].get(foe, {"stance": 1, "level": 0})


static func give(sim: Sim, foe: String, what: String, v: int) -> void:
	var o := orders(sim, foe).duplicate()
	o[what] = v
	sim.s["orders"][foe] = o
	sync(sim)


static func of(sim: Sim, foe: String) -> Dictionary:
	for w: Dictionary in sim.s["wars"]:
		if Sim.key(w["a"], w["b"]) == Sim.key(sim.s["player"], foe): return w
	return {}


## From -1, the enemy has won, to 1, you have.
static func front(sim: Sim, foe: String) -> float:
	var w := of(sim, foe)
	return 0.0 if w.is_empty() else float(w["front"]) * (1.0 if w["a"] == sim.s["player"] else -1.0)


## What the war effort costs at home while it lasts.
static func sync(sim: Sim) -> void:
	var sums := {}
	for foe: String in sim.at_war(sim.s["player"]):
		for e: Array in burden(sim, foe):
			sums[e[0]] = float(sums.get(e[0], 0.0)) + float(e[1])
	SimEffects.standing(sim, "war", "War effort", sums)


static func burden(sim: Sim, foe: String) -> Array:
	var o := orders(sim, foe)
	var mine: bool = of(sim, foe).get("b", "") == sim.s["player"]   # people bear more when they are the ones attacked
	var l := float(o["level"])
	var out := [["growth", -0.8 * l], ["balance", -0.8 * l - (0.7 if int(o["stance"]) == 2 else 0.0)], ["approval", -(0.5 if mine else 2.0) * l - (1.0 if mine else 2.5) * float(int(o["stance"]) == 2)]]
	return out.filter(func(x: Array) -> bool: return absf(x[1]) > 0.0)


## Strength from the orders given and from the minister in charge.
static func effort(sim: Sim, foe: String) -> float:
	var m := SimCabinet.at(sim, "security") if sim.s.has("cabinet") else {"skill": 50.0, "brief": "steady"}
	return (1.0 + 0.3 * float(orders(sim, foe)["level"])) * (0.85 + float(m["skill"]) * 0.003) * (1.15 if m["brief"] == "ready" else 1.0)


# --- Ground ------------------------------------------------------------------

## Large cities and last the capital: [[name, longitude, latitude], ...].
static func cities(sim: Sim, id: String) -> Array:
	var out: Array = (sim.content.get("cities", {}).get(id, []) as Array).duplicate()
	var at: Array = sim.data[id].get("capital_at", [0.0, 0.0])
	out.append([SimText.capital(sim, id), at[0], at[1]])
	return out


## Cities of `loser` in the order they would fall to `winner`: the nearest first, the capital last.
static func path(sim: Sim, winner: String, loser: String) -> Array:
	var at: Array = sim.data[winner].get("capital_at", [0.0, 0.0])
	var all := cities(sim, loser)
	var seat: Array = all.pop_back()
	all.sort_custom(func(a: Array, b: Array) -> bool: return _far(a, at) < _far(b, at))
	return all + [seat]


static func _far(c: Array, at: Array) -> float:
	return Vector2(wrapf(float(c[1]) - float(at[0]), -180.0, 180.0) * cos(deg_to_rad(float(at[1]))), float(c[2]) - float(at[1])).length()


## What has fallen so far: {by, from, cities}. Nothing falls while the front is near the border.
static func fallen(sim: Sim, w: Dictionary) -> Dictionary:
	var f := float(w["front"])
	var by: String = w["a"] if f > 0.0 else w["b"]
	var from: String = w["b"] if f > 0.0 else w["a"]
	var list := path(sim, by, from)
	return {"by": by, "from": from, "cities": list.slice(0, floori(clampf((absf(f) - 0.2) / 0.8, 0.0, 1.0) * list.size()))}


static func report_ground(sim: Sim, w: Dictionary, before: Dictionary) -> void:
	var now := fallen(sim, w)
	var a: Array = before["cities"] if before["by"] == now["by"] else []
	var pid: String = sim.s["player"]
	if (now["cities"] as Array).size() > a.size():
		var what: String = now["cities"][-1][0]
		if pid == now["by"]: sim._outcome("%s is taken" % SimText.tidy(what), "Your forces control it, and the road beyond.", "done")
		elif pid == now["from"]: sim._outcome("%s is lost" % SimText.tidy(what), "Your forces withdrew to the next line.", "failed")
	elif (now["cities"] as Array).size() < a.size() and pid in [now["by"], now["from"]]:
		var back: String = a[-1][0]
		sim._outcome("%s changes hands again" % SimText.tidy(back), "Your forces were pushed out." if pid == now["by"] else "Your forces are back in the city.", "failed" if pid == now["by"] else "done")


# --- Peace -------------------------------------------------------------------

## Called when a war of the player ends. Ahead: you name the terms. Behind: they do.
static func aftermath(sim: Sim, foe: String, f: float) -> void:
	sim.s["orders"].erase(foe)
	sync(sim)
	if f >= 0.5:
		sim.s["queue"].append({"id": "peace_terms", "at": int(sim.s["month"]) + 1, "vars": {"other": foe}})
		SimLegacy.award(sim, "Won the war with %s" % sim.country_name(foe), 8)
	elif f <= -0.5:
		take_land(sim, foe, sim.s["player"])
		SimLegacy.award(sim, "Lost the war with %s" % sim.country_name(foe), -12)
	else:
		SimLegacy.award(sim, "Ended the war with %s" % sim.country_name(foe), 3)


## A province changes hands, with its people and its economy.
static func take_land(sim: Sim, by: String, from: String) -> void:
	var pid: String = sim.s["player"]
	var city: Array = path(sim, by, from)[0]
	var loser: Dictionary = sim.s["c"][from]
	var winner: Dictionary = sim.s["c"][by]
	var part := minf(0.07, 0.3 * float(winner["gdp"]) / maxf(0.001, float(loser["gdp"])))
	var money := float(loser["gdp"]) * part
	var people := float(loser["pop"]) * part
	SimEffects.bump(sim, from, "gdp", -part * 100.0, "Land lost to " + sim.country_name(by))
	SimEffects.bump(sim, by, "gdp", money * 0.6 / maxf(0.001, float(winner["gdp"])) * 100.0, "Land taken from " + sim.country_name(from))
	loser["pop"] = float(loser["pop"]) - people
	winner["pop"] = float(winner["pop"]) + people
	sim.s["held"].append({"by": by, "from": from, "site": city, "since": int(sim.s["month"])})
	sim._outcome("%s holds the land around %s" % [SimText.tidy(sim.country_name(by)), city[0]], "The new line became part of the settlement. Few other governments recognise it.", "done" if by == pid else "failed")


## Land handed back, which the world notices.
static func give_back(sim: Sim) -> void:
	for h: Dictionary in sim.s["held"]:
		if h["by"] == sim.s["player"]:
			SimEffects.shift_rel(sim, h["by"], h["from"], 35.0)
			var c: Dictionary = sim.s["c"][h["from"]]
			SimEffects.bump(sim, h["by"], "gdp", -minf(6.0, float(c["gdp"]) * 0.03 / float(sim.me()["gdp"]) * 100.0), "Land returned")
			sim.s["held"].erase(h)
			return


# --- Neighbours who might attack ----------------------------------------------

## Once a month: a stronger, hostile neighbour may gather troops. The player always hears of it first.
static func menace(sim: Sim) -> void:
	var pid: String = sim.s["player"]
	for foe: String in sim.data[pid]["neighbors"]:
		var ready: String = "attack:" + foe
		if sim.s["flags"].has(ready):
			sim.s["flags"].erase(ready)
			if not foe in sim.at_war(pid):
				SimWorld.start_war(sim, foe, pid, "Troops had gathered for weeks")
				sim._outcome("%s attacks" % SimText.tidy(sim.country_name(foe)), "Its forces crossed the border at dawn. Orders are in your hands now.", "failed")
				SimEffects.bump(sim, pid, "approval", 6.0, "The country rallies")
				SimEffects.bump(sim, pid, "stability", -5.0, "Invasion")
			continue
		if int(sim.s["cool"].get("menace:" + foe, -1)) > int(sim.s["month"]) or sim.rng.randf() >= 0.1:
			continue
		var r := sim.rel(pid, foe)
		if r > (-35.0 if quarrel(sim, pid, foe) else -60.0) or foe in sim.at_war(pid) or sim.s["wars"].size() >= 6 or not sim.at_war(foe).is_empty() or float(sim.s["c"][foe]["milex"]) < 0.1 or SimWorld.deterred(sim, foe, pid):
			continue
		if sim.rng.randf() < (-18.0 - r) * 0.02 * (1.0 + 0.3 * float(sim.s["world"]["tension"])):
			sim.s["cool"]["menace:" + foe] = int(sim.s["month"]) + 20
			sim.s["queue"].append({"id": "troops_massing", "at": int(sim.s["month"]) + 1, "vars": {"other": foe}})


## Whether there is a documented dispute between two countries. Without one, only open hostility leads to an attack.
static func quarrel(sim: Sim, a: String, b: String) -> bool:
	return (sim.content.get("tensions", []) as Array).any(func(t: Dictionary) -> bool: return t["level"] != "rift" and [a, b] in [[t["a"], t["b"]], [t["b"], t["a"]]])


## Chance that they attack after all, by what was done about it.
const ANSWERS := {"reserves": 0.3, "allies": 0.12, "firm": 0.55, "concede": 0.0, "nothing": 0.75}


static func answer(sim: Sim, foe: String, how: String) -> void:
	var p := float(ANSWERS[how])
	if how == "allies" and not sim.data.keys().any(func(id: String) -> bool: return id != sim.s["player"] and sim.allied(sim.s["player"], id) and sim.military(id) > 0.2 * sim.military(foe)):
		p = 0.6   # nobody of weight came
		sim._outcome("A call for help", "No ally of weight answered in time.", "failed")
	if sim.rng.randf() < p:
		sim.s["flags"]["attack:" + foe] = int(sim.s["month"]) + 3
	else:
		SimWorld.report_news(sim, "%s withdraws its troops from the border." % sim.country_name(foe), "The cost looked too high", [foe], 4)


## Large economies punish a government that starts wars.
static func condemn(sim: Sim) -> void:
	var pid: String = sim.s["player"]
	var guilty: bool = (sim.s["wars"] as Array).any(func(w: Dictionary) -> bool: return w["a"] == pid and int(w["months"]) < 36 and not w.get("old", false)) or (sim.s["held"] as Array).any(func(h: Dictionary) -> bool: return h["by"] == pid and int(sim.s["month"]) - int(h["since"]) < 36)
	if not guilty: return
	for id: String in sim.data:
		if id == pid or float(sim.s["c"][id]["gdp"]) < 1000.0 or sim.rng.randf() >= 0.05: continue
		if sim.rel(pid, id) < 20.0 and sim.sanctions_by(pid, id) == "" and not sim.allied(pid, id):
			sim.s["links"]["sanction:" + Sim.key(pid, id)] = {"by": id, "since": sim.s["month"]}
			SimEffects.shift_rel(sim, pid, id, -10.0)
			SimWorld.report_news(sim, "%s imposes sanctions on you." % sim.country_name(id), "Your war has few friends", [id, pid], 5)
