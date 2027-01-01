class_name Sim
extends RefCounted
## Deterministic monthly world simulation. No UI, no nodes, no wall clock.
## The whole state lives in `s`, a JSON-safe Dictionary, so a save is a snapshot.
##
## Every metric moves linearly toward a target made of named parts, so each monthly
## change can be attributed exactly to its causes (see `_move`).

const STATE_VERSION := 5
const FREE := 42.0   ## voice and accountability score from which elections count as free
const MAX_DECISIONS := 3
## 1 when more of it is better, -1 when less is.
const BETTER := {"growth": 1, "inflation": -1, "unemployment": -1, "balance": 1, "debt": -1, "approval": 1, "stability": 1, "integrity": 1, "freedom": 1, "milex": 1, "gdp": 1, "rel": 1}
const MONTHS := ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
## metric: [monthly adjustment rate, min, max]
const METRICS := {
	"growth": [0.18, -35.0, 35.0], "inflation": [0.15, -10.0, 900.0], "unemployment": [0.12, 0.2, 70.0],
	"balance": [0.25, -60.0, 60.0], "approval": [0.15, 2.0, 97.0], "stability": [0.08, 1.0, 99.0],
	"integrity": [0.05, 1.0, 99.0], "freedom": [0.05, 1.0, 99.0], "milex": [0.10, 0.0, 45.0],
}

var data: Dictionary       ## static country facts, id -> Dictionary
var content: Dictionary    ## {events, policies, levers, actions}
var s: Dictionary
var rng := RandomNumberGenerator.new()
var mods_by: Dictionary = {}
var calm := false            ## without ordinary fluctuation: only for thinking ahead (SimReason), never for the game itself
var homes := {}   ## country: where its figures tend to in the long run (SimEconomy.home), worked out once
var still := {}
var _trade: Dictionary = {}    ## id -> {partner: percent of its trade}; follows from the data, so it is not saved
var _base: Dictionary = {}     ## relations at the start, by pair; follows from the data, so it is not saved


func _init(static_data: Dictionary, game_content: Dictionary) -> void:
	data = static_data
	content = game_content
	for id: String in data:
		var t := {}
		for side: String in ["buyers", "sellers"]:
			for p: Array in data[id].get(side, []):
				t[p[0]] = float(t.get(p[0], 0.0)) + float(p[1]) * 0.5
		_trade[id] = t


# --- Lifecycle ------------------------------------------------------------

func new_game(player: String, seed_value: int) -> void:
	assert(data.has(player))
	rng.seed = seed_value
	s = {
		"version": STATE_VERSION, "seed": str(seed_value), "month": 0, "player": player,
		"c": {}, "b": {}, "rel": {}, "links": {}, "wars": [], "mods": [], "flags": {}, "cool": {},
		"queue": [], "desk": [], "agenda": [], "chosen": [], "levers": {}, "news": [], "report": {}, "history": [],
		"goals": [], "world": {"oil": 0.0, "demand": 0.0, "tension": 0.0}, "office": 0, "terms": 1, "over": {}, "log": [],
		"projects": [], "built": [], "orders": {}, "held": [], "past": [], "stage": 0.0, "vote_at": -1,
	}
	for id: String in data:
		var d: Dictionary = data[id]
		var c := {}
		for m: String in METRICS:
			c[m] = float(d["start"][m])
		c["gdp"] = float(d["start"]["gdp"])
		c["debt"] = float(d["start"]["debt"])
		c["pop"] = float(d["start"]["pop"])
		s["c"][id] = c
		var b := c.duplicate()
		b["growth"] = float(d["start"].get("trend", c["growth"]))
		s["b"][id] = b
	for w: Dictionary in content.get("wars", []):
		if data.has(w["a"]) and data.has(w["b"]):
			s["wars"].append({"a": w["a"], "b": w["b"], "months": int(w.get("months", 1)), "front": 0.0, "old": true})
			SimEffects.shift_rel(self, w["a"], w["b"], -60.0)
	for w: Dictionary in s["wars"]:
		for id: String in [w["a"], w["b"]]:
			s["b"][id]["war"] = SimWorld.war_weight(self, id)
	for p: Array in content.get("pacts", []):
		if data.has(p[0]) and data.has(p[1]):
			s["links"]["defence:" + key(p[0], p[1])] = {"by": p[0], "since": 0}
	for x: Dictionary in content.get("sanctions", []):
		for by: String in data:
			if data.has(x["on"]) and by != x["on"] and (by in x["by"] or (data[by]["blocs"] as Array).any(func(bloc: String) -> bool: return bloc in x["by"])):
				s["links"]["sanction:" + key(by, x["on"])] = {"by": by, "since": 0}
	for id: String in data:   # the published figures already hold what these sanctions cost
		var cost := SimEconomy.sanction_load(self, id)
		if cost > 0.0: s["b"][id]["sanctions"] = cost
		SimBudget.setup(self, id)
	SimImpact.localise(self)
	SimParliament.setup(self)
	s["goals"] = SimPolitics.make_goals(self)
	SimLife.of(self)
	_open_report()
	_people()
	SimDesk.prepare(self)


