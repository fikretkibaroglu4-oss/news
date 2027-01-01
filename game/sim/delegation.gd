class_name SimDelegation
extends RefCounted
## Ministers who may act on their own. The player sets how far each may go; once a month at most one of them decides something in their own
## field, by their own convictions. It costs none of the three decisions, but it delivers less, and the minister takes part of the credit.
## Static functions over a Sim: the state stays in one place, `sim.s`. `cabinet[post].hand` is how free the minister is, `acts` what they did.

const HANDS := ["Ask first", "No new costs", "Free hand"]
const ABOUT := ["Decides nothing without you.", "May decide what costs the budget nothing.", "May also spend up to 0.6% of GDP, and answers requests you leave open."]
const PAUSE := 3        ## months between two decisions of the same minister
const SHARE := 0.5      ## how much of a measure a delegated decision delivers
const LIMIT := 0.6      ## of GDP, for a free hand


static func hand(sim: Sim, post: String) -> int:
	return int(SimCabinet.at(sim, post).get("hand", 0))


static func allow(sim: Sim, post: String, level: int) -> void:
	var m := SimCabinet.at(sim, post)
	if level == hand(sim, post): return
	m["loyalty"] = clampf(float(m["loyalty"]) + 2.0 * signf(level - hand(sim, post)), 0.0, 100.0)   # trust is noticed, and so is its end
	m["hand"] = level


static func cost(effects: Array) -> float:
	var v := 0.0
	for e: Dictionary in effects:
		if e.get("m", "") == "balance": v -= float(e.get("shift", 0.0)) + float(e.get("now", 0.0))
		if e.get("m", "") == "milex": v += float(e.get("shift", 0.0))
	return v


## What a minister would do now within the limits set, or {}.
static func intent(sim: Sim, post: String) -> Dictionary:
	var level := hand(sim, post)
	if level == 0: return {}
	var m := SimCabinet.at(sim, post)
	var need := SimCouncil.needs(sim)
	var best := {}
	for x: Dictionary in SimCouncil.fitting(sim, SimNeeds.intent(sim)):
		if SimCabinet.post_of(x["area"]) != post or x["p"]["kind"] == "project": continue
		if cost(x["effects"]) > (0.0 if level == 1 else LIMIT): continue
		var v := (SimCabinet.worth(sim, m, x["effects"]) + SimCouncil.worth(x["effects"], need) * 0.5) * float(x["chance"]) * (0.5 + float(x["fit"]["f"])) + _blur(sim, m, x["title"])
		if v > 1.0 and v > float(best.get("v", 0.0)) and sim.why_not(x["p"]) == "": best = x.merged({"v": v})
	return best


static func _blur(sim: Sim, m: Dictionary, about: String) -> float:
	return (float(hash("%s %s %d" % [m["name"], about, int(sim.s["month"]) / 2]) % 1000) / 500.0 - 1.0) * (100.0 - float(m["skill"])) * 0.03


## Once a month, before the world moves.
static func step(sim: Sim) -> void:
	var ready: Array = SimCabinet.POSTS.filter(func(p: String) -> bool: return hand(sim, p) > 0 and int(sim.s["cool"].get("hand:" + p, -1)) <= int(sim.s["month"]))
	if ready.is_empty(): return
	var post: String = ready[int(sim.s["month"]) % ready.size()]
	var x := intent(sim, post)
	if x.is_empty(): return
	sim.s["cool"]["hand:" + post] = int(sim.s["month"]) + PAUSE
	var m := SimCabinet.at(sim, post)
	var p: Dictionary = x["p"]
	if sim.rng.randf() >= float(x["chance"]):
		sim._outcome("%s is defeated" % m["name"], "%s proposed “%s”. The legislature refused." % [m["name"], x["title"]], "ignored")
		SimEffects.bump(sim, sim.s["player"], "approval", -0.6, "Defeat in the legislature")
		return
	m["acts"] = (m.get("acts", []) as Array).slice(-5) + [[x["title"], int(sim.s["month"])]]
	match String(p["kind"]):   # what is taken up by a minister is not taken up again by the player at once
		"policy": sim.s["cool"]["pol:" + String(p["id"])] = int(sim.s["month"]) + int(sim.content["policies"][p["id"]].get("cooldown", 30))
		"own": sim.s["cool"]["own:" + String(p["id"])] = int(sim.s["month"]) + SimOwn.WAIT
	if p["kind"] == "lever":
		SimLevers.move(sim, p["id"], p["by"])   # a standing policy moves a whole step, whoever moves it
	else:
		SimEffects.apply(sim, toned(x["effects"], SHARE * SimCabinet.deliver(sim, x["area"])), sim.s["player"], {}, x["title"])
	SimLife.decided(sim, p, SHARE)
	sim._outcome(x["title"], "Decided by %s, %s." % [m["name"], SimCabinet.title(sim, post).to_lower()], "done")
	SimCabinet.judge(sim, x["effects"])


## A delegated decision does less good at the same price, and only half of its applause reaches the head of government.
static func toned(effects: Array, f: float) -> Array:
	return effects.map(func(e: Dictionary) -> Dictionary:
		var out := e.duplicate()
		for k: String in ["shift", "now"]:
			if e.has(k) and Sim.BETTER.has(e.get("m", "")) and e["m"] != "balance" and float(e[k]) * float(Sim.BETTER[e["m"]]) > 0.0: out[k] = float(e[k]) * f * (0.5 if e["m"] == "approval" else 1.0)
		return out)


## A request nobody answered: a minister with a free hand does, in the way they would choose. Returns whether it was answered.
static func answer(sim: Sim, e: Dictionary) -> bool:
	var ev: Dictionary = sim.content["events"][e["id"]]
	var post := SimCabinet.post_of(ev.get("topic", "world"))
	if not post in SimCabinet.POSTS or hand(sim, post) < 2 or e["id"] == "minister_quits": return false
	var m := SimCabinet.at(sim, post)
	var best := -1
	var top := -INF
	for i in (ev["options"] as Array).size():
		var o: Dictionary = ev["options"][i]
		if cost(o["effects"]) > LIMIT: continue
		var v := SimCabinet.worth(sim, m, o["effects"]) * float(o.get("chance", 1.0)) + _blur(sim, m, o["label"])
		if v > top:
			top = v
			best = i
	if best < 0: return false
	var o: Dictionary = ev["options"][best]
	var part: Dictionary = o if sim.rng.randf() < float(o.get("chance", 1.0)) else o["else"]
	sim._outcome(e["title"], "%s chose “%s”. %s" % [m["name"], sim.fill(o["label"], e["vars"]), sim.fill(part["result"], e["vars"])], "done" if part == o else "failed")
	SimEffects.apply(sim, toned(part["effects"], SHARE), sim.s["player"], e["vars"], e["title"])
	return true
