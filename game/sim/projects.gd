class_name SimProjects
extends RefCounted
## Things that take years to build: each has a place on the map, a monthly bill, a pace the player sets, and a way of going wrong.
## Static functions over a Sim: the state stays in one place, `sim.s`. `s.projects` holds {uid, id, site, done, pace, bill, worth, since}.

const SLOTS := 3
const PACE := ["Paused", "Normal", "Rushed"]
const SPEED := [0.0, 1.0, 1.6]
const BILL := [0.15, 1.0, 1.9]


static func spec(sim: Sim, id: String) -> Dictionary:
	return sim.content["projects"][id]


static func find(sim: Sim, uid: String) -> Dictionary:
	for p: Dictionary in sim.s["projects"]:
		if p["uid"] == uid: return p
	return {}


## Everything that suits the country and is not under way.
static func offers(sim: Sim) -> Array:
	return sim.content["projects"].keys().filter(func(id: String) -> bool:
		if spec(sim, id).get("port", false) and sim.content.has("ports") and not sim.content["ports"].has(sim.s["player"]):
			return false
		return int(sim.s["cool"].get("project:" + id, -1)) <= int(sim.s["month"]) and not (sim.s["projects"] as Array).any(func(p: Dictionary) -> bool: return p["id"] == id) and SimDesk.all_true(sim, spec(sim, id).get("when", []), sim.s["player"]))


## Where it would stand: a large city without a project yet, else the capital. [name, longitude, latitude]
static func site(sim: Sim, id: String) -> Array:
	var pid: String = sim.s["player"]
	var all := SimWar.cities(sim, pid)
	if spec(sim, id).get("port", false):
		all = sim.content.get("ports", {}).get(pid, all)
	if spec(sim, id).get("capital", false):
		return all[-1]
	var busy: Array = ((sim.s["projects"] as Array) + (sim.s["built"] as Array)).map(func(p: Dictionary) -> String: return p["site"][0])
	var free := all.filter(func(c: Array) -> bool: return not c[0] in busy)
	return free[hash(id) % free.size()] if not free.is_empty() else all[-1]


static func why_not(sim: Sim, id: String) -> String:
	if (sim.s["projects"] as Array).size() >= SLOTS:
		return "Three projects are as many as the state can supervise."
	if not id in offers(sim):
		return "Already built or under way."
	if SimEconomy.unaffordable(sim, sim.s["player"], [{"m": "balance", "shift": -float(spec(sim, id)["bill"])}]):
		return "The rescue allows no new spending before the money for it is found."
	return ""


static func start(sim: Sim, id: String) -> void:
	var p := {"uid": "%s@%d" % [id, int(sim.s["month"])], "id": id, "site": site(sim, id), "done": 0.0, "pace": 1, "bill": 1.0, "worth": 1.0, "since": int(sim.s["month"])}
	sim.s["projects"].append(p)
	_pay(sim, p)
	sim._outcome("%s in %s" % [spec(sim, id)["title"], p["site"][0]], "Work has begun. Expect it to take about %d months." % months_left(sim, p), "done")


static func _pay(sim: Sim, p: Dictionary) -> void:
	SimEffects.standing(sim, "project:" + String(p["uid"]), "%s, %s" % [spec(sim, p["id"])["title"], p["site"][0]], {"balance": -cost(sim, p)})


## The bill, as a share of GDP over a year.
static func cost(sim: Sim, p: Dictionary) -> float:
	return float(spec(sim, p["id"])["bill"]) * float(p["bill"]) * float(BILL[p["pace"]])


static func set_pace(sim: Sim, uid: String, pace: int) -> void:
	var p := find(sim, uid)
	if not p.is_empty():
		p["pace"] = pace
		_pay(sim, p)


static func _speed(sim: Sim, p: Dictionary) -> float:
	return float(SPEED[p["pace"]]) * SimCabinet.reach(SimCabinet.at(sim, SimCabinet.post_of(spec(sim, p["id"])["area"]))) / float(spec(sim, p["id"])["months"])


static func months_left(sim: Sim, p: Dictionary) -> int:
	var v := _speed(sim, p)
	return ceili((1.0 - float(p["done"])) / v) if v > 0.0 else 999


static func drop(sim: Sim, uid: String) -> void:
	var p := find(sim, uid)
	if p.is_empty(): return
	sim.s["projects"].erase(p)
	SimEffects.standing(sim, "project:" + uid, "", {})
	sim.s["cool"]["project:" + String(p["id"])] = int(sim.s["month"]) + 24


## Given up by choice. Half-built things are remembered.
static func cancel(sim: Sim, uid: String) -> void:
	var p := find(sim, uid)
	if p.is_empty(): return
	if int(p["since"]) < int(sim.s["month"]):
		SimEffects.bump(sim, sim.s["player"], "approval", -1.0 - 2.0 * float(p["done"]), "Abandoned: " + String(spec(sim, p["id"])["title"]))
		SimLegacy.award(sim, "Abandoned: %s" % spec(sim, p["id"])["title"], -2)
	drop(sim, uid)


static func step(sim: Sim) -> void:
	for p: Dictionary in (sim.s["projects"] as Array).duplicate():
		p["done"] = float(p["done"]) + _speed(sim, p)
		if float(p["done"]) >= 1.0:
			_finish(sim, p)
		elif int(p["pace"]) > 0 and float(p["done"]) > 0.15 and sim.rng.randf() < risk(sim, p) and int(sim.s["cool"].get("trouble:" + String(p["uid"]), -1)) <= int(sim.s["month"]):
			sim.s["cool"]["trouble:" + String(p["uid"])] = int(sim.s["month"]) + 8
			sim.s["queue"].append({"id": "project_trouble", "at": int(sim.s["month"]) + 1, "vars": {"project": p["uid"]}})


## Chance each month of something going wrong: haste, corruption and a weak minister all add to it.
static func risk(sim: Sim, p: Dictionary) -> float:
	var m := SimCabinet.at(sim, SimCabinet.post_of(spec(sim, p["id"])["area"]))
	return 0.03 * (1.7 - float(sim.me()["integrity"]) / 100.0) * (1.6 - float(m["skill"]) / 100.0) * (2.2 if int(p["pace"]) == 2 else 1.0)


static func _finish(sim: Sim, p: Dictionary) -> void:
	var d := spec(sim, p["id"])
	drop(sim, p["uid"])
	sim.s["cool"]["project:" + String(p["id"])] = int(sim.s["month"]) + 120
	sim.s["built"].append({"id": p["id"], "site": p["site"], "month": sim.s["month"]})
	sim._outcome("%s opens in %s" % [d["title"], p["site"][0]], d["result"], "done")
	SimEffects.apply(sim, SimCabinet.carried_out(d["effects"], float(p["worth"])), sim.s["player"], {}, d["title"])
	SimLife.decided(sim, {"kind": "project", "id": p["id"]}, float(p["worth"]))
	SimLegacy.award(sim, "%s, %s" % [d["title"], p["site"][0]], roundi(6.0 * float(p["worth"])))


## Answers to trouble on a site.
static func fix(sim: Sim, uid: String, how: String) -> void:
	var p := find(sim, uid)
	if p.is_empty(): return
	match how:
		"pay": p["bill"] = float(p["bill"]) * 1.35
		"trim": p["worth"] = float(p["worth"]) * 0.65
		"rebid": p["done"] = maxf(0.0, float(p["done"]) - 0.2)
		"stall": p["done"] = maxf(0.0, float(p["done"]) - 0.1)
	_pay(sim, p)