## The people around a new government.
func _people() -> void:
	SimCabinet.setup(self)
	SimRival.setup(self)
	SimLegacy.setup(self)


func date_text(offset := 0) -> String:
	var m := int(s["month"]) + offset
	return "%s %d" % [MONTHS[m % 12], 2026 + m / 12]


func snapshot() -> Dictionary:
	var out := s.duplicate(true)
	out["rng"] = str(rng.state)
	return out


func restore(state: Dictionary) -> void:
	s = state.duplicate(true)
	rng.seed = int(String(s["seed"]))
	rng.state = int(String(s["rng"]))
	s.erase("rng")
	if (s["house"] as Dictionary).is_empty():
		SimParliament.setup(self)
	SimImpact.localise(self)
	if not s.has("cabinet"):   # a game from before ministers and rivals
		_people()


# --- Reading --------------------------------------------------------------

func me() -> Dictionary:
	return s["c"][s["player"]]


## Name as it stands in a sentence. Sentences pass through SimText.tidy, which puts the capital letter back.
func country_name(id: String) -> String:
	return ("the " if id in SimText.WITH_ARTICLE else "") + String(data[id]["name"])


static func key(a: String, b: String) -> String:
	return a + "|" + b if a < b else b + "|" + a


## Relation from -100 (hostile) to 100 (allied).
func rel(a: String, b: String) -> float:
	if a == b:
		return 100.0
	var r := clampf(base_rel(a, b) + float(s["rel"].get(key(a, b), 0.0)), -100.0, 100.0)
	return minf(r, -75.0) if b in at_war(a) else r   # nobody is merely "strained" with a country that is shelling them


## Affinity at the start, from published facts only: votes in the United Nations, shared organisations and treaties,
## regime, borders, and the conflicts of 2025. Worked out once per pair.
func base_rel(a: String, b: String) -> float:
	var k := key(a, b)
	if not _base.has(k):
		_base[k] = clampf(_affinity(a, b) + _taking_sides(a, b) + _taking_sides(b, a), -70.0, 78.0)
	return _base[k]


const TENSION := {"clash": -62.0, "standoff": -48.0, "rift": -24.0}


func _affinity(a: String, b: String) -> float:
	var v := 0.0
	for part: Array in affinity_parts(a, b):
		v += float(part[1])
	return v


