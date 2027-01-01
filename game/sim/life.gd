class_name SimLife
extends RefCounted
## What life is like in the player's country beyond the nine figures everybody watches: poverty, crime, fighting, doctors, clean water, and
## what the country has (compulsory service, nuclear power, a basic income). The published facts of data/circumstances.json are only where the
## game begins. From then on this is part of the state (`s.life`): decisions, the economy and events move it, and what is brought in or
## abolished counts from that day.
## What no office publishes stays unknown. Unknown is not the same as none: nobody may conclude from it that a problem exists or does not.
## Static functions over a Sim: the state stays in one place, `sim.s`.
## The speeds are this game's own judgement, listed in data/content/needs.json under "life"; no source gives them.

const CURRENT := 2023     ## a count of deaths in fighting from before this year says nothing about today
const FADE := 0.98        ## how the work of one decision wears off, a month
const LEVER := 0.3        ## what one step of a standing policy adds, for as long as it stands
const LEAN := 0.001        ## what a full step of a figure away from its usual level moves, a month, as a share
const OUTBREAK := [22.0, 3, 30.0]   ## stability under this for so many months, and armed groups form: deaths a year at the start
const ARMED_AFTER := 72   ## months a nuclear weapons programme takes


static func of(sim: Sim) -> Dictionary:
	if not sim.s.has("life"): sim.s["life"] = _start(sim)   # also for saves from before this existed
	return sim.s["life"]


## The published figure a country starts with, or null. [value, year]
static func published(sim: Sim, id: String, k: String) -> Variant:
	var x: Variant = (sim.content.get("circumstances", {}) as Dictionary).get("countries", {}).get(id, {}).get(k)
	if x == null or k == "battle_deaths" and (int(x[1]) < CURRENT or not _wars_at_start(sim, id).is_empty()): return null   # a count that mixes in a war between states says nothing about armed groups at home
	return x


static func _wars_at_start(sim: Sim, id: String) -> Array:
	return (sim.content.get("wars", []) as Array).filter(func(w: Dictionary) -> bool: return id in [w["a"], w["b"]])


static func _start(sim: Sim) -> Dictionary:
	var pid: String = sim.s["player"]
	var v := {}
	for k: String in (sim.content.get("needs", {}) as Dictionary).get("life", {}):
		var x: Variant = published(sim, pid, k)
		if x != null: v[k] = float(x[0])
	var has := {}
	for id: String in ["conscription", "nuclear_power"]:
		var spec: Dictionary = sim.content.get("measures", {}).get(id, {})
		if pid in spec.get("in", []): has[id] = true
		elif pid in spec.get("none", []): has[id] = false
		elif not pid in spec.get("unsure", []) and (id != "nuclear_power" or float(v.get("nuclear_share", 1.0)) == 0.0): has[id] = false
	has["nuclear_weapons"] = bool(sim.data[pid].get("nuclear", false))
	return {"v": v, "push": {}, "has": has, "unrest": 0, "due": {}}


## Where something stands now, or null if nobody publishes it. Other countries stay at their published figure.
static func value(sim: Sim, k: String, id := "") -> Variant:
	if id == "" or id == sim.s["player"]: return (of(sim)["v"] as Dictionary).get(k)
	var x: Variant = published(sim, id, k)
	return null if x == null else float(x[0])


## "yes", "no" or "unknown".
static func has(sim: Sim, what: String) -> String:
	var h: Dictionary = of(sim)["has"]
	return "unknown" if not h.has(what) else ("yes" if h[what] else "no")


static func nuclear(sim: Sim, id: String) -> bool:
	return has(sim, "nuclear_weapons") == "yes" if id == sim.s["player"] else bool(sim.data[id].get("nuclear", false))


## Title and value as a line of text: "Homicides per 100,000 people: 24.4".
static func line(sim: Sim, k: String) -> String:
	var head: Array = sim.content["circumstances"]["list"][k]
	return "%s: %s" % [head[0], text(sim, k, float(value(sim, k)))]


static func text(sim: Sim, k: String, v: float) -> String:
	return SimText.number(v, 0 if v >= 100.0 else 1) + String(sim.content["circumstances"]["list"][k][1])


## What decisions would do to one circumstance in `months`, everything else unchanged: [without them, with them].
static func outlook(sim: Sim, k: String, list: Array, months := 60) -> Array:
	var d: Dictionary = sim.content["needs"]["life"][k]
	var out := []
	for with: bool in [false, true]:
		var push: Dictionary = (of(sim)["push"] as Dictionary).duplicate()
		var lasting := {}
		for id: String in sim.s["levers"]: _work(sim, lasting, SimNeeds.spec(sim, "lever", id, "up"), [], LEVER * SimLevers.at(sim, id))
		if with:
			for p: Dictionary in list:
				var way := SimNeeds.way_of(p)
				if p["kind"] == "lever": _work(sim, lasting, SimNeeds.spec(sim, "lever", p["id"], "up"), [], LEVER * int(p["by"]))
				else: _work(sim, push, SimNeeds.spec(sim, p["kind"], p["id"], way), SimNeeds.hurts(sim, p["kind"], p["id"], way), float(p.get("size", 1.0)))
		var v := float(value(sim, k))
		for i in months: v = _moved(d, v, float(push.get(k, 0.0)) * pow(FADE, i) + float(lasting.get(k, 0.0)))
		out.append(v)
	return out


