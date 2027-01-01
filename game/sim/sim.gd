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
var _mods_by: Dictionary = {}


func _init(static_data: Dictionary, game_content: Dictionary) -> void:
	data = static_data
	content = game_content


# --- Lifecycle -------------------------------------------------------------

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
			_shift_rel(w["a"], w["b"], -60.0)
	for w: Dictionary in s["wars"]:
		for id: String in [w["a"], w["b"]]:
			s["b"][id]["war"] = _war_weight(id)
	s["goals"] = _make_goals()
	_open_report()
	_prepare_month()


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


# --- Reading ---------------------------------------------------------------

func me() -> Dictionary:
	return s["c"][s["player"]]


func country_name(id: String) -> String:
	return data[id]["name"]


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


# --- Decisions -------------------------------------------------------------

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
			if _desk_item(p["id"]).is_empty():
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
				if not _pair_test(cond, p["target"]):
					return String(cond[-1])
	return ""


func choose(p: Dictionary) -> String:
	var reason := why_not(p)
	if reason == "":
		s["chosen"].append(p.duplicate(true))
	return reason


func unchoose(index: int) -> void:
	s["chosen"].remove_at(index)


func _desk_item(uid: String) -> Dictionary:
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


# --- Turn ------------------------------------------------------------------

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
				_outcome(e["title"], fill(ev["ignored"]["result"], e["vars"]), "ignored")
				_apply(ev["ignored"].get("effects", []), pid, e["vars"], "Left unanswered: " + String(e["title"]))
	_world_step()
	_index_mods()
	for id: String in data:
		_country_step(id)
	_age_mods()
	_fade_relations()
	_politics_step()
	_check_goals()
	s["report"]["after"] = me().duplicate()
	s["history"].append(_history_row())
	s["log"].append({"month": s["month"], "chosen": s["chosen"].map(func(p: Dictionary) -> String: return String(p.get("label", p["id"])))})
	s["month"] = int(s["month"]) + 1
	s["office"] = int(s["office"]) + 1
	if s["over"].is_empty():
		_prepare_month()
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
			var e := _desk_item(p["id"])
			var opt: Dictionary = content["events"][e["id"]]["options"][int(p["option"])]
			var good := rng.randf() < float(opt.get("chance", 1.0))
			var branch: Dictionary = opt if good else opt["else"]
			_outcome(e["title"], fill(branch["result"], e["vars"]), "done" if good else "failed")
			_apply(branch.get("effects", []), pid, e["vars"], String(e["title"]) + ": " + fill(opt["label"], e["vars"]))
		"policy":
			var pol: Dictionary = content["policies"][p["id"]]
			s["cool"]["pol:" + String(p["id"])] = int(s["month"]) + int(pol.get("cooldown", 18))
			if rng.randf() < pass_chance(p["id"]):
				_outcome(pol["title"], pol["result"], "done")
				_apply(pol["effects"], pid, {}, pol["title"])
			else:
				_outcome(pol["title"], "The legislature voted it down. Support for the government was too thin to carry it.", "failed")
				_apply([{"m": "approval", "now": -1.5}], pid, {}, "Defeat in the legislature: " + String(pol["title"]))
				s["cool"]["pol:" + String(p["id"])] = int(s["month"]) + 6
		"action":
			_resolve_action(p["id"], p["target"])


func _resolve_action(aid: String, target: String) -> void:
	var a: Dictionary = content["actions"][aid]
	var pid: String = s["player"]
	var vars := {"other": target}
	var title := fill(a["title"], vars)
	s["cool"]["act:%s:%s" % [aid, target]] = int(s["month"]) + int(a.get("cooldown", 6))
	var good := rng.randf() < action_chance(aid, target)
	var branch: Dictionary = a if good else a["else"]
	_outcome(title, fill(branch["result"], vars), "done" if good else "failed")
	_apply(branch.get("effects", []), pid, vars, title)
	if good and a.has("bystanders"):
		_bystanders(pid, target, float(a["bystanders"]), title)


## Third parties judge an act by how they feel about its target. Strong feelings only.
func _bystanders(actor: String, target: String, weight: float, title: String) -> void:
	var moved := []
	for id: String in data:
		if id == actor or id == target:
			continue
		var r := rel(id, target)
		if absf(r) < 25.0:
			continue
		var d := weight * r / 100.0
		_shift_rel(actor, id, d)
		if absf(d) >= 2.0:
			moved.append([absf(d) * sqrt(float(s["c"][id]["gdp"])), id, d])
	moved.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	for row: Array in moved.slice(0, 2):
		_news("%s %s." % [country_name(row[1]), "welcomes the move" if float(row[2]) > 0.0 else "objects"], title, [row[1]], 2)


# --- Effects ---------------------------------------------------------------