## Why two countries stand where they stood at the start: [[reason, points], ...].
func affinity_parts(a: String, b: String) -> Array:
	var da: Dictionary = data[a]
	var db: Dictionary = data[b]
	var regime := absf(float(da["start"]["freedom"]) - float(db["start"]["freedom"]))
	var votes := da.has("un_votes") and db.has("un_votes")
	# Distance between voting records, 0 for twins to about 4.5. Where a country has no vote, regime stands in for it.
	var apart := absf(float(da["un_votes"]) - float(db["un_votes"])) if votes else regime / 28.0
	var out := [["Votes in the United Nations" if votes else "Similar outlook", 18.0 - 13.0 * maxf(0.0, apart - 0.3)], ["Form of government", -0.12 * regime]]
	var bonds := []
	for bloc: String in da["blocs"]:
		if bloc in db["blocs"]:
			bonds.append([float(content["blocs"].get(bloc, {}).get("bond", 0.0)), bloc])
	bonds.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	for i: int in bonds.size():   # a second club adds less than the first
		out.append([bonds[i][1], float(bonds[i][0]) * [1.0, 0.7, 0.5, 0.3][mini(i, 3)]])
	for p: Array in content.get("pacts", []):
		if key(p[0], p[1]) == key(a, b):
			out.append(["Defence treaty", 38.0])
	if da["region"] == db["region"]:
		out.append(["Same region", 5.0])
	if b in da["neighbors"]:
		out.append(["Shared border", 3.0])
	for t: Dictionary in content.get("tensions", []):
		if key(t["a"], t["b"]) == key(a, b):
			var sum := 0.0
			for part: Array in out: sum += float(part[1])
			out.append([t.get("what", "Standing dispute"), minf(sum, 8.0) - sum + float(TENSION[t["level"]])])
	return out


## What `a` thinks of an attacker `b`, for the sake of the country it attacked before the game began.
func _taking_sides(a: String, b: String) -> float:
	for w: Dictionary in content.get("wars", []):
		if w["a"] == b and w["b"] != a and data.has(w["b"]):
			return -2.0 * maxf(0.0, _affinity(a, w["b"]) - _affinity(a, b))
	return 0.0


## Percent of `a`'s foreign trade that is done with `b`. Only the largest partners are published; the rest count as small.
func trade_share(a: String, b: String) -> float:
	return float(_trade[a].get(b, 1.0))


func has_link(kind: String, a: String, b: String) -> bool:
	return s["links"].has(kind + ":" + key(a, b))


## The same for today: the start, sides taken over wars, and what has happened since. They add up to the relation unless a limit applies.
func rel_parts(a: String, b: String) -> Array:
	var out := affinity_parts(a, b)
	out.append(["War in Ukraine" if content.get("wars", []).any(func(w: Dictionary) -> bool: return "UKR" in [w["a"], w["b"]]) else "Wars elsewhere", _taking_sides(a, b) + _taking_sides(b, a)])
	out.append(["Since January 2026", float(s["rel"].get(key(a, b), 0.0))])
	return out.filter(func(p: Array) -> bool: return absf(float(p[1])) >= 0.5)


## Who imposed sanctions in this pair, or "".
func sanctions_by(a: String, b: String) -> String:
	return String(s["links"].get("sanction:" + key(a, b), {}).get("by", ""))


func allied(a: String, b: String) -> bool:
	if has_link("defence", a, b):
		return true
	for bloc: String in data[a]["blocs"]:
		if bloc in data[b]["blocs"] and content["blocs"].get(bloc, {}).get("defence", false):
			return true
	return false


func at_war(id: String) -> Array:
	var out := []
	for w: Dictionary in s["wars"]:
		if w["a"] == id:
			out.append(w["b"])
		elif w["b"] == id:
			out.append(w["a"])
	return out


func military(id: String) -> float:
	var c: Dictionary = s["c"][id]
	return pow(maxf(0.0005, float(c["gdp"]) * float(c["milex"]) / 100.0), 0.75) * (0.6 + 0.008 * float(c["stability"]))


func is_democracy(id: String) -> bool:
	return float(s["c"][id]["freedom"]) >= FREE


## Whether a national vote decides who governs here. It need not be a free one. None is held while another army attacks.
func votes(id: String) -> bool:
	return not (data[id].get("election", {}) as Dictionary).is_empty() and not invaded(id)


func decisions_left() -> int:
	return MAX_DECISIONS - (s["chosen"] as Array).size()


func relation_word(v: float) -> String:
	for step: Array in [[60, "Allied"], [30, "Friendly"], [8, "Cordial"], [-8, "Neutral"], [-30, "Cool"], [-60, "Strained"]]:
		if v >= float(step[0]):
			return step[1]
	return "Hostile"


