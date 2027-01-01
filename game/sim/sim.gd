class_name Sim
extends RefCounted
## Deterministic monthly world simulation. No UI, no nodes, no wall clock.
## The whole state lives in `s`, a JSON-safe Dictionary, so a save is a snapshot.
##
## Every metric moves linearly toward a target made of named parts, so each monthly
## change can be attributed exactly to its causes (see `_move`).

const STATE_VERSION := 1
const MAX_DECISIONS := 3
const MONTHS := ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
## metric: [monthly adjustment rate, min, max]
const METRICS := {
	"growth": [0.18, -35.0, 35.0], "inflation": [0.15, -10.0, 900.0], "unemployment": [0.12, 0.2, 70.0],
	"balance": [0.25, -60.0, 60.0], "approval": [0.15, 2.0, 97.0], "stability": [0.08, 1.0, 99.0],
	"integrity": [0.05, 1.0, 99.0], "freedom": [0.05, 1.0, 99.0], "milex": [0.10, 0.0, 45.0],
}

var data: Dictionary       ## static country facts, id -> Dictionary
var content: Dictionary    ## {events, policies, actions}
var s: Dictionary
var rng := RandomNumberGenerator.new()
var mods_by: Dictionary = {}


func _init(static_data: Dictionary, game_content: Dictionary) -> void:
	data = static_data
	content = game_content


# --- Lifecycle ------------------------------------------------------------