func _apply(effects: Array, id: String, vars: Dictionary, cause: String) -> void:
	for e: Dictionary in effects:
		if e.has("p") and rng.randf() >= float(e["p"]):
			continue
		var who: String = vars.get("other", "") if e.get("to", "") == "other" else id
		if who == "":
			continue
		var scale := 1.0
		if e.has("size"):   # effect of a foreign act scales with the weight of the sender
			var sender: String = id if who != id else String(vars.get("other", id))
			scale = clampf(sqrt(float(s["c"][sender]["gdp"]) / maxf(0.01, float(s["c"][who]["gdp"]))) * float(e["size"]), 0.02, 1.6)
		if e.has("m"):
			if e.has("now"):
				_bump(who, e["m"], float(e["now"]) * scale, cause)
			if e.has("shift"):
				s["mods"].append({"c": who, "m": e["m"], "v": float(e["shift"]) * scale, "left": int(e.get("for", 12)), "lag": int(e.get("lag", 0)), "cause": cause})
		elif e.has("rel"):
			_shift_rel(id, String(vars["other"]), float(e["rel"]))
		elif e.has("rel_foe"):
			if vars.has("foe"):
				_shift_rel(id, String(vars["foe"]), float(e["rel_foe"]))
		elif e.has("allies"):
			for o: String in data:
				if o != id and allied(id, o):
					_shift_rel(id, o, float(e["allies"]))
		elif e.has("bloc_rel"):
			for o: String in data:
				if o != id and e["bloc_rel"] in data[o]["blocs"]:
					_shift_rel(id, o, float(e["by"]))
		elif e.has("my_front"):
			for w: Dictionary in s["wars"]:
				if w["a"] == id or w["b"] == id:
					w["front"] = float(w["front"]) + float(e["my_front"]) * (1.0 if w["a"] == id else -1.0)
		elif e.has("link"):
			s["links"][String(e["link"]) + ":" + key(id, vars["other"])] = {"by": id if e.get("by", "me") == "me" else String(vars["other"]), "since": s["month"]}
		elif e.has("unlink"):
			s["links"].erase(String(e["unlink"]) + ":" + key(id, vars["other"]))
		elif e.has("flag"):
			s["flags"][e["flag"]] = int(s["month"]) + int(e.get("for", 1200))
		elif e.has("event"):
			s["queue"].append({"id": e["event"], "at": int(s["month"]) + rng.randi_range(int(e["in"][0]), int(e["in"][1])), "vars": vars.duplicate()})
		elif e.has("world"):
			s["world"][e["world"]] = clampf(float(s["world"][e["world"]]) + float(e["by"]), -5.0, 5.0)
		elif e.has("war"):
			_start_war(id, vars["other"], cause)
		elif e.has("peace"):
			_end_war(id, vars["other"], cause)
		elif e.has("mediate"):
			for foe: String in at_war(vars["other"]):
				_end_war(vars["other"], foe, cause)
		elif e.has("front"):
			for w: Dictionary in s["wars"]:
				if key(w["a"], w["b"]) == key(id, vars["other"]):
					w["front"] = float(w["front"]) + float(e["front"]) * (1.0 if w["a"] == id else -1.0)
		elif e.has("bystanders"):
			_bystanders(id, vars["other"], float(e["bystanders"]), cause)
		elif e.has("everyone"):
			for o: String in data:
				if o != id:
					_shift_rel(id, o, float(e["everyone"]))
		else:
			push_error("Unknown effect %s" % e)


func _bump(id: String, m: String, v: float, cause: String) -> void:
	var c: Dictionary = s["c"][id]
	var old := float(c[m])
	if m == "gdp":
		c[m] = maxf(0.001, old * (1.0 + v / 100.0))
	elif m == "debt":
		c[m] = clampf(old + v, 0.0, 600.0)
	else:
		c[m] = clampf(old + v, METRICS[m][1], METRICS[m][2])
	_cause(id, m, float(c[m]) - old, cause)


func _cause(id: String, m: String, v: float, cause: String) -> void:
	if id != s["player"] or is_zero_approx(v):
		return
	var t: Dictionary = s["report"]["causes"]
	if not t.has(m):
		t[m] = {}
	t[m][cause] = float(t[m].get(cause, 0.0)) + v


func _shift_rel(a: String, b: String, v: float) -> void:
	var k := key(a, b)
	s["rel"][k] = clampf(float(s["rel"].get(k, 0.0)) + v, -120.0, 120.0)


func _index_mods() -> void:
	_mods_by = {}
	for mod: Dictionary in s["mods"]:
		if int(mod["lag"]) <= 0:
			if not _mods_by.has(mod["c"]):
				_mods_by[mod["c"]] = []
			_mods_by[mod["c"]].append(mod)


func _age_mods() -> void:
	var keep := []
	for mod: Dictionary in s["mods"]:
		if int(mod["lag"]) > 0:
			mod["lag"] = int(mod["lag"]) - 1
		else:
			mod["left"] = int(mod["left"]) - 1
		if int(mod["left"]) > 0:
			keep.append(mod)
	s["mods"] = keep
	for f: String in s["flags"].keys():
		if int(s["flags"][f]) <= int(s["month"]):
			s["flags"].erase(f)


func _fade_relations() -> void:
	for k: String in s["rel"].keys():
		var v := float(s["rel"][k]) * 0.985
		if absf(v) < 0.05:
			s["rel"].erase(k)
		else:
			s["rel"][k] = v


# --- Country model ---------------------------------------------------------