# --- Decisions ------------------------------------------------------------

## Proposal shape: {kind, id, option, target, by}. Returns "" or the reason it is unavailable.
func why_not(p: Dictionary) -> String:
	if not s["over"].is_empty():
		return "Your time in office has ended."
	for q: Dictionary in s["chosen"]:
		if q["kind"] == p["kind"] and q["id"] == p["id"] and q.get("target", "") == p.get("target", ""):
			return "Already decided this month."
	if decisions_left() <= 0:
		return "You have used all three decisions this month."
	var same: Array = s["chosen"].filter(func(q: Dictionary) -> bool: return q["kind"] == p["kind"])
	if p["kind"] == "rival" and not same.is_empty():
		return "One answer a month is enough."
	if p["kind"] == "appoint" and same.any(func(q: Dictionary) -> bool: return q["target"] == p["target"]):
		return "Already decided this month."
	if p["kind"] == "project" and same.size() + s["projects"].size() >= SimProjects.SLOTS:
		return "Three projects are as many as the state can supervise."
	if String(p["kind"]) in ["policy", "lever"]:
		var plan: Array = content["policies"][p["id"]]["effects"] if p["kind"] == "policy" else SimLevers.effects(self, p["id"], int(p["by"]))
		if SimEconomy.unaffordable(self, s["player"], plan):
			return "The rescue allows no new spending before the money for it is found."
	match String(p["kind"]):
		"event":
			if desk_item(p["id"]).is_empty():
				return "No longer on your desk."
		"policy":
			if not (p["id"] in s["agenda"]):
				return "Done recently. Give it time."
		"party":
			return SimParliament.why_not(self, int(p["id"]))
		"own":
			return SimOwn.why_not(self, p)
		"made": return SimMade.why_not(self, p)   # player-written
		"pact": return SimPact.why_not(self, p)   # player-written
		"statement":
			return SimStatement.why_not(self, p)
		"rival":
			return SimRival.why_not(self, p["id"])
		"project":
			return SimProjects.why_not(self, p["id"])
		"appoint":
			return SimCabinet.why_not(self, p["target"])
		"lever":
			return SimLevers.why_not(self, p["id"], int(p["by"]))
		"action":
			var a: Dictionary = content["actions"][p["id"]]
			if int(s["cool"].get("act:%s:%s" % [p["id"], p["target"]], -1)) > int(s["month"]):
				return "Tried recently. Give it time."
			var r := rel(s["player"], p["target"])
			if r < float(a.get("min_rel", -101)):
				return "Relations are too poor."
			if r > float(a.get("max_rel", 101)):
				return "Relations are too good for this."
			for cond: Array in a.get("when", []):
				if not SimDesk.pair_test(self, cond, p["target"]):
					return String(cond[-1])
	return ""


func choose(p: Dictionary) -> String:
	var reason := why_not(p)
	if reason == "":
		s["chosen"].append(p.duplicate(true))
	return reason


func unchoose(index: int) -> void:
	s["chosen"].remove_at(index)


func desk_item(uid: String) -> Dictionary:
	for e: Dictionary in s["desk"]:
		if e["uid"] == uid:
			return e
	return {}


## Chance that a policy clears the legislature: public support, the seats behind you, and how divisive it is. Autocracies rarely refuse the leader.
func pass_chance(policy_id: String) -> float:
	var p: Dictionary = content["policies"][policy_id]
	return 1.0 if p.get("executive", false) else passing(float(p.get("dispute", 0.0)))


func passing(dispute: float) -> float:
	if not is_democracy(s["player"]):
		return 0.97
	return clampf(0.42 + float(me()["approval"]) * 0.011 + seats_bonus() - dispute + (float(SimCabinet.at(self, "politics")["skill"]) - 50.0) * 0.002, 0.08, 0.98)


## What the balance of seats adds to the chance of a bill, or takes from it. Half the seats is neutral.
func seats_bonus() -> float:
	return 0.7 * (clampf(SimParliament.share(self, s["player"]), 0.2, 0.75) - 0.5)