## One month of work on a circumstance.
static func _moved(d: Dictionary, was: float, work: float) -> float:
	var u := work * float(d["pace"]) / 100.0
	if int(d["better"]) == 1: return was + (maxf(0.0, float(d.get("cap", 100.0)) - was) if u > 0.0 else was * 0.3) * u
	return was + was * u * (-1.0 if int(d["better"]) == -1 else 1.0)


# --- What moves it -------------------------------------------------------------

## A decision went through. It works on the circumstances it was made for, and against those its opposite is made for.
static func decided(sim: Sim, p: Dictionary, strength := 1.0) -> void:
	var kind := String(p["kind"])
	var way := "down" if p.get("way", "up") == "down" else "up"
	if kind == "own" and (p["id"] in SimOwn.NEW or SimOwn.IN_SOME.has(p["id"])): of(sim)["has"][p["id"]] = way == "up"
	if kind == "own" and p["id"] == "nuclear_weapons":
		if way == "down": of(sim)["has"]["nuclear_weapons"] = false
		else: of(sim)["due"]["nuclear_weapons"] = int(sim.s["month"]) + ARMED_AFTER
	if kind == "policy":
		for id: String in SimOwn.SAME:
			if SimOwn.SAME[id] == p["id"] and id in SimOwn.NEW: of(sim)["has"][id] = true
	if kind in ["policy", "own", "project"]: _work(sim, of(sim)["push"], SimNeeds.spec(sim, kind, p["id"], way), SimNeeds.hurts(sim, kind, p["id"], way), strength)


static func _work(sim: Sim, push: Dictionary, spec: Dictionary, hurts: Array, strength: float) -> void:
	for list: Array in [[spec.get("for", []), strength], [hurts, -strength]]:
		for problem: String in list[0]:
			for w: Array in SimNeeds.problem(sim, problem)["when"]:
				if sim.content["needs"]["life"].has(w[0]): push[w[0]] = clampf(float(push.get(w[0], 0.0)) + float(list[1]), -3.0, 3.0)
	for k: String in spec.get("moves", {}): push[k] = clampf(float(push.get(k, 0.0)) + float(spec["moves"][k]) * strength, -3.0, 3.0)


## Once a month, after the economy.
static func step(sim: Sim) -> void:
	if not sim.content.has("needs"): return
	var life := of(sim)
	var v: Dictionary = life["v"]
	var c := sim.me()
	var b: Dictionary = sim.s["b"][sim.s["player"]]
	var work: Dictionary = (life["push"] as Dictionary).duplicate()
	for id: String in sim.s["levers"]:
		var at := SimLevers.at(sim, id)
		if at != 0: _work(sim, work, SimNeeds.spec(sim, "lever", id, "up"), [], LEVER * at)
	var list: Dictionary = sim.content["needs"]["life"]
	for k: String in v:
		if k == "battle_deaths": continue
		var d: Dictionary = list[k]
		var was := float(v[k])
		var now := _moved(d, was, float(work.get(k, 0.0)))
		for m: String in d.get("lean", {}): now += was * LEAN * float(d["lean"][m]) * clampf((float(c[m]) - float(b[m])) / float(SimReason.UNIT[m]), -3.0, 3.0)
		var share: bool = sim.content["circumstances"]["list"][k][1] == "%" and k != "household_credit"
		if share and now > was: now = was + (now - was) * (1.0 - was / 100.0)   # the nearer to everybody, the slower
		v[k] = snappedf(clampf(now, 0.0, float(d.get("cap", 100.0 if share else 1e6))), 0.0001)
	_fighting(sim, life, float(work.get("battle_deaths", 0.0)))
	for k: String in (life["push"] as Dictionary).keys():
		life["push"][k] = float(life["push"][k]) * FADE
		if absf(life["push"][k]) < 0.01: life["push"].erase(k)
	for k: String in (life["due"] as Dictionary).keys():
		if int(life["due"][k]) > int(sim.s["month"]): continue
		life["due"].erase(k)
		life["has"][k] = true
		sim._outcome("The nuclear weapons programme is complete", "Your country now has nuclear weapons of its own.", "done")


## Armed groups form where the state loses its hold for months, and give up where it regains it or reaches an agreement with them.
static func _fighting(sim: Sim, life: Dictionary, work: float) -> void:
	var v: Dictionary = life["v"]
	var order := float(sim.me()["stability"])
	for e: Dictionary in sim.s["desk"]:   # an event can tell of armed groups: then they exist in this game
		for k: String in (sim.content["events"][e["id"]] as Dictionary).get("life", {}): v[k] = maxf(float(v.get(k, 0.0)), float(sim.content["events"][e["id"]]["life"][k]))
	var now := float(v.get("battle_deaths", 0.0))
	if now > 0.0:
		var next := now * (1.0 + 0.05 * clampf((30.0 - order) / 10.0, -1.0, 1.0) - 0.03 * work)
		v["battle_deaths"] = snappedf(next if next >= 10.0 else (0.0 if now >= 10.0 else now), 0.01)
		if now >= 10.0 and next < 10.0: sim._outcome("The fighting has ended", "Armed groups have laid down their weapons or left.", "done")
		return
	life["unrest"] = int(life["unrest"]) + 1 if order < float(OUTBREAK[0]) else 0
	if int(life["unrest"]) >= int(OUTBREAK[1]):
		v["battle_deaths"] = float(OUTBREAK[2])
		sim._outcome("Fighting breaks out", "Armed groups are attacking police and soldiers. Order had been failing for months.", "failed")