func _country_step(id: String) -> void:
	var c: Dictionary = s["c"][id]
	var b: Dictionary = s["b"][id]
	var d: Dictionary = data[id]
	var w: Dictionary = s["world"]
	var open := clampf(float(d["openness"]) / 100.0, 0.1, 1.5)
	var gap := float(c["growth"]) - float(b["growth"])
	var hot := maxf(0.0, float(c["inflation"]) - maxf(4.0, float(b["inflation"])))
	# The starting figures of a country already at war include that war. Only the change since then counts, so peace brings relief.
	var fighting := not at_war(id).is_empty()
	var war_weight := _war_weight(id) - float(b.get("war", 0.0))
	var weariness := (4.0 - 0.9 * minf(20.0, _war_months(id) if b.get("war", 0.0) == 0.0 else float(s["month"]) * 0.35 + 5.0)) if fighting else (5.0 if b.get("war", 0.0) > 0.0 else 0.0)
	var sanction := _sanction_load(id)
	var energy := float(d["energy_exports"])   # + exporter, - importer, as a share of GDP
	var parts := {
		"growth": [
			["World demand", float(w["demand"]) * open * 1.1], ["Oil prices", float(w["oil"]) * clampf(energy * 0.12, -0.6, 2.5)],
			["Instability", -0.07 * maxf(0.0, 35.0 - float(c["stability"]))], ["High inflation", -minf(4.0, hot * 0.06)],
			["Debt burden", -minf(3.0, 0.03 * maxf(0.0, float(c["debt"]) - float(b["debt"]) - 15.0))],
			["Sanctions", -sanction], ["War", -3.0 * war_weight], ["Ordinary fluctuation", rng.randfn(0.0, 0.5) * (1.0 + open)]],
		"inflation": [
			["Oil prices", float(w["oil"]) * 0.9], ["Overheating economy", clampf(gap * 0.25, -2.0, 4.0)],
			["Loose budget", clampf((float(b["balance"]) - float(c["balance"])) * 0.3, -1.5, 8.0)],
			["Sanctions", sanction * 1.2], ["War", 3.0 * war_weight]],
		"unemployment": [["Economic growth", clampf(-gap * 0.45, -4.0, 9.0)], ["War", 1.0 * war_weight]],
		"balance": [
			["Tax revenue from growth", clampf(gap * 0.4, -6.0, 4.0)], ["Interest on debt", -clampf((float(c["debt"]) - float(b["debt"])) * 0.03, -2.0, 5.0)],
			["Oil prices", float(w["oil"]) * clampf(energy * 0.1, -0.3, 2.5)], ["Military spending", float(b["milex"]) - float(c["milex"])], ["War", -2.0 * war_weight]],
		"approval": [
			["Economic growth", clampf(gap * 1.7, -14.0, 9.0)], ["Cost of living", -minf(22.0, hot * 1.1)],
			["Jobs", clampf((float(b["unemployment"]) - float(c["unemployment"])) * 1.6, -14.0, 7.0)],
			["Time in office", -minf(9.0, float(s["office"]) * 0.16) if id == s["player"] else 0.0],
			["War", weariness]],
		"stability": [
			["Public mood", (float(c["approval"]) - float(b["approval"])) * 0.35], ["Cost of living", -minf(14.0, hot * 0.4)],
			["Jobs", minf(0.0, (float(b["unemployment"]) - float(c["unemployment"])) * 0.7)], ["War", -9.0 * war_weight]],
		"integrity": [], "freedom": [], "milex": [["War", 1.5 * war_weight]],
	}
	var start := c.duplicate()
	for m: String in METRICS:
		_move(id, c, b, m, parts[m])
	var real := float(c["growth"]) / 1200.0
	var old_gdp := float(c["gdp"])
	c["gdp"] = maxf(0.001, old_gdp * (1.0 + real))
	_cause(id, "gdp", float(c["gdp"]) - old_gdp, "Economic growth")
	# Debt-to-GDP: deficits add, nominal growth erodes. Erosion is capped: runaway inflation also raises borrowing costs.
	var nominal := minf(float(start["growth"]) + clampf(float(start["inflation"]), 0.0, 12.0), 16.0)
	var steady := float(b["debt"]) * (float(b["growth"]) + clampf(float(b["inflation"]), 0.0, 12.0)) / 1200.0
	var borrow := -float(c["balance"]) / 12.0
	var erode := -float(c["debt"]) * nominal / 1200.0
	var old_debt := float(c["debt"])
	# Structural gap between reported deficits and debt paths (grants, asset sales) is held constant.
	var residual := clampf(steady + float(b["balance"]) / 12.0, -0.15, 0.15)
	c["debt"] = clampf(old_debt + borrow + erode + residual, 0.0, 600.0)
	_cause(id, "debt", borrow, "Budget deficit" if borrow > 0.0 else "Budget surplus")
	_cause(id, "debt", float(c["debt"]) - old_debt - borrow, "Growth and inflation")
	c["pop"] = float(c["pop"]) * (1.0 + float(d["pop_growth"]) / 1200.0)


## Moves metric m toward base + parts + modifiers; books each part's exact share of the change.
func _move(id: String, c: Dictionary, b: Dictionary, m: String, parts: Array) -> void:
	var spec: Array = METRICS[m]
	var rate: float = spec[0]
	var old := float(c[m])
	var total := float(b[m]) - old
	var booked := [["Return to normal", rate * total]]
	for p: Array in parts:
		total += float(p[1])
		booked.append([p[0], rate * float(p[1])])
	var mods: Array = _mods_by.get(id, []).filter(func(mod: Dictionary) -> bool: return mod["m"] == m)
	var sum := 0.0
	for mod: Dictionary in mods:
		sum += float(mod["v"])
	var fade := _diminish(id, m, sum)
	for mod: Dictionary in mods:
		total += float(mod["v"]) * fade
		booked.append([mod["cause"], rate * float(mod["v"]) * fade])
	var now := clampf(old + rate * total, spec[1], spec[2])
	c[m] = now
	if id != s["player"]:
		return
	var raw := rate * total
	var k := (now - old) / raw if absf(raw) > 1e-9 else 0.0
	for r: Array in booked:
		_cause(id, m, float(r[1]) * k, r[0])