func new_game(player: String, seed_value: int) -> void:
	assert(data.has(player))
	rng.seed = seed_value
	s = {
		"version": STATE_VERSION, "seed": str(seed_value), "month": 0, "player": player,
		"c": {}, "b": {}, "rel": {}, "links": {}, "wars": [], "mods": [], "flags": {}, "cool": {},
		"queue": [], "desk": [], "agenda": [], "chosen": [], "news": [], "report": {}, "history": [],
		"goals": [], "world": {"oil": 0.0, "demand": 0.0, "tension": 0.0}, "office": 0, "terms": 1, "over": {}, "log": [],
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
			s["wars"].append({"a": w["a"], "b": w["b"], "months": int(w.get("months", 1)), "front": 0.0})
			SimEffects.shift_rel(self, w["a"], w["b"], -60.0)
	for w: Dictionary in s["wars"]:
		for id: String in [w["a"], w["b"]]:
			s["b"][id]["war"] = SimWorld.war_weight(self, id)
	s["goals"] = SimPolitics.make_goals(self)
	_open_report()
	SimDesk.prepare(self)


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


## Structural affinity from published facts only: shared memberships, regime distance, borders.
func base_rel(a: String, b: String) -> float:
	var da: Dictionary = data[a]
	var db: Dictionary = data[b]
	var v := 8.0
	for bloc: String in da["blocs"]:
		if bloc in db["blocs"]:
			v += float(content["blocs"].get(bloc, {}).get("bond", 0.0))
	v -= absf(float(da["start"]["freedom"]) - float(db["start"]["freedom"])) * 0.22
	if da["region"] == db["region"]:
		v += 5.0
	if b in da["neighbors"]:
		v += 4.0
	return clampf(v, -60.0, 75.0)


func has_link(kind: String, a: String, b: String) -> bool:
	return s["links"].has(kind + ":" + key(a, b))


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
	return float(s["c"][id]["freedom"]) >= 42.0


func decisions_left() -> int:
	return MAX_DECISIONS - (s["chosen"] as Array).size()


func relation_word(v: float) -> String:
	for step: Array in [[60, "Allied"], [30, "Friendly"], [8, "Cordial"], [-8, "Neutral"], [-30, "Cool"], [-60, "Strained"]]:
		if v >= float(step[0]):
			return step[1]
	return "Hostile"


# --- Decisions ------------------------------------------------------------

## Proposal shape: {kind, id, option, target}. Returns "" or the reason it is unavailable.
func why_not(p: Dictionary) -> String:
	if not s["over"].is_empty():
		return "Your time in office has ended."
	for q: Dictionary in s["chosen"]:
		if q["kind"] == p["kind"] and q["id"] == p["id"] and q.get("target", "") == p.get("target", ""):
			return "Already decided this month."
	if decisions_left() <= 0:
		return "You have used all three decisions this month."
	match String(p["kind"]):
		"event":
			if desk_item(p["id"]).is_empty():
				return "No longer on your desk."
		"policy":
			if not (p["id"] in s["agenda"]):
				return "Not on the agenda this month."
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


## Chance that a policy clears the legislature. Autocracies rarely refuse the leader.
func pass_chance(policy_id: String) -> float:
	var p: Dictionary = content["policies"][policy_id]
	if p.get("executive", false):
		return 1.0
	if not is_democracy(s["player"]):
		return 0.97
	return clampf(0.42 + float(me()["approval"]) * 0.011 - float(p.get("dispute", 0.0)), 0.1, 0.98)


func action_chance(action_id: String, target: String) -> float:
	var a: Dictionary = content["actions"][action_id]
	if not a.has("accept"):
		return 1.0
	var v := float(a["accept"]) + rel(s["player"], target) * 0.009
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
	for e: Dictionary in s["desk"]:
		if not _was_chosen(e["uid"]):
			var ev: Dictionary = content["events"][e["id"]]
			if ev.has("ignored"):
				_outcome(e["title"], SimText.fill(self, ev["ignored"]["result"], e["vars"]), "ignored")
				SimEffects.apply(self, ev["ignored"].get("effects", []), pid, e["vars"], "Left unanswered: " + String(e["title"]))
	SimWorld.step(self)
	SimEffects.index_mods(self)
	for id: String in data:
		SimEconomy.step(self, id)
	SimEffects.age_mods(self)
	SimEffects.fade_relations(self)
	SimPolitics.step(self)
	SimPolitics.check_goals(self)
	s["report"]["after"] = me().duplicate()
	s["history"].append(_history_row())
	s["log"].append({"month": s["month"], "chosen": s["chosen"].map(func(p: Dictionary) -> String: return String(p.get("label", p["id"])))})
	s["month"] = int(s["month"]) + 1
	s["office"] = int(s["office"]) + 1
	if s["over"].is_empty():
		SimDesk.prepare(self)
	return s["report"]


func _open_report() -> void:
	s["report"] = {"month": s["month"], "outcomes": [], "causes": {}, "before": me().duplicate()}
	s["news"] = []


func _history_row() -> Dictionary:
	var row := {}
	for m: String in ["gdp", "growth", "inflation", "unemployment", "debt", "balance", "approval", "stability"]:
		row[m] = snappedf(float(me()[m]), 0.001)
	return row


func _was_chosen(uid: String) -> bool:
	for p: Dictionary in s["chosen"]:
		if p["kind"] == "event" and p["id"] == uid:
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
			var good := rng.randf() < float(opt.get("chance", 1.0))
			var branch: Dictionary = opt if good else opt["else"]
			_outcome(e["title"], SimText.fill(self, branch["result"], e["vars"]), "done" if good else "failed")
			SimEffects.apply(self, branch.get("effects", []), pid, e["vars"], String(e["title"]) + ": " + SimText.fill(self, opt["label"], e["vars"]))
		"policy":
			var pol: Dictionary = content["policies"][p["id"]]
			s["cool"]["pol:" + String(p["id"])] = int(s["month"]) + int(pol.get("cooldown", 18))
			if rng.randf() < pass_chance(p["id"]):
				_outcome(pol["title"], pol["result"], "done")
				SimEffects.apply(self, pol["effects"], pid, {}, pol["title"])
			else:
				_outcome(pol["title"], "The legislature voted it down. Support for the government was too thin to carry it.", "failed")
				SimEffects.apply(self, [{"m": "approval", "now": -1.5}], pid, {}, "Defeat in the legislature: " + String(pol["title"]))
				s["cool"]["pol:" + String(p["id"])] = int(s["month"]) + 6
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
	SimEffects.apply(self, branch.get("effects", []), pid, vars, title)
	if good and a.has("bystanders"):
		SimEffects.bystanders(self, pid, target, float(a["bystanders"]), title)


## Keep playing the same country as its next government.
func continue_as_successor() -> void:
	assert(not s["over"].is_empty())
	s["over"] = {}
	s["office"] = 0
	s["terms"] = 1
	me()["approval"] = 52.0
	me()["stability"] = maxf(float(me()["stability"]), 28.0)
	s["goals"] = SimPolitics.make_goals(self)
	SimDesk.prepare(self)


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
		"sanctions": return SimEconomy.sanction_load(self, id)
		"to_election": return float(months_to_election(id))
	return float(s["c"][id][what])


func months_to_election(id: String) -> int:
	var e: Dictionary = data[id].get("election", {})
	if e.is_empty() or not is_democracy(id) or invaded(id):
		return 999
	var at := (int(e["year"]) - 2026) * 12 + int(e["month"]) - 1
	while at < int(s["month"]):
		at += int(e["term"]) * 12
	return at - int(s["month"])


## No vote is held while another army is attacking.
func invaded(id: String) -> bool:
	return s["wars"].any(func(w: Dictionary) -> bool: return w["b"] == id)


## Authored text with the country's own names and figures in place of {tokens}.
func fill(text: String, vars: Dictionary) -> String:
	return SimText.fill(self, text, vars)
