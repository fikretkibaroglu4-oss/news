class_name SimMemory
extends RefCounted
## What the people in the game remember, and what they make of it. Ministers, the opposition, other governments and the advisor all read the
## same record: what was decided and what came of it, which promises were broken, and how the player has dealt with each country.
## Everything here is counted from the running game. Nothing is guessed, and nothing draws on the dice.
## `s.mind` holds deeds [{at, title, cause, kind, id, way, area, ok, want, got}], ties {country: [[month, words, kind, weight], ...]},
## broken [[month, figure, words], ...], quarters [[month, {figure: {cause: amount}}], ...] and gov {country: [remedy, month, weight]}.

const DEEDS := 60
const FOLLOWED := 24      ## months in which the results of a decision are counted
const QUARTERS := 4
const TIES := 6           ## the strongest memories each government keeps of the player
const HALF := 60.0        ## months until a memory between governments weighs half as much
const LOOKING_BACK := 24  ## months an opponent can still make use of a broken promise


static func mind(sim: Sim) -> Dictionary:
	if not sim.s.has("mind"): sim.s["mind"] = {"deeds": [], "ties": {}, "broken": [], "quarters": [], "gov": {}}
	return sim.s["mind"]


# --- Decisions and what came of them -----------------------------------------

## What a decision would do, whatever kind it is.
static func effects_of(sim: Sim, p: Dictionary) -> Array:
	match String(p["kind"]):
		"lever": return SimLevers.effects(sim, p["id"], int(p["by"]))
		"policy": return sim.content["policies"][p["id"]]["effects"]
		"own": return SimOwn.effects(sim, p)
		"made": return SimMade.effects(sim, p["acts"]) + p.get("more", []) if p.get("way", "") != "end" else []   # player-written
		"pact": return SimPact.effects(sim, p["table"])   # player-written
		"action": return sim.content["actions"][p["id"]].get("effects", [])
		"project": return (SimProjects.spec(sim, p["id"])["effects"] as Array) + [{"m": "balance", "shift": -float(SimProjects.spec(sim, p["id"])["bill"]), "for": int(SimProjects.spec(sim, p["id"])["months"])}]
		"statement": return SimStatement.effects(sim, p)
		"rival": return sim.content["rivals"]["moves"][p["id"]]["effects"]
		"event":
			var e := sim.desk_item(p["id"])
			return [] if e.is_empty() else sim.content["events"][e["id"]]["options"][int(p["option"])].get("effects", [])
	return []


## The name under which the books list its effects.
static func _cause(sim: Sim, p: Dictionary, title: String) -> String:
	match String(p["kind"]):
		"lever": return sim.content["levers"][p["id"]]["title"]
		"policy": return sim.content["policies"][p["id"]]["title"]
		"event": return "%s: %s" % [sim.desk_item(p["id"]).get("title", ""), title]
		"statement": return "Public statement"
	return title


static func _area(sim: Sim, p: Dictionary) -> String:
	match String(p["kind"]):
		"lever": return sim.content["levers"][p["id"]]["area"]
		"policy": return sim.content["policies"][p["id"]]["area"]
		"own": return sim.content["measures"][p["id"]]["area"]
		"made": return SimMade.area(p["acts"], sim)   # player-written
		"pact": return "world"   # player-written
		"project": return SimProjects.spec(sim, p["id"])["area"]
		"event": return sim.content["events"][sim.desk_item(p["id"])["id"]].get("topic", "state") if not sim.desk_item(p["id"]).is_empty() else "state"
		"action": return "world"
	return "state"


