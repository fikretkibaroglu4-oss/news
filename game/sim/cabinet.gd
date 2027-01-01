class_name SimCabinet
extends RefCounted
## Five ministers with a name, a skill, a loyalty and convictions. Skill decides how reforms turn out and how sure an estimate is.
## Each post works to a brief that the player sets. All ministers are invented.
## Static functions over a Sim: the state stays in one place, `sim.s`. `s.cabinet[post]` is {name, skill, loyalty, lean, since, brief, locked}.

const POSTS := ["economy", "society", "politics", "security", "world"]
const BRIEF_MONTHS := 6      ## how long a new brief stays before it can change
const QUIT_BELOW := 25.0     ## loyalty under which a minister may threaten to go


static func setup(sim: Sim) -> void:
	sim.s["cabinet"] = {}
	sim.s["bench"] = {}
	for post: String in POSTS:
		var m := _person(sim)
		m.merge({"since": int(sim.s["month"]), "brief": "steady", "locked": 0})
		sim.s["cabinet"][post] = m
		sim.s["bench"][post] = _candidates(sim)
		sync(sim, post)


static func at(sim: Sim, post: String) -> Dictionary:
	return sim.s["cabinet"][post]


## The post that answers for a reform, an event or a project.
static func post_of(topic: String) -> String:
	return {"state": "politics", "nature": "society"}.get(topic, topic)


static func title(sim: Sim, post: String) -> String:
	return sim.content["cabinet"]["posts"][post]["title"]


static func lean(sim: Sim, m: Dictionary) -> Dictionary:
	return sim.content["cabinet"]["leans"][m["lean"]]


static func skill_word(v: float) -> String:
	return "Outstanding" if v >= 80.0 else ("Capable" if v >= 62.0 else ("Adequate" if v >= 45.0 else "Weak"))


static func loyalty_word(v: float) -> String:
	return "Devoted" if v >= 75.0 else ("Loyal" if v >= 50.0 else ("Restless" if v >= QUIT_BELOW else "Ready to quit"))


## A name that fits the region, and never one of the country's real leaders.
static func invent_name(sim: Sim) -> String:
	var pid: String = sim.s["player"]
	var book: Dictionary = sim.content["names"]
	var pool: Array = book["groups"][book["countries"].get(pid, book["regions"].get(sim.data[pid]["region"], "english"))]
	var real := ""
	for k: String in ["head_of_state", "head_of_government"]:
		real += " " + str(sim.data[pid].get("facts", {}).get(k, {}).get("v", ""))
	var taken: Array = (sim.s.get("cabinet", {}) as Dictionary).values().map(func(m: Dictionary) -> String: return m["name"]) + [sim.s.get("rival", {}).get("name", "")]
	var out := ""
	for tries in 12:
		var given: String = pool[0][sim.rng.randi() % pool[0].size()]
		var family: String = pool[1][sim.rng.randi() % pool[1].size()]
		out = "%s %s" % ([family, given] if pid in book["family_first"] else [given, family])
		if not family in real and not out in taken:
			break
	return out


static func _person(sim: Sim) -> Dictionary:
	var leans: Array = sim.content["cabinet"]["leans"].keys()
	return {"name": invent_name(sim), "skill": roundf(clampf(sim.rng.randfn(55.0, 15.0), 25.0, 92.0)), "loyalty": roundf(sim.rng.randf_range(45.0, 75.0)), "lean": leans[sim.rng.randi() % leans.size()]}


## Three people who would take the post. The ablest are seldom the most loyal.
static func _candidates(sim: Sim) -> Array:
	var out := []
	for i in 3:
		var p := _person(sim)
		p["skill"] = roundf(clampf([78.0, 58.0, 44.0][i] + sim.rng.randf_range(-8.0, 8.0), 25.0, 92.0))
		p["loyalty"] = roundf([38.0, 58.0, 82.0][i] + sim.rng.randf_range(-7.0, 7.0))
		out.append(p)
	return out


static func why_not(sim: Sim, post: String) -> String:
	return "This minister has only just started." if int(sim.s["month"]) - int(at(sim, post)["since"]) < 3 and int(at(sim, post)["since"]) > 0 else ""


## Puts a candidate into a post. Somebody dismissed in anger helps your opponent.
static func appoint(sim: Sim, post: String, n: int) -> void:
	var old := at(sim, post)
	var new: Dictionary = (sim.s["bench"][post][n] as Dictionary).duplicate()
	new.merge({"since": int(sim.s["month"]), "brief": old["brief"], "locked": int(old["locked"])})
	sim.s["cabinet"][post] = new
	sim.s["bench"][post] = _candidates(sim)
	for other: String in POSTS:   # the others take note
		if other != post: at(sim, other)["loyalty"] = maxf(0.0, float(at(sim, other)["loyalty"]) - 4.0)
	if float(old["loyalty"]) < 45.0:
		SimRival.shift(sim, 4.0)
	sync(sim, post)