func action_chance(action_id: String, target: String) -> float:
	var a: Dictionary = content["actions"][action_id]
	if not a.has("accept"):
		return 1.0
	var v := float(a["accept"]) + rel(s["player"], target) * 0.009 + (float(SimCabinet.at(self, "world")["skill"]) - 50.0) * 0.002
	v += 0.12 * SimMemory.trust(self, target)   # a government that has kept its word is believed
	if action_id == "ceasefire":   # the side that is losing listens, and so does one that has fought for years
		v += clampf(SimWar.front(self, target) * 0.5, -0.2, 0.5) + minf(0.25, float(SimWar.of(self, target).get("months", 0)) * 0.006)
	var ratio := float(me()["gdp"]) / maxf(0.01, float(s["c"][target]["gdp"]))
	v += clampf(log(ratio) * 0.05, -0.15, 0.2)
	return clampf(v, 0.03, 0.97)


static func chance_word(p: float) -> String:
	if p >= 0.995:
		return "Certain"
	if p >= 0.8:
		return "Very likely"
	if p >= 0.6:
		return "Likely"
	if p >= 0.4:
		return "Uncertain"
	if p >= 0.2:
		return "Unlikely"
	return "Very unlikely"


# --- Turn -----------------------------------------------------------------

func end_month() -> Dictionary:
	assert(s["over"].is_empty())
	var pid: String = s["player"]
	_open_report()
	for p: Dictionary in s["chosen"]:
		_resolve(p)
		SimMemory.deed(self, p)
	for e: Dictionary in s["desk"]:
		if _was_chosen(e["uid"]): continue
		if e.get("wait", false) and SimDesk.can_wait(self, e):
			s["queue"].append({"id": e["id"], "at": int(s["month"]) + 1, "vars": (e["vars"] as Dictionary).merged({"waited": true})})
		elif not SimDelegation.answer(self, e):
			var ev: Dictionary = content["events"][e["id"]]
			if ev.has("ignored"):
				_outcome(e["title"], SimText.fill(self, ev["ignored"]["result"], e["vars"]), "ignored")
				SimEffects.apply(self, ev["ignored"].get("effects", []), pid, e["vars"], "Left unanswered: " + String(e["title"]))
				if (e["vars"] as Dictionary).has("other"): SimMemory.tie(self, e["vars"]["other"], e["id"], "No answer", ev["ignored"].get("effects", []), false)
	SimDelegation.step(self)
	SimStatement.step(self)
	SimMade.step(self)   # player-written
	SimPact.step(self)   # player-written
	SimProjects.step(self)
	SimWorld.step(self)
	SimEffects.index_mods(self)
	for id: String in data:
		SimEconomy.step(self, id)
	SimEffects.age_mods(self)
	SimEffects.fade_relations(self)
	SimPolitics.step(self)
	SimPolitics.check_goals(self)
	SimCabinet.step(self)
	SimMemory.step(self)
	SimLife.step(self)
	SimRival.step(self)
	s["stage"] = float(s["stage"]) * 0.82
	s["report"]["after"] = me().duplicate()
	s["history"].append(_history_row())
	s["log"].append({"month": s["month"], "chosen": s["chosen"].map(func(p: Dictionary) -> String: return String(p.get("label", p["id"])))})
	s["month"] = int(s["month"]) + 1
	s["office"] = int(s["office"]) + 1
	SimImpact.localise(self)
	if s["over"].is_empty():
		SimDesk.prepare(self)
	else:
		SimLegacy.close(self)
	return s["report"]


func _open_report() -> void:
	s["report"] = {"month": s["month"], "outcomes": [], "causes": {}, "before": me().duplicate()}
	s["news"] = []


func _history_row() -> Dictionary:
	var row := {}
	for m: String in ["gdp", "growth", "inflation", "unemployment", "debt", "balance", "approval", "stability", "integrity", "freedom", "milex"]:
		row[m] = snappedf(float(me()[m]), 0.001)
	return row