## Measures add up to less and less: one good reform helps, ten do not help ten times as much. Losses are not softened.
## Richer economies have less room to catch up.
func _diminish(id: String, m: String, sum: float) -> float:
	var cap := INF
	match m:
		"growth": cap = lerpf(3.2, 1.3, smoothstep(3000.0, 45000.0, _value("income", id))) if sum > 0.0 else INF
		"unemployment": cap = maxf(1.0, float(s["b"][id]["unemployment"]) * 0.35) if sum < 0.0 else INF
		"approval": cap = 14.0 if sum > 0.0 else INF
		"stability", "integrity", "freedom": cap = 24.0 if sum > 0.0 else INF
		"balance": cap = 6.0 if sum > 0.0 else INF
	var k := absf(sum) / cap
	return tanh(k) / k if k > 0.001 else 1.0


func _war_weight(id: String) -> float:
	var w := 0.0
	for foe: String in at_war(id):
		w += clampf(sqrt(military(foe) / maxf(0.0001, military(id))), 0.1, 2.0)
	return minf(w, 2.5)


func _war_months(id: String) -> float:
	var n := 0
	for w: Dictionary in s["wars"]:
		if w["a"] == id or w["b"] == id:
			n = maxi(n, int(w["months"]))
	return n


## Growth points lost to sanctions, by the combined size of the countries imposing them.
func _sanction_load(id: String) -> float:
	var load_sum := 0.0
	var mine := float(s["c"][id]["gdp"])
	for k: String in s["links"]:
		if not k.begins_with("sanction:") or not (id in k):
			continue
		var pair := k.trim_prefix("sanction:").split("|")
		var foe := pair[0] if pair[1] == id else pair[1]
		var hit := sqrt(float(s["c"][foe]["gdp"]) / maxf(0.01, mine)) * 0.45
		load_sum += minf(2.0, hit) if s["links"][k]["by"] == foe else minf(0.8, hit * 0.35)
	return minf(load_sum, 5.0)


# --- World -----------------------------------------------------------------

func _world_step() -> void:
	var w: Dictionary = s["world"]
	w["oil"] = clampf(float(w["oil"]) * 0.9 + rng.randfn(0.0, 0.22), -3.0, 4.0)
	w["demand"] = clampf(float(w["demand"]) * 0.93 + rng.randfn(0.0, 0.14), -4.0, 2.5)
	w["tension"] = clampf(float(w["tension"]) * 0.95, 0.0, 5.0)
	for war: Dictionary in s["wars"].duplicate():
		war["months"] = int(war["months"]) + 1
		var mine: bool = war["a"] == s["player"] or war["b"] == s["player"]
		var a_str := _war_strength(war["a"], war["b"])
		var b_str := _war_strength(war["b"], war["a"])
		war["front"] = float(war["front"]) * 0.97 + (a_str / maxf(1e-9, a_str + b_str) - 0.5) * 0.10 + rng.randfn(0.0, 0.03)
		if absf(float(war["front"])) >= 1.0:
			var won: bool = float(war["front"]) > 0.0
			_settle_war(war["a"] if won else war["b"], war["b"] if won else war["a"])
		elif not mine and rng.randf() < 0.012 + 0.0006 * float(war["months"]):
			_end_war(war["a"], war["b"], "Exhaustion on both sides")
	_foreign_moves()


