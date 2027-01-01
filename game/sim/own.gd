class_name SimOwn
extends RefCounted
## Decisions in the player's own words, once they are understood: a subject, a direction and a size. The reading itself happens in the app;
## the rules only ever see this plain decision, so a saved game plays back the same.
## Static functions over a Sim: the state stays in one place, `sim.s`.

const WAIT := 10      ## months before the same subject can be taken up again
## Reforms that do the same thing under another name.
const SAME := {"wealth_tax": "wealth_tax", "fuel_prices": "fuel_relief", "housing": "housing", "small_business": "small_business", "privatise": "privatise", "farming": "farm_support", "pension_age": "pension_reform",
	"regions": "decentralise", "emergency": "emergency_powers", "jobs": "jobs_scheme", "spending": "stimulus", "amnesty": "veterans", "disasters": "disaster_ready", "interest": "tighten_money"}


static func part(sim: Sim, p: Dictionary) -> Dictionary:
	return sim.content["measures"].get(p["id"], {}).get(p["way"], {})


## What it does, at the size asked for.
static func effects(sim: Sim, p: Dictionary) -> Array:
	return (part(sim, p)["effects"] as Array).map(func(e: Dictionary) -> Dictionary:
		var out := e.duplicate()
		for k: String in ["shift", "now", "everyone"]:
			if out.has(k): out[k] = float(out[k]) * float(p["size"])
		return out)


static func chance(sim: Sim, p: Dictionary) -> float:
	return sim.passing(float(sim.content["measures"][p["id"]]["dispute"]) * (0.6 + 0.4 * float(p["size"])))


static func why_not(sim: Sim, p: Dictionary) -> String:
	if part(sim, p).is_empty() or not float(p["size"]) in [0.5, 1.0, 1.5]:
		return "The government cannot do this."
	var until := maxi(int(sim.s["cool"].get("own:" + String(p["id"]), -1)), int(sim.s["cool"].get("pol:" + String(SAME.get(p["id"], "-")), -1)))
	if until > int(sim.s["month"]):
		return "The government has just acted on this. It can return to it in %s." % sim.date_text(until - int(sim.s["month"]))
	if p["id"] == "nuclear_weapons" and (p["way"] == "down") != bool(sim.data[sim.s["player"]].get("nuclear", false)):
		return "Your country already has nuclear weapons." if p["way"] == "up" else "Your country has no nuclear weapons."
	if (sim.s["chosen"] as Array).any(func(q: Dictionary) -> bool: return q["kind"] == "own" and q["id"] == p["id"]):
		return "Already in this month’s plan."
	if SimEconomy.unaffordable(sim, sim.s["player"], effects(sim, p)):
		return "Lenders would not finance this. Find money first."
	return ""


static func resolve(sim: Sim, p: Dictionary) -> void:
	var area: String = sim.content["measures"][p["id"]]["area"]
	var title: String = part(sim, p)["title"]
	sim.s["cool"]["own:" + String(p["id"])] = int(sim.s["month"]) + WAIT
	if SAME.has(p["id"]):
		sim.s["cool"]["pol:" + String(SAME[p["id"]])] = maxi(int(sim.s["cool"].get("pol:" + String(SAME[p["id"]]), -1)), int(sim.s["month"]) + WAIT)
	if sim.rng.randf() >= chance(sim, p):
		sim._outcome(title, "The legislature rejected your proposal.", "failed")
		SimEffects.bump(sim, sim.s["player"], "approval", -1.2, "Defeat in the legislature")
		return
	var who := SimCabinet.at(sim, SimCabinet.post_of(area))
	var all := effects(sim, p)
	sim._outcome(title, "“%s” Now in force, under %s." % [p["words"], who["name"]], "done")
	SimEffects.apply(sim, SimCabinet.carried_out(all, SimCabinet.deliver(sim, area)), sim.s["player"], {}, title)
	SimCabinet.judge(sim, all)