## Written down right after a decision was carried out.
static func deed(sim: Sim, p: Dictionary) -> void:
	if p["kind"] in ["appoint", "party"]: return
	var title := String(p.get("label", p["id"]))
	if p["kind"] == "event": title = SimText.fill(sim, sim.content["events"][sim.desk_item(p["id"])["id"]]["options"][int(p["option"])]["label"], sim.desk_item(p["id"])["vars"]) if not sim.desk_item(p["id"]).is_empty() else title
	var effects := effects_of(sim, p)
	if p["kind"] != "project" and not (sim.s["report"]["outcomes"] as Array).is_empty() and (sim.s["report"]["outcomes"] as Array)[-1]["tone"] != "failed": SimLife.decided(sim, p, float(p.get("size", 1.0)))
	var want := {}
	for r: Dictionary in SimEffects.estimate(sim, effects, String(p.get("target", ""))):
		if r["who"] == "us": want[r["m"]] = snappedf(float(want.get(r["m"], 0.0)) + (float(r["now"]) + float(r["later"])) * float(r["p"]), 0.01)
	var last: Dictionary = (sim.s["report"]["outcomes"] as Array)[-1] if not (sim.s["report"]["outcomes"] as Array).is_empty() else {"tone": "done"}
	var m := mind(sim)
	(m["deeds"] as Array).append({"at": int(sim.s["month"]), "title": title, "cause": _cause(sim, p, title), "kind": p["kind"], "id": String(p["id"]).get_slice("@", 0), "way": _way(p), "area": _area(sim, p), "ok": last["tone"] != "failed", "want": want, "got": {}})
	m["deeds"] = (m["deeds"] as Array).slice(-DEEDS)
	if p["kind"] == "action": tie(sim, p["target"], String(p["id"]), title, effects if last["tone"] != "failed" else [], false)
	elif p["kind"] == "event":
		var e := sim.desk_item(p["id"])
		if (e.get("vars", {}) as Dictionary).has("other"): tie(sim, e["vars"]["other"], e["id"], title, effects, int(p["option"]) == 0)


static func _way(p: Dictionary) -> String:
	if p["kind"] == "lever": return "up" if int(p["by"]) > 0 else "down"
	return String(p.get("way", p.get("tone", "")))


## Once a month, when the books are closed: adds what each recent decision moved, and keeps a year of causes.
static func step(sim: Sim) -> void:
	var m := mind(sim)
	var month := int(sim.s["month"])
	var causes: Dictionary = sim.s["report"]["causes"]
	var counted := {}
	for i in range((m["deeds"] as Array).size() - 1, -1, -1):   # steps of one standing policy share a name: the latest one counts
		var d: Dictionary = m["deeds"][i]
		if not d["ok"] or counted.has(d["cause"]) or month - int(d["at"]) >= FOLLOWED: continue
		counted[d["cause"]] = true
		for f: String in causes:
			if causes[f].has(d["cause"]): d["got"][f] = snappedf(float(d["got"].get(f, 0.0)) + float(causes[f][d["cause"]]), 0.001)
	if (m["quarters"] as Array).is_empty() or month - int(m["quarters"][-1][0]) >= 3:
		m["quarters"] = (m["quarters"] as Array).slice(-QUARTERS + 1) + [[month, {}]]
	var now: Dictionary = m["quarters"][-1][1]
	for f: String in causes:
		var t: Dictionary = now.get_or_add(f, {})
		for c: String in causes[f]:
			if absf(float(causes[f][c])) >= 0.01: t[c] = snappedf(float(t.get(c, 0.0)) + float(causes[f][c]), 0.001)


## What has moved a figure in the past year: [[cause, amount], ...], largest first.
static func causes(sim: Sim, f: String) -> Array:
	var sum := {}
	for q: Array in mind(sim)["quarters"]:
		for c: String in q[1].get(f, {}): sum[c] = float(sum.get(c, 0.0)) + float(q[1][f][c])
	var out: Array = sum.keys().map(func(c: String) -> Array: return [c, sum[c]])
	out.sort_custom(func(a: Array, b: Array) -> bool: return absf(a[1]) > absf(b[1]))
	return out


## The player's own decision that did a figure the most harm in the past year, or {}.
static func harm(sim: Sim, f: String) -> Dictionary:
	for c: Array in causes(sim, f):
		if float(c[1]) * float(Sim.BETTER.get(f, 1)) > -0.25 * float(SimRival.ISSUES.get(f, 4.0)): continue
		for d: Dictionary in mind(sim)["deeds"]:
			if d["cause"] == c[0] and d["ok"] and d["kind"] in ["lever", "policy", "own", "project"]: return d
	return {}


