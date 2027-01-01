class_name SimLevers
extends RefCounted
## Standing policies: taxes, services, defence. Each starts where the country stood in January 2026 and moves one step
## a month, four either way. A step keeps working until it is moved back.
## Static functions over a Sim: the state stays in one place, `sim.s`.

const REACH := 4
const FOREVER := 1000000


static func at(sim: Sim, id: String) -> int:
	return int((sim.s["levers"] as Dictionary).get(id, 0))


## The published figure a policy started from, as {v, source, date, status}. Without one only steps can be shown.
static func origin(sim: Sim, id: String) -> Dictionary:
	var l: Dictionary = sim.content["levers"][id]
	var facts: Dictionary = sim.data[sim.s["player"]].get("facts", {})
	var k: String = l.get("level", l.get("context", ""))
	return facts.get("milex", {}) if k == "milex" else facts.get("levels", {}).get(k, {})


## Where it stands after `step` steps: in real units where a figure exists, else in words.
static func word(sim: Sim, id: String, step: int) -> String:
	var l: Dictionary = sim.content["levers"][id]
	if l.has("words"):
		return l["words"][step + REACH]
	var unit: String = l.get("unit", "% of GDP")
	var digits := 2 if float(l["step"]) < 0.5 else 1
	var from := origin(sim, id)
	if from.get("v") == null:
		return "As in January 2026" if step == 0 else SimText.number(float(l["step"]) * step, digits, true) + unit
	return SimText.number(float(from["v"]) + float(l["step"]) * step, digits) + unit


## Name and setting together, for plans and reports.
static func label(sim: Sim, id: String, step: int) -> String:
	var w := word(sim, id, step)
	return "%s: %s" % [sim.content["levers"][id]["title"], w.left(1).to_lower() + w.substr(1)]


static func why_not(sim: Sim, id: String, by: int) -> String:
	var to := at(sim, id) + by
	if absi(to) > REACH:
		return "This is as far as it can go in one term."
	var l: Dictionary = sim.content["levers"][id]
	var from := origin(sim, id)
	if by < 0 and l.has("level") and from.get("v") != null and float(from["v"]) + float(l["step"]) * to < 0.0:
		return "There is nothing left to cut."
	return ""


## What one step would do, in the same form as any other choice.
static func effects(sim: Sim, id: String, by: int) -> Array:
	return (sim.content["levers"][id]["effects"] as Array).map(func(e: Dictionary) -> Dictionary:
		var out := e.duplicate()
		out["shift"] = float(e["shift"]) * by
		return out)


static func chance(sim: Sim, id: String) -> float:
	return sim.passing(float(sim.content["levers"][id].get("dispute", 0.0)))


static func move(sim: Sim, id: String, by: int) -> void:
	var from := at(sim, id)
	sim.s["levers"][id] = from + by
	var title: String = sim.content["levers"][id]["title"]
	# A step back takes away its share of what is there, whatever the country has become since. Slow influences need as long to go as to come.
	var back := absf(float(by) / from) if from != 0 and signi(by) != signi(from) else 0.0
	for e: Dictionary in effects(sim, id, by):
		var lag := int(e.get("lag", 0))
		var mine: Array = (sim.s["mods"] as Array).filter(func(m: Dictionary) -> bool: return m.get("lever", "") == id and m["m"] == e["m"] and m.get("via", "") == e.get("via", ""))
		if e.has("ramp") or e.has("fades"):
			var k := "ramp" if e.has("ramp") else "fades"
			var v := float(e["shift"])
			if back > 0.0 and k == "ramp": v = -back * mine.filter(func(m: Dictionary) -> bool: return not m.has("fades")).reduce(func(sum: float, m: Dictionary) -> float: return sum + float(m["v"]), 0.0)
			var mod := {"c": sim.s["player"], "m": e["m"], "v": v, "left": FOREVER, "lag": lag, "cause": title, "lever": id, k: int(e[k])}
			if e.has("via"): mod["via"] = e["via"]
			if absf(v) > 0.0001: sim.s["mods"].append(mod)
			continue
		var old: Array = mine.filter(func(m: Dictionary) -> bool: return int(m["lag"]) == lag and not m.has("ramp") and not m.has("fades"))
		if old.is_empty():
			sim.s["mods"].append({"c": sim.s["player"], "m": e["m"], "v": e["shift"], "left": FOREVER, "lag": lag, "cause": title, "lever": id})
		else:
			old[0]["v"] = float(old[0]["v"]) * (1.0 - back) if back > 0.0 else float(old[0]["v"]) + float(e["shift"])
			if absf(old[0]["v"]) < 0.001:
				sim.s["mods"].erase(old[0])
