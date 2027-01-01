class_name SimOrders
extends RefCounted
## Standing instructions: decisions the player gave in advance, for a date or for when a figure passes a mark. When the time comes, the decision
## goes into that month's plan, where it can be seen and taken back like any other. Each one is used once.
## `s.standing` is [{when: {m, op, v} or {at: month}, p, title, words, since}, ...].
## Static functions over a Sim: the state stays in one place, `sim.s`.

const MOST := 5
const PATIENCE := 6     ## months an instruction waits if the decision is not possible on its day


static func all(sim: Sim) -> Array:
	return sim.s["standing"] if sim.s.get("standing") is Array else []


static func why_not(sim: Sim, order: Dictionary) -> String:
	if all(sim).size() >= MOST: return "Five standing instructions are as many as your office can watch."
	if all(sim).any(func(o: Dictionary) -> bool: return o["title"] == order["title"] and o["when"] == order["when"]): return "This instruction stands already."
	if order["when"].has("m") and not Sim.METRICS.has(order["when"]["m"]) and order["when"]["m"] != "debt": return "No such figure is kept."
	return ""


static func add(sim: Sim, order: Dictionary) -> String:
	var why := why_not(sim, order)
	if why != "": return why
	if not sim.s.get("standing") is Array: sim.s["standing"] = []
	sim.s["standing"].append(order.duplicate(true).merged({"since": int(sim.s["month"])}))
	return ""


static func drop(sim: Sim, n: int) -> void:
	(sim.s["standing"] as Array).remove_at(n)


static func met(sim: Sim, when: Dictionary) -> bool:
	if when.has("at"): return int(sim.s["month"]) >= int(when["at"])
	var v := float(sim.me()[when["m"]])
	return v > float(when["v"]) if when["op"] == ">" else v < float(when["v"])


## At the start of a month, once the desk is laid out.
static func step(sim: Sim) -> void:
	var keep := []
	for o: Dictionary in all(sim):
		if not met(sim, o["when"]):
			keep.append(o)
		elif sim.why_not(o["p"]) == "":
			sim.s["chosen"].append((o["p"] as Dictionary).duplicate(true).merged({"by_order": true}))
		else:
			o["tries"] = int(o.get("tries", 0)) + 1
			if int(o["tries"]) < PATIENCE: keep.append(o)
	if sim.s.has("orders"): sim.s["standing"] = keep


## "When inflation is above 5%", in words.
static func said(sim: Sim, when: Dictionary) -> String:
	if when.has("at"): return "In %s" % sim.date_text(int(when["at"]) - int(sim.s["month"]))
	var v := float(when["v"])
	return "When %s is %s %s" % [{"balance": "the budget balance", "debt": "public debt", "milex": "defence spending"}.get(when["m"], when["m"]), "above" if when["op"] == ">" else "below", SimText.number(v, 0 if v == roundf(v) else 1) + ("%" if not when["m"] in ["stability", "integrity", "freedom"] else "")]