## Earlier decisions on the same matter, latest first.
static func before(sim: Sim, kind: String, id: String) -> Array:
	var out: Array = (mind(sim)["deeds"] as Array).filter(func(d: Dictionary) -> bool: return d["id"] == id and (d["kind"] == kind or kind == ""))
	out.reverse()
	return out


## How a figure has moved over the past half year, in units of trouble. Negative is worse.
static func trend(sim: Sim, f: String) -> float:
	var h: Array = sim.s["history"]
	if h.size() < 3: return 0.0
	var then: Dictionary = h[maxi(0, h.size() - 7)]
	return (float(sim.me()[f]) - float(then.get(f, sim.me()[f]))) * float(Sim.BETTER[f]) / float(SimRival.ISSUES.get(f, 5.0))


# --- Promises ------------------------------------------------------------------

static func broke(sim: Sim, f: String, words: String) -> void:
	var m := mind(sim)
	m["broken"] = (m["broken"] as Array).slice(-5) + [[int(sim.s["month"]), f, words]]


## The latest broken promise on a figure that people still remember, or [].
static func broken(sim: Sim, f: String) -> Array:
	for b: Array in mind(sim)["broken"]:
		if b[1] == f and int(sim.s["month"]) - int(b[0]) <= LOOKING_BACK: return b
	return []


# --- Other governments -----------------------------------------------------------

## What a government keeps in mind about one dealing with the player. Kinds: helped, hurt, broke, agreed, refused, yielded, stood.
static func tie(sim: Sim, id: String, about: String, words: String, effects: Array, first: bool) -> void:
	if id == "" or id == sim.s["player"]: return
	var sum := 0.0
	var kind := ""
	for e: Dictionary in effects:
		sum += float(e.get("rel", 0.0))
		if e.get("unlink", "") in ["trade", "defence"]: kind = "broke"
	if about == "declare_war": sum -= 60.0
	if kind == "broke": sum -= 20.0
	elif about == "demand": kind = "yielded" if first else ("stood" if sum < 0.0 else "")
	elif about in ["trade_offer", "pact_offer", "friend_helps", "base_offer"]: kind = "refused" if sum < 0.0 else "agreed"
	elif sum >= 6.0: kind = "helped"
	elif sum <= -6.0: kind = "hurt"
	if kind == "": return
	var list: Array = mind(sim)["ties"].get_or_add(id, [])
	list.append([int(sim.s["month"]), words, kind, sum, about])
	if list.size() > TIES:   # the faintest one goes
		var faint := 0
		for i in list.size():
			if _left(sim, list[i]) < _left(sim, list[faint]): faint = i
		list.remove_at(faint)


static func _left(sim: Sim, t: Array) -> float:
	return absf(float(t[3])) * pow(0.5, (int(sim.s["month"]) - int(t[0])) / HALF)


## How far a government trusts the player's word, from -1 to 1. Relations forget within a few years. This does not.
static func trust(sim: Sim, id: String) -> float:
	var v := 0.0
	for t: Array in mind(sim)["ties"].get(id, []): v += _left(sim, t) * signf(float(t[3]))
	return clampf(v / 50.0, -1.0, 1.0)


## The last dealing of one kind within so many months, or [].
static func recall(sim: Sim, id: String, kinds: Array, months: int, about := "") -> Array:
	var list: Array = mind(sim)["ties"].get(id, [])
	for i in range(list.size() - 1, -1, -1):
		if list[i][2] in kinds and int(sim.s["month"]) - int(list[i][0]) <= months and (about == "" or list[i][4] == about): return list[i]
	return []


## "In March 2027 you chose “Decline”.", for a motive.
static func quote(sim: Sim, t: Array) -> String:
	return "" if t.is_empty() else "In %s you chose “%s”." % [sim.date_text(int(t[0]) - int(sim.s["month"])), t[1]]