func _was_chosen(uid: String) -> bool:
	for p: Dictionary in s["chosen"]:
		if (p["kind"] == "event" and p["id"] == uid) or p.get("event", "") == uid:
			return true
	return false


func _outcome(title: String, text: String, tone: String) -> void:
	s["report"]["outcomes"].append({"title": title, "text": text, "tone": tone})


func _resolve(p: Dictionary) -> void:
	var pid: String = s["player"]
	match String(p["kind"]):
		"event":
			var e := desk_item(p["id"])
			var opt: Dictionary = content["events"][e["id"]]["options"][int(p["option"])]
			SimDesk.remember(self, e["id"], SimText.fill(self, opt["label"], e["vars"]))
			var good := rng.randf() < float(opt.get("chance", 1.0))
			var branch: Dictionary = opt if good else opt["else"]
			_outcome(e["title"], SimText.fill(self, branch["result"], e["vars"]), "done" if good else "failed")
			SimEffects.apply(self, branch.get("effects", []), pid, e["vars"], String(e["title"]) + ": " + SimText.fill(self, opt["label"], e["vars"]))
			SimCabinet.judge(self, opt.get("effects", []))
		"policy":
			var pol: Dictionary = content["policies"][p["id"]]
			s["cool"]["pol:" + String(p["id"])] = int(s["month"]) + int(pol.get("cooldown", 18))
			if rng.randf() < pass_chance(p["id"]):
				var f := SimCabinet.deliver(self, pol["area"])
				var post := SimCabinet.at(self, SimCabinet.post_of(pol["area"]))
				_outcome(pol["title"], String(pol["result"]) + (" %s got more out of it than planned." % post["name"] if f > 1.12 else (" Under %s it fell short of the plan." % post["name"] if f < 0.88 else "")), "done")
				SimEffects.apply(self, SimCabinet.carried_out(pol["effects"], f), pid, {}, pol["title"])
				SimCabinet.judge(self, pol["effects"])
			else:
				_outcome(pol["title"], "The legislature voted it down. Support for the government was too thin to carry it.", "failed")
				SimEffects.apply(self, [{"m": "approval", "now": -1.5}], pid, {}, "Defeat in the legislature: " + String(pol["title"]))
				s["cool"]["pol:" + String(p["id"])] = int(s["month"]) + 6
		"party":
			SimParliament.seek(self, int(p["id"]))
		"own":
			SimOwn.resolve(self, p)
		"made": SimMade.resolve(self, p)   # player-written
		"pact": SimPact.sign(self, p)   # player-written
		"statement":
			SimStatement.resolve(self, p)
		"rival":
			SimRival.resolve(self, p["id"])
		"project":
			SimProjects.start(self, p["id"])
			SimCabinet.judge(self, SimProjects.spec(self, p["id"])["effects"])
		"appoint":
			var old: String = SimCabinet.at(self, p["target"])["name"]
			SimCabinet.appoint(self, p["target"], int(p["id"]))
			_outcome("New %s" % SimCabinet.title(self, p["target"]).to_lower(), "%s takes over from %s." % [SimCabinet.at(self, p["target"])["name"], old], "done")
		"lever":
			var title := SimLevers.label(self, p["id"], SimLevers.at(self, p["id"]) + int(p["by"]))
			if rng.randf() < SimLevers.chance(self, p["id"]):
				SimLevers.move(self, p["id"], int(p["by"]))
				SimCabinet.judge(self, SimLevers.effects(self, p["id"], int(p["by"])))
				_outcome(title, "In force. Its effects build over the coming months.", "done")
			else:
				_outcome(title, "The legislature voted it down. You can try again.", "failed")
		"action":
			resolve_action(p["id"], p["target"])