## Other governments act for their own reasons. Only notable moves reach the briefing.
func _foreign_moves() -> void:
	var ids: Array = data.keys()
	var pid: String = s["player"]
	for id: String in ids:
		if id == pid:
			continue
		var c: Dictionary = s["c"][id]
		if float(c["stability"]) < 22.0 and rng.randf() < (22.0 - float(c["stability"])) * 0.0016:
			_apply([{"m": "stability", "now": -6.0}, {"m": "growth", "shift": -4.0, "for": 9}, {"m": "freedom", "shift": -8.0, "for": 36}], id, {}, "Coup")
			c["approval"] = 45.0
			_news("The army seizes power in %s." % country_name(id), "Stability had been collapsing for months", [id], 5)
		elif float(c["debt"]) > 95.0 and float(c["balance"]) < -5.0 and float(c["growth"]) < 0.5 and rng.randf() < 0.01:
			_apply([{"m": "growth", "shift": -5.0, "for": 12}, {"m": "inflation", "shift": 9.0, "for": 12}, {"m": "debt", "now": -18.0}], id, {}, "Default")
			_news("%s stops paying its debts." % country_name(id), "Deficits met shrinking growth and wary lenders", [id], 4)
			if float(c["gdp"]) > 800.0:
				s["world"]["demand"] = float(s["world"]["demand"]) - 0.6
		elif rng.randf() < 0.004:
			_disaster(id)
	# Bilateral moves: a few salient pairs each month.
	for i in 14:
		var a: String = ids[rng.randi() % ids.size()]
		if a == pid or data[a]["neighbors"].is_empty():
			continue
		var near: Array = data[a]["neighbors"]
		var b: String = near[rng.randi() % near.size()]
		var r := rel(a, b)
		if r < -40.0 and sanctions_by(a, b) == "" and rng.randf() < 0.2:
			s["links"]["sanction:" + key(a, b)] = {"by": a, "since": s["month"]}
			_shift_rel(a, b, -8.0)
			_news("%s imposes sanctions on %s." % [country_name(a), country_name(b)], "Relations have been hostile", [a, b], 4 if b == pid else 2)
		elif r < -55.0 and b != pid and not (b in at_war(a)) and not _deterred(a, b) and rng.randf() < 0.03 + 0.01 * float(s["world"]["tension"]):
			_start_war(a, b, "A long hostility with no one willing to mediate")
		elif r < 0.0 and rng.randf() < 0.3:
			_shift_rel(a, b, rng.randf_range(-9.0, 5.0))
		elif r > 45.0 and not has_link("trade", a, b) and rng.randf() < 0.1:
			s["links"]["trade:" + key(a, b)] = {"by": a, "since": s["month"]}
			_shift_rel(a, b, 5.0)
			_news("%s and %s sign a trade agreement." % [country_name(a), country_name(b)], "Close relations made it easy", [a, b], 2)


func _deterred(a: String, b: String) -> bool:
	if military(a) < military(b) * 0.8 or data[b].get("nuclear", false):
		return true
	var shield := military(b)
	for id: String in data:
		if id != b and allied(b, id):
			shield += military(id) * 0.5
	return shield > military(a) * 0.9


func _disaster(id: String) -> void:
	var kinds: Array = ["Flooding", "A severe drought"]
	if data[id]["coastal"]:
		kinds.append("A major storm")
	var kind: String = kinds[rng.randi() % kinds.size()]
	var poor := clampf(1.6 - log(1.0 + float(s["c"][id]["gdp"]) * 1000.0 / maxf(0.001, float(s["c"][id]["pop"])) / 1000.0) * 0.35, 0.3, 1.6)
	_apply([{"m": "growth", "shift": -1.8 * poor, "for": 6}], id, {}, kind)
	s["flags"]["disaster:" + id] = int(s["month"]) + 3
	_news("%s hits %s." % [kind, country_name(id)], "Relief needs are growing", [id], 3 if id in data[s["player"]]["neighbors"] else 1)


func _start_war(a: String, b: String, cause: String) -> void:
	if b in at_war(a):
		return
	s["wars"].append({"a": a, "b": b, "months": 0, "front": 0.0})
	_shift_rel(a, b, -70.0)
	s["world"]["tension"] = float(s["world"]["tension"]) + 1.0
	if float(data[a]["energy_exports"]) > 5.0 or float(data[b]["energy_exports"]) > 5.0:
		s["world"]["oil"] = float(s["world"]["oil"]) + 0.8
	_news("%s and %s are at war." % [country_name(a), country_name(b)], cause, [a, b], 6)
	for id: String in data:
		if id != a and id != b and allied(id, b):
			_shift_rel(id, a, -25.0)


## Own forces plus a share of what allies send to the side that did not start the war.
func _war_strength(id: String, foe: String) -> float:
	var v := military(id)
	for w: Dictionary in s["wars"]:
		if w["b"] == id and w["a"] == foe:
			for ally: String in data:
				if ally != id and ally != foe and (allied(id, ally) or rel(id, ally) > 30.0):
					v += military(ally) * 0.12
	return v


func _settle_war(winner: String, loser: String) -> void:
	_bump(winner, "approval", 9.0, "Victory over " + country_name(loser))
	_bump(loser, "approval", -18.0, "Defeat by " + country_name(winner))
	_bump(loser, "stability", -14.0, "Defeat by " + country_name(winner))
	s["mods"].append({"c": loser, "m": "growth", "v": -3.0, "left": 18, "lag": 0, "cause": "War damage"})
	s["mods"].append({"c": loser, "m": "balance", "v": -2.0, "left": 24, "lag": 0, "cause": "War reparations"})
	_end_war(winner, loser, "%s can no longer hold the line" % country_name(loser))


func _end_war(a: String, b: String, cause: String) -> void:
	for i in range(s["wars"].size() - 1, -1, -1):
		var w: Dictionary = s["wars"][i]
		if key(w["a"], w["b"]) == key(a, b):
			s["wars"].remove_at(i)
			_shift_rel(a, b, 18.0)
			_news("%s and %s agree a ceasefire." % [country_name(a), country_name(b)], cause, [a, b], 5)


func _news(text: String, cause: String, ids: Array, weight: int) -> void:
	var near: int = 2 if s["player"] in ids else (1 if ids.any(func(i: String) -> bool: return i in data[s["player"]]["neighbors"]) else 0)
	s["news"].append({"text": text, "cause": cause, "ids": ids, "weight": weight + near})


# --- Politics --------------------------------------------------------------

