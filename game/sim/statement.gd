class_name SimStatement
extends RefCounted
## What the head of government says in public. The reader in the app finds the subject, the tone, the country and whether it is a promise;
## the rules here decide who listens. A promise is remembered, and the public judges it a year later.
## Static functions over a Sim: the state stays in one place, `sim.s`. A statement is {kind, id: a figure or "", tone, target, pledge, words}.

const PAUSE := 3        ## months before another statement is news
const YEAR := 12
const TONES := ["warm", "firm", "plain", "sorry"]


static func why_not(sim: Sim, p: Dictionary) -> String:
	if not p["tone"] in TONES or (p["id"] != "" and not SimRival.ISSUES.has(p["id"]) and not p["id"] in ["approval", "debt"]):
		return "This cannot be said."
	var until := int(sim.s["cool"].get("statement", -1))
	if until > int(sim.s["month"]):
		return "You have just spoken in public. Wait until %s, or nobody will listen." % sim.date_text(until - int(sim.s["month"]))
	if (sim.s["chosen"] as Array).any(func(q: Dictionary) -> bool: return q["kind"] == "statement"):
		return "One public statement a month."
	if p.get("pledge", false) and (sim.s.get("pledges", []) as Array).any(func(x: Dictionary) -> bool: return x["m"] == p["id"]):
		return "You have already promised this. The public is waiting for results."
	return ""


## Whether people care about the subject now: it is what the opponent campaigns on, or the figure that has slipped most.
static func matters(sim: Sim, m: String) -> bool:
	return m != "" and (m == SimRival.me(sim)["issue"] or m == SimRival._weak_spot(sim))


static func effects(sim: Sim, p: Dictionary) -> Array:
	if p.get("target", "") != "":
		return sim.applause({"warm": [{"rel": 6}], "firm": [{"rel": -8}, {"m": "approval", "now": 1.2}], "sorry": [{"rel": 9}, {"m": "approval", "now": -1.5}, {"rival": 2}], "plain": [{"rel": 2}]}[p["tone"]])
	var out := []
	if matters(sim, p["id"]):
		out = [{"m": "approval", "now": 1.6}, {"rival": -3}]
		if p["tone"] == "firm" and p["id"] in ["stability", "integrity"]: out.append({"m": "stability", "now": 1.0})
	elif p["id"] != "":
		out = [{"m": "approval", "now": 0.4}]
	if p["tone"] == "sorry": out = [{"m": "approval", "now": 0.8}, {"rival": 1}, {"m": "integrity", "now": 0.5}]
	if p["tone"] == "warm": out.append({"m": "stability", "now": 0.6})
	if p.get("pledge", false): out.append({"m": "approval", "now": 1.5})
	return sim.applause(out)


static func resolve(sim: Sim, p: Dictionary) -> void:
	sim.s["cool"]["statement"] = int(sim.s["month"]) + PAUSE
	var heard := "The press carried it without comment."
	if p.get("target", "") != "": heard = {"warm": "%s welcomed your words.", "firm": "%s rejected your words.", "sorry": "%s accepted your apology.", "plain": "%s took note."}[p["tone"]] % SimText.tidy(sim.country_name(p["target"]))
	elif p.get("pledge", false): heard = "People will hold you to it in a year."
	elif matters(sim, p["id"]): heard = "It addressed what people worry about most."
	sim._outcome(p["label"], "“%s” %s" % [p["words"], heard], "done")
	SimEffects.apply(sim, effects(sim, p), sim.s["player"], {"other": p["target"]} if p.get("target", "") != "" else {}, "Public statement")
	if p.get("pledge", false) and p["id"] != "":
		if not sim.s.has("pledges"): sim.s["pledges"] = []
		sim.s["pledges"].append({"m": p["id"], "from": float(sim.me()[p["id"]]), "due": int(sim.s["month"]) + YEAR, "words": p["words"]})


## Promises that have come due.
static func step(sim: Sim) -> void:
	for x: Dictionary in (sim.s.get("pledges", []) as Array).duplicate():
		if int(x["due"]) > int(sim.s["month"]): continue
		sim.s["pledges"].erase(x)
		var unit := float(SimRival.ISSUES.get(x["m"], 5.0))
		var kept := (float(sim.me()[x["m"]]) - float(x["from"])) * float(Sim.BETTER[x["m"]]) >= unit * 0.35
		if not kept: SimMemory.broke(sim, x["m"], x["words"])
		sim._outcome("A promise kept" if kept else "A promise not kept", "A year ago you said: “%s”" % x["words"], "done" if kept else "failed")
		SimEffects.apply(sim, [{"m": "approval", "now": 3.0}, {"rival": -4}, {"legacy": 2}] if kept else [{"m": "approval", "now": -4.0}, {"rival": 5}, {"legacy": -2}], sim.s["player"], {}, "A promise kept" if kept else "A promise not kept")