func resolve_action(aid: String, target: String) -> void:
	var a: Dictionary = content["actions"][aid]
	var pid: String = s["player"]
	var vars := {"other": target}
	var title := SimText.fill(self, a["title"], vars)
	s["cool"]["act:%s:%s" % [aid, target]] = int(s["month"]) + int(a.get("cooldown", 6))
	var good := rng.randf() < action_chance(aid, target)
	var branch: Dictionary = a if good else a["else"]
	_outcome(title, SimText.fill(self, branch["result"], vars), "done" if good else "failed")
	SimEffects.apply(self, applause(branch.get("effects", [])), pid, vars, title)
	if (a.get("effects", []) as Array).any(func(e: Dictionary) -> bool: return e.get("m", "") == "approval" and float(e.get("now", 0.0)) > 0.0):
		s["stage"] = float(s["stage"]) + 1.0
	if good and a.has("bystanders"):
		SimEffects.bystanders(self, pid, target, float(a["bystanders"]), title)


## Voters tire of gestures abroad: each one in the past months makes the next worth less at home.
func applause(effects: Array) -> Array:
	return effects.map(func(e: Dictionary) -> Dictionary:
		if e.get("m", "") != "approval" or e.get("to", "") == "other" or float(e.get("now", 0.0)) <= 0.0: return e
		return e.merged({"now": float(e["now"]) / (1.0 + float(s["stage"]) * 1.5)}, true))


## Keep playing the same country as its next government.
func continue_as_successor() -> void:
	assert(not s["over"].is_empty())
	if ousted(): SimParliament.form(self, s["player"])
	s["over"] = {}
	s["office"] = 0
	s["terms"] = 1
	s["credit"] = 0
	s["strain"] = 0
	(s["flags"] as Dictionary).erase("default")   # lenders judge a new government by what it does itself
	me()["approval"] = 49.0
	me()["stability"] = maxf(float(me()["stability"]), 28.0)
	s["goals"] = SimPolitics.make_goals(self)
	for k: String in ["standing", "pledges", "talk", "advised"]: s.erase(k)
	if s.has("mind"): s["mind"].merge({"deeds": [], "broken": []}, true)   # other countries remember the state, voters and ministers the person
	_people()   # the next government brings its own ministers, and somebody new wants its job
	SimDesk.prepare(self)


## Whether the government fell without a vote, in a way that puts other parties in charge. After a lost vote the seats have been redrawn already.
func ousted() -> bool:
	return s["over"]["kind"] != "election" and SimParliament.known(self, s["player"])


func value(what: String, id: String) -> float:
	match what:
		"debt", "gdp", "pop": return float(s["c"][id][what])
		"month": return float(s["month"])
		"income": return float(s["c"][id]["gdp"]) * 1000.0 / maxf(0.001, float(s["c"][id]["pop"]))
		"wars": return float(at_war(id).size())
		"oil", "demand", "tension": return float(s["world"][what])
		"energy": return float(data[id]["energy_exports"])
		"pop_growth": return float(data[id]["pop_growth"])
		"neighbors": return float(data[id]["neighbors"].size())
		"overinflation": return float(s["c"][id]["inflation"]) - maxf(4.0, float(s["b"][id]["inflation"]))
		"slump": return float(s["b"][id]["growth"]) - float(s["c"][id]["growth"])
		"seats": return SimParliament.share(self, id) * 100.0
		"sanctions": return SimEconomy.sanction_load(self, id)
		"to_election": return float(months_to_election(id))
	return float(s["c"][id][what])


func months_to_election(id: String) -> int:
	var e: Dictionary = data[id].get("election", {})
	if not votes(id):
		return 999
	if id == s["player"] and int(s["vote_at"]) >= int(s["month"]):   # put off by a war, held once it is over
		return int(s["vote_at"]) - int(s["month"])
	return months_until(e, int(s["month"]))


## Months from `month` to the next date of a vote that returns every `term` years.
static func months_until(e: Dictionary, month: int) -> int:
	var at := (int(e["year"]) - 2026) * 12 + int(e["month"]) - 1
	while at < month:
		at += int(e["term"]) * 12
	return at - month


## No vote is held while another army is attacking.
func invaded(id: String) -> bool:
	return s["wars"].any(func(w: Dictionary) -> bool: return w["b"] == id)


## Authored text with the country's own names and figures in place of {tokens}.
func fill(text: String, vars: Dictionary) -> String:
	return SimText.fill(self, text, vars)