func _politics_step() -> void:
	var pid: String = s["player"]
	var next := int(s["month"]) + 1
	for id: String in data:
		var e: Dictionary = data[id].get("election", {})
		if e.is_empty() or not is_democracy(id) or _invaded(id):
			continue
		var at := (int(e["year"]) - 2026) * 12 + int(e["month"]) - 1
		var every := int(e["term"]) * 12
		if next < at or (next - at) % every != 0:
			continue
		var c: Dictionary = s["c"][id]
		var win := rng.randf() < 1.0 / (1.0 + exp(-(float(c["approval"]) - 46.0) / 4.0))
		if id == pid:
			s["report"]["election"] = win
			if win:
				s["terms"] = int(s["terms"]) + 1
				_outcome("Election", "Voters returned your government to office.", "done")
				_bump(pid, "approval", 4.0, "Election victory")
			else:
				_end("election", "You lost the election", "Voters chose a new government. Approval stood at %d percent on polling day." % roundi(float(c["approval"])))
		else:
			if not win:
				c["approval"] = 54.0
				_shift_rel(id, pid, rng.randf_range(-8.0, 8.0))
			_news("%s: the government %s." % [country_name(id), "wins re-election" if win else "loses the election"],
				"Approval was %d percent" % roundi(float(c["approval"])) if win else "Voters wanted a change", [id], 2 + int(float(c["gdp"]) > 1500.0))
	var mine: Dictionary = me()
	# Fragile states live with little order; what topples a government is a fall below what people are used to.
	var floor_ := minf(18.0, float(s["b"][pid]["stability"]) * 0.55)
	if s["over"].is_empty() and float(mine["stability"]) < floor_ and rng.randf() < (floor_ - float(mine["stability"])) * 0.02:
		_end("ousted", "Your government has fallen", "Public order had broken down and the government could no longer carry out its decisions.")


func _end(kind: String, title: String, text: String) -> void:
	s["over"] = {"kind": kind, "title": title, "text": text, "months": int(s["month"]) + 1}


## Keep playing the same country as its next government.
func continue_as_successor() -> void:
	assert(not s["over"].is_empty())
	s["over"] = {}
	s["office"] = 0
	s["terms"] = 1
	me()["approval"] = 52.0
	me()["stability"] = maxf(float(me()["stability"]), 28.0)
	s["goals"] = _make_goals()
	_prepare_month()


# --- Goals: what this government will be judged on ------------------------

func _make_goals() -> Array:
	var c := me()
	var pool := []
	if float(c["inflation"]) > 5.0:
		pool.append([float(c["inflation"]) * 2.0, {"m": "inflation", "op": "<", "v": snappedf(maxf(3.0, float(c["inflation"]) * 0.65), 0.1), "title": "Bring prices under control"}])
	if float(c["unemployment"]) > 6.0:
		pool.append([float(c["unemployment"]) * 1.6, {"m": "unemployment", "op": "<", "v": snappedf(float(c["unemployment"]) - maxf(0.8, float(c["unemployment"]) * 0.1), 0.1), "title": "Put people back to work"}])
	if float(c["debt"]) > 60.0:
		pool.append([float(c["debt"]) * 0.18, {"m": "debt", "op": "<", "v": snappedf(float(c["debt"]) - 3.0, 0.1), "title": "Bend the debt curve"}])
	if float(c["stability"]) < 50.0:
		pool.append([60.0 - float(c["stability"]), {"m": "stability", "op": ">", "v": snappedf(float(c["stability"]) + 7.0, 1.0), "title": "Restore order"}])
	pool.append([12.0 - float(c["growth"]), {"m": "growth", "op": ">", "v": snappedf(maxf(1.5, float(s["b"][s["player"]]["growth"]) + 0.8), 0.1), "title": "Raise growth"}])
	pool.append([5.0, {"m": "approval", "op": ">", "v": 55.0, "title": "Win the country’s trust"}])
	pool.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	return pool.slice(0, 3).map(func(x: Array) -> Dictionary:
		var g: Dictionary = x[1]
		g["by"] = int(s["month"]) + 30
		g["state"] = "open"
		return g)


func _check_goals() -> void:
	for g: Dictionary in s["goals"]:
		if g["state"] != "open":
			continue
		var v := float(me()[g["m"]])
		if (v < float(g["v"])) if g["op"] == "<" else (v > float(g["v"])):
			g["hold"] = int(g.get("hold", 0)) + 1
			if int(g["hold"]) >= 3:
				g["state"] = "met"
				_outcome(g["title"], "Goal reached and held for three months.", "done")
				_bump(s["player"], "approval", 5.0, "Goal met: " + String(g["title"]))
		else:
			g["hold"] = 0
			if int(s["month"]) >= int(g["by"]):
				g["state"] = "missed"
				_outcome(g["title"], "The deadline passed without the promised result.", "failed")
				_bump(s["player"], "approval", -5.0, "Goal missed: " + String(g["title"]))


# --- Briefing --------------------------------------------------------------