## What the post adds month after month: the minister's skill, and the brief you gave.
static func sync(sim: Sim, post: String) -> void:
	var m := at(sim, post)
	var spec: Dictionary = sim.content["cabinet"]["posts"][post]
	var sums := {}
	for k: String in spec["skill"]:
		sums[k] = float(spec["skill"][k]) * (float(m["skill"]) - 50.0) / 50.0
	for e: Dictionary in spec["briefs"][m["brief"]]["effects"]:
		var v := float(e["shift"])
		sums[e["m"]] = float(sums.get(e["m"], 0.0)) + v * (reach(m) if signf(v) * float(Sim.BETTER[e["m"]]) > 0.0 else 1.0)   # skill improves the gain, not the cost
	SimEffects.standing(sim, "cabinet:" + post, "%s: %s" % [spec["title"], m["name"]], sums)


## How much of a brief or reform a minister gets done: 1 for an average one.
static func reach(m: Dictionary) -> float:
	return 0.75 + float(m["skill"]) / 200.0


static func brief_why_not(sim: Sim, post: String) -> String:
	var wait := int(at(sim, post)["locked"]) - int(sim.s["month"])
	return "The present brief needs %d more month%s to show results." % [wait, "" if wait == 1 else "s"] if wait > 0 else ""


static func set_brief(sim: Sim, post: String, brief: String) -> void:
	if brief == at(sim, post)["brief"] or brief_why_not(sim, post) != "":
		return
	at(sim, post)["brief"] = brief
	at(sim, post)["locked"] = int(sim.s["month"]) + BRIEF_MONTHS
	sync(sim, post)


# --- How things turn out ----------------------------------------------------

## The least and most of a stated effect that a minister may deliver, as factors.
static func spread(sim: Sim, topic: String) -> Array:
	var m := at(sim, post_of(topic))
	var mid := reach(m)
	var w := 0.5 * (1.0 - float(m["skill"]) / 100.0)
	return [mid - w, mid + w]


static func deliver(sim: Sim, topic: String) -> float:
	var r := spread(sim, topic)
	return clampf(sim.rng.randfn((r[0] + r[1]) * 0.5, (r[1] - r[0]) * 0.28), r[0], r[1])


## The effects of a reform as they were carried out. Its price does not change.
static func carried_out(effects: Array, f: float) -> Array:
	return effects.map(func(e: Dictionary) -> Dictionary:
		if not e.has("shift") or e["m"] == "balance": return e
		return e.merged({"shift": float(e["shift"]) * f}, true))


# --- Advice ------------------------------------------------------------------

## What a choice is worth to somebody with these convictions.
static func worth(sim: Sim, m: Dictionary, effects: Array) -> float:
	var v := 0.0
	var weights: Dictionary = lean(sim, m)["weights"]
	for f: Array in SimEffects.forecast(effects):
		v += float(f[1]) * float(weights.get(f[0], 0.15)) * float(Sim.BETTER.get(f[0], 1))
	return v


## Two voices on a request: the minister in charge, and the one who disagrees most. [[post, option], ...]. Weak ministers misjudge.
static func advice(sim: Sim, uid: String, topic: String, options: Array) -> Array:
	var said := {}
	for post: String in POSTS:
		var m := at(sim, post)
		var best := 0
		var top := -INF
		for i in options.size():
			var blur := (float(hash("%s %s %d" % [m["name"], uid, i]) % 1000) / 500.0 - 1.0) * (100.0 - float(m["skill"])) * 0.03
			var v := worth(sim, m, options[i].get("effects", [])) * float(options[i].get("chance", 1.0)) + blur
			if v > top:
				top = v
				best = i
		said[post] = best
	var first := post_of(topic)
	var out := [[first, said[first]]]
	for post: String in POSTS:
		if post != first and said[post] != said[first]:
			out.append([post, said[post]])
			break
	return out


# --- Month by month ----------------------------------------------------------

## Ministers warm to decisions they believe in and cool toward the rest.
static func judge(sim: Sim, effects: Array) -> void:
	for post: String in POSTS:
		var m := at(sim, post)
		m["loyalty"] = clampf(float(m["loyalty"]) + clampf(worth(sim, m, effects) * 0.5, -5.0, 3.0), 0.0, 100.0)


static func step(sim: Sim) -> void:
	var mood := 56.0 + (float(sim.me()["approval"]) - 45.0) * 0.5
	for post: String in POSTS:
		var m := at(sim, post)
		m["loyalty"] = clampf(lerpf(float(m["loyalty"]), mood, 0.03), 0.0, 100.0)
		if float(m["loyalty"]) < QUIT_BELOW and sim.rng.randf() < 0.3 and int(sim.s["cool"].get("quit:" + post, -1)) <= int(sim.s["month"]):
			sim.s["cool"]["quit:" + post] = int(sim.s["month"]) + 9
			sim.s["queue"].append({"id": "minister_quits", "at": int(sim.s["month"]) + 1, "vars": {"post": post}})
	if int(sim.s["month"]) % 12 == 11:   # a new year brings new names
		for post: String in POSTS: sim.s["bench"][post] = _candidates(sim)


## The minister leaves and the most loyal candidate steps in.
static func resign(sim: Sim, post: String) -> void:
	var gone: String = at(sim, post)["name"]
	at(sim, post)["loyalty"] = 0.0
	appoint(sim, post, 2)
	sim._outcome("%s leaves the cabinet" % gone, "%s takes over as %s." % [at(sim, post)["name"], title(sim, post).to_lower()], "failed")