# --- What follows from it at home ---------------------------------------------------

## The player's decision of the past year that an event at home may be an answer to, or {}: same field, and it hurt people.
static func echo(sim: Sim, ev: Dictionary) -> Dictionary:
	if ev.has("cast") or ev.has("source"): return {}
	var post := SimCabinet.post_of(ev.get("topic", "state"))
	if post == "world": return {}
	var list: Array = mind(sim)["deeds"]
	for i in range(list.size() - 1, -1, -1):
		var d: Dictionary = list[i]
		if int(sim.s["month"]) - int(d["at"]) > 12: break
		if not d["ok"] or not d["kind"] in ["lever", "policy", "own"] or d["area"] != ev.get("topic", "state"): continue
		if float(d["want"].get("approval", 0.0)) < -1.0 or float(d["want"].get("stability", 0.0)) < -1.0 or float(d["want"].get("unemployment", 0.0)) > 0.3: return d
	return {}


## Why a minister brings a proposal: what it serves, and what was learnt the last time.
static func because(sim: Sim, x: Dictionary) -> String:
	var moves := {}
	for f: Array in SimEffects.forecast(x["effects"]): moves[f[0]] = float(f[1]) * float(Sim.BETTER.get(f[0], 1))
	var p: Dictionary = x["p"]
	for d: Dictionary in before(sim, p["kind"], p["id"]).slice(0, 1):
		var when := sim.date_text(int(d["at"]) - int(sim.s["month"]))
		if not d["ok"]: return "The legislature refused it in %s. The chance is now %s." % [when, Sim.chance_word(float(x["chance"])).to_lower()]
		var best := _best(d["got"])
		if best != "" and d["way"] == _way(p) and float(moves.get(best, 0.0)) > 0.0: return "The step in %s has moved %s by %s so far." % [when, NAMES[best], SimText.number(float(d["got"][best]), 1, true)]
	for q: Dictionary in sim.s.get("pledges", []):
		if float(moves.get(q["m"], 0.0)) > 0.0: return "You promised this in public, and it is due in %s." % sim.date_text(int(q["due"]) - int(sim.s["month"]))
	for g: Dictionary in SimPolitics.open_goals(sim):
		if float(moves.get(g["m"], 0.0)) > 0.0: return "It serves your goal “%s”." % g["title"]
	if float(moves.get("balance", 0.0)) > 0.0 and SimCouncil.bill(sim) > 0.1: return "It would pay for part of this month’s plan."
	if x.get("fit", {}).get("state", "") == "yes" and not SimNeeds.problem(sim, x["fit"]["why"]).has("m"): return "%s." % SimText.tidy(SimNeeds.evidence(sim, x["fit"]["why"], SimNeeds.survey(sim)))
	var top := ""
	for m: String in moves:
		if NAMES.has(m) and float(moves[m]) > 0.0 and (top == "" or float(moves[m]) * float(SimCouncil.needs(sim).get(m, 0.0)) > float(moves[top]) * float(SimCouncil.needs(sim).get(top, 0.0))): top = m
	if top == "": return ""
	var t := trend(sim, top)
	return "%s has been getting worse for half a year." % String(NAMES[top]).capitalize() if t < -0.4 and top != "debt" else "It would help %s most." % NAMES[top]


const NAMES := {"growth": "growth", "inflation": "inflation", "unemployment": "unemployment", "balance": "the budget balance", "debt": "public debt", "approval": "approval", "stability": "stability", "integrity": "the fight against corruption", "freedom": "freedom", "milex": "military spending"}


## The figure a decision has improved most so far, in units of trouble, or "".
static func _best(got: Dictionary) -> String:
	var out := ""
	var top := 0.1
	for m: String in got:
		var v := float(got[m]) * float(Sim.BETTER.get(m, 1)) / float(SimRival.ISSUES.get(m, 5.0))
		if NAMES.has(m) and v > top:
			top = v
			out = m
	return out