func _prepare_month() -> void:
	s["chosen"] = []
	s["desk"] = []
	var due := []
	for q: Dictionary in s["queue"]:
		if int(q["at"]) <= int(s["month"]):
			due.append(q)
	for q: Dictionary in due:
		s["queue"].erase(q)
		_put_on_desk(q["id"], q["vars"])
	# Dates that were already fixed on the real calendar when the game starts.
	for eid: String in content["events"]:
		var ev: Dictionary = content["events"][eid]
		if ev.has("at") and int(ev["at"]) == int(s["month"]) and _all(ev.get("when", []), s["player"]):
			var who: String = ev.get("vars", {}).get(s["player"], "")
			_put_on_desk(eid, {"other": who} if data.has(who) else {})
	var pool := []
	for eid: String in content["events"]:
		var ev: Dictionary = content["events"][eid]
		if ev.get("chained", false) or ev.has("at") or int(s["cool"].get("ev:" + eid, -1)) > int(s["month"]):
			continue
		if _all(ev.get("when", []), s["player"]):
			var vars := _cast(ev)
			if not vars.has("none"):
				pool.append([float(ev.get("weight", 1.0)) * _urgency(ev), eid, vars])
	var want := 2 if s["month"] == 0 else (1 + int(rng.randf() < 0.55) + int(rng.randf() < 0.15))
	if s["desk"].is_empty() and pool.is_empty():
		# A quiet month: a matter settled at least a year ago may return before its usual time.
		for eid: String in content["events"]:
			var ev: Dictionary = content["events"][eid]
			var since := int(s["month"]) - int(s["cool"].get("ev:" + eid, 0)) + int(ev.get("cooldown", 24))
			if not ev.get("chained", false) and not ev.has("at") and since >= 12 and int(ev.get("cooldown", 24)) <= 48 and _all(ev.get("when", []), s["player"]):
				var vars := _cast(ev)
				if not vars.has("none"):
					pool.append([float(since), eid, vars])
	while s["desk"].size() < want and not pool.is_empty():
		var i := _pick(pool)
		_put_on_desk(pool[i][1], pool[i][2])
		pool.remove_at(i)
	s["desk"] = s["desk"].slice(0, 3)
	s["agenda"] = _make_agenda()


func _urgency(ev: Dictionary) -> float:
	var u := 1.0
	for pull: Array in ev.get("pull", []):
		u += maxf(0.0, (_value(pull[0], s["player"]) - float(pull[1])) * float(pull[2]))
	return minf(u, 12.0)


func _pick(pool: Array) -> int:
	var total := 0.0
	for p: Array in pool:
		total += float(p[0])
	var x := rng.randf() * total
	for i in pool.size():
		x -= float(pool[i][0])
		if x <= 0.0:
			return i
	return pool.size() - 1


func _put_on_desk(eid: String, vars: Dictionary) -> void:
	var ev: Dictionary = content["events"][eid]
	s["cool"]["ev:" + eid] = int(s["month"]) + int(ev.get("cooldown", 24))
	s["desk"].append({"uid": "%s@%d" % [eid, int(s["month"])], "id": eid, "vars": vars, "title": fill(ev["title"], vars), "text": fill(ev["text"], vars), "why": fill(ev.get("why", ""), vars)})


func _make_agenda() -> Array:
	var pool := []
	for pid: String in content["policies"]:
		var p: Dictionary = content["policies"][pid]
		if int(s["cool"].get("pol:" + pid, -1)) > int(s["month"]) or not _all(p.get("when", []), s["player"]):
			continue
		pool.append([float(p.get("weight", 1.0)) * _urgency(p) * rng.randf_range(0.75, 1.25), pid, p["area"]])
	pool.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	var out := []
	var areas := {}
	for row: Array in pool:
		if int(areas.get(row[2], 0)) < 2:
			areas[row[2]] = int(areas.get(row[2], 0)) + 1
			out.append(row[1])
		if out.size() == 5:
			break
	return out


# --- Conditions and text ---------------------------------------------------

func _value(what: String, id: String) -> float:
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
		"sanctions": return _sanction_load(id)
		"to_election": return float(months_to_election(id))
	return float(s["c"][id][what])


func months_to_election(id: String) -> int:
	var e: Dictionary = data[id].get("election", {})
	if e.is_empty() or not is_democracy(id) or _invaded(id):
		return 999
	var at := (int(e["year"]) - 2026) * 12 + int(e["month"]) - 1
	while at < int(s["month"]):
		at += int(e["term"]) * 12
	return at - int(s["month"])


## No vote is held while another army is attacking.
func _invaded(id: String) -> bool:
	return s["wars"].any(func(w: Dictionary) -> bool: return w["b"] == id)


func _all(conds: Array, id: String) -> bool:
	for c: Array in conds:
		if not _test(c, id):
			return false
	return true


func _test(c: Array, id: String) -> bool:
	match String(c[0]):
		"flag": return s["flags"].has(c[1])
		"no_flag": return not s["flags"].has(c[1])
		"democracy": return is_democracy(id) == bool(c[1])
		"parliamentary": return (data[id].get("election", {}).get("office", "") == "parliament") == bool(c[1])
		"coastal": return bool(data[id]["coastal"]) == bool(c[1])
		"is": return id in c[1]
		"bloc": return c[1] in data[id]["blocs"]
		"region": return data[id]["region"] in c[1]
	var v := _value(c[0], id)
	return v < float(c[2]) if c[1] == "<" else v > float(c[2])


func _pair_test(c: Array, other: String) -> bool:
	var pid: String = s["player"]
	match String(c[0]):
		"no_link": return not has_link(c[1], pid, other)
		"link": return has_link(c[1], pid, other)
		"my_sanction": return sanctions_by(pid, other) == pid
		"war": return (other in at_war(pid)) == bool(c[1])
		"neighbor": return (other in data[pid]["neighbors"]) == bool(c[1])
		"not_allied": return not allied(pid, other)
		"at_war": return not at_war(other).is_empty()
		"needs_aid": return _value("income", other) < 12000.0 or s["flags"].has("disaster:" + other) or _invaded(other)
		"other_flag": return s["flags"].has(String(c[1]) + ":" + other)
	push_error("Unknown pair test %s" % c)
	return false


## Picks the other country an event is about.
func _cast(ev: Dictionary) -> Dictionary:
	if not ev.has("cast"):
		return {}
	var pid: String = s["player"]
	var pool := []
	for id: String in data:
		if id == pid:
			continue
		var r := rel(pid, id)
		if r > float(ev.get("max_rel", 100.0)) or r < float(ev.get("min_rel", -100.0)):
			continue
		if ev["cast"] != "enemy" and id in at_war(pid):
			continue   # countries at war with each other do not trade, ask favours or quarrel over fish
		var near: bool = id in data[pid]["neighbors"]
		var size := sqrt(float(s["c"][id]["gdp"]))
		var w := 0.0
		match String(ev["cast"]):
			"neighbor": w = 1.0 if near else 0.0
			"tense_neighbor": w = maxf(0.0, 12.0 - r) if near else 0.0
			"rival": w = maxf(0.0, -10.0 - r) * (4.0 if near else 1.0) * size
			"friend": w = maxf(0.0, r - 25.0) * size
			"power": w = size * size if float(s["c"][id]["gdp"]) > 1000.0 else 0.0
			"coastal_neighbor": w = 1.0 if near and data[id]["coastal"] else 0.0
			"enemy": w = 1.0 if id in at_war(pid) else 0.0
			"sanctioner": w = 1.0 if sanctions_by(pid, id) == id else 0.0
			"struck": w = (3.0 if near else 1.0) if s["flags"].has("disaster:" + id) else 0.0
			"attacked_neighbor": w = 1.0 if near and _invaded(id) else 0.0
		if w > 0.0:
			pool.append([w, id])
	if pool.is_empty():
		return {"none": true}
	var vars := {"other": pool[_pick(pool)][1]}
	if ev.get("foe", false):
		# The country the other one is really at odds with: an enemy at war first, then the worst relation of weight.
		var foes := []
		for id: String in data:
			var r := rel(vars["other"], id)
			if id != pid and id != vars["other"] and (r < -12.0 or id in at_war(vars["other"])):
				foes.append([(400.0 if id in at_war(vars["other"]) else 0.0) - r * sqrt(float(s["c"][id]["gdp"])), id])
		if foes.is_empty():
			return {"none": true}
		foes.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
		vars["foe"] = foes[0][1]
	return vars


func fill(text: String, vars: Dictionary) -> String:
	if not "{" in text:
		return text
	var pid: String = s["player"]
	var c: Dictionary = s["c"][pid]
	var put := {"country": country_name(pid), "capital": String(data[pid]["capital"]), "forces": "army" if float(c["milex"]) > 0.05 else "police"}
	if "{election}" in text:
		put["election"] = date_text(months_to_election(pid))
	for m: String in ["inflation", "growth", "unemployment"]:
		put[m] = _percent(float(c[m]))
	put["inflation_usual"] = _percent(maxf(0.0, float(s["b"][pid]["inflation"])))
	put["pop_growth"] = _percent(float(data[pid]["pop_growth"]))
	put["debt"] = _percent(float(c["debt"])) + " of GDP"
	put["milex"] = _percent(float(c["milex"])) + " of GDP"
	put["balance"] = ("a deficit of %s of GDP" if float(c["balance"]) < 0.0 else "a surplus of %s of GDP") % _percent(absf(float(c["balance"])))
	put["approval"] = "%d percent" % roundi(float(c["approval"]))
	put["stability"] = str(roundi(float(c["stability"])))
	put["income"] = "$%s" % _rounded(_value("income", pid))
	put["jobs"] = _rounded(clampf(float(c["pop"]) * 120.0, 40.0, 6000.0))
	if vars.has("other"):
		var o: String = vars["other"]
		put["other"] = country_name(o)
		put["other_capital"] = String(data[o]["capital"])
		put["relation"] = relation_word(rel(pid, o)).to_lower()
		for w: Dictionary in s["wars"]:
			if key(w["a"], w["b"]) == key(pid, o):
				var f := float(w["front"]) * (1.0 if w["a"] == pid else -1.0)
				put["war_months"] = str(int(w["months"]) + 1)
				put["front"] = "Your forces are advancing." if f > 0.2 else ("The enemy is advancing." if f < -0.2 else "The front has barely moved.")
	if vars.has("foe"):
		put["foe"] = country_name(vars["foe"])
	return text.format(put)


static func _percent(v: float) -> String:
	return ("%.1f" % v).trim_suffix(".0").replace("-", "−") + " percent"


## 1834 -> "1,800": two significant digits, grouped.
static func _rounded(v: float) -> String:
	var step := pow(10.0, maxf(0.0, floorf(log(maxf(v, 1.0)) / log(10.0)) - 1.0))
	var t := str(int(roundf(v / step) * step))
	for i in range(t.length() - 3, 0, -3):
		t = t.insert(i, ",")
	return t
