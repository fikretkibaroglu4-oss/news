class_name SimRival
extends RefCounted
## The one person who wants your job. Picks your weakest figure, campaigns on it, and gains when you fail.
## Static functions over a Sim: the state stays in one place, `sim.s`. `s.rival` is {name, style, standing, issue, from, since, said}.

const ISSUES := {"growth": 1.2, "inflation": 2.5, "unemployment": 1.5, "balance": 2.5, "stability": 8.0, "integrity": 8.0, "freedom": 8.0}   ## change that counts as one unit of trouble
const CAMPAIGN := 5     ## months between two campaigns


static func setup(sim: Sim, standing := 46.0) -> void:
	var styles: Array = sim.content["rivals"]["styles"].keys()
	sim.s["rival"] = {"name": SimCabinet.invent_name(sim), "style": styles[sim.rng.randi() % styles.size()], "standing": standing + sim.rng.randf_range(-5.0, 5.0), "issue": "", "from": 0.0, "since": 0, "said": ""}
	_campaign(sim)


static func me(sim: Sim) -> Dictionary:
	return sim.s["rival"]


static func shift(sim: Sim, by: float) -> void:
	if sim.s.has("rival"):
		me(sim)["standing"] = clampf(float(me(sim)["standing"]) + by, 5.0, 95.0)


static func role(sim: Sim) -> String:
	if sim.is_democracy(sim.s["player"]):
		return "Leader of the opposition"
	return "Opposition candidate" if sim.votes(sim.s["player"]) else "Rival inside the ruling circle"


## The figure that looks worst against where the country started, with a taste for the rival's own theme.
static func _weak_spot(sim: Sim) -> String:
	var c := sim.me()
	var b: Dictionary = sim.s["b"][sim.s["player"]]
	var themes: Dictionary = sim.content["rivals"]["styles"][me(sim)["style"]]["themes"]
	var best := "growth"
	var top := -INF
	for m: String in ISSUES:
		var v := (float(b[m]) - float(c[m])) * float(Sim.BETTER[m]) / float(ISSUES[m]) + float(themes.get(m, 0.0)) + (-0.8 if m == me(sim)["issue"] else 0.0)
		v -= clampf(SimMemory.trend(sim, m), -1.5, 1.5) * 0.5   # what is getting worse will be worse by the next campaign
		if not SimMemory.broken(sim, m).is_empty(): v += 1.5
		if m in ["integrity", "freedom", "stability"]: v += (45.0 - float(c[m])) / 40.0
		if m == "unemployment": v += (float(c[m]) - 8.0) / 10.0
		if v > top:
			top = v
			best = m
	return best


static func _campaign(sim: Sim) -> void:
	var r := me(sim)
	r["issue"] = _weak_spot(sim)
	r["from"] = float(sim.me()[r["issue"]])
	r["since"] = int(sim.s["month"])
	var lines: Array = sim.content["rivals"]["lines"][r["issue"]]
	r["said"] = lines[sim.rng.randi() % lines.size()]
	r["said"] = argument(sim, r["issue"], r["said"])
	if not r.has("plan") or r["plan"] == "":
		r["plan"] = choose_plan(sim)
		r["plan_at"] = int(sim.s["month"]) + 3


## The strongest thing that can be said about a figure: a promise not kept, then a decision that made it worse, then the general complaint.
static func argument(sim: Sim, m: String, general: String) -> String:
	if not SimMemory.broken(sim, m).is_empty(): return "“The government promised to do better on %s. It did not keep its word.”" % NAMES[m]
	var d := SimMemory.harm(sim, m)
	return general if d.is_empty() else "“The government decided this itself in %s: ‘%s’. The figures show the result.”" % [sim.date_text(int(d["at"]) - int(sim.s["month"])), d["title"]]


# --- Plans -------------------------------------------------------------------
# The opponent picks what promises most, two or three months ahead. The player sees it coming and can take the ground away.

const PLANS := ["minister", "rally", "pledge", "statesman"]


## What each plan would bring now, judged as the opponent judges it.
static func weigh(sim: Sim, plan: String) -> float:
	var gap := float(me(sim)["standing"]) - float(sim.me()["approval"])
	match plan:
		"minister": return (62.0 - float(SimCabinet.at(sim, wavering(sim))["loyalty"])) * 0.16 + 1.0
		"rally": return gap * 0.18 + (48.0 - float(sim.me()["stability"])) * 0.05 + (1.2 if me(sim)["style"] in ["tribune", "general"] else 0.0)
		"pledge":
			var vote := sim.months_to_election(sim.s["player"])
			return 5.0 if vote > 3 and vote <= 12 else 1.4
		"statesman": return -gap * 0.14 + (1.0 if me(sim)["style"] in ["professor", "prosecutor"] else 0.0)
	return 0.0


static func choose_plan(sim: Sim) -> String:
	if not sim.s.has("cabinet"): return ""
	var best := ""
	var top := -INF
	for p: String in PLANS:
		var v := weigh(sim, p) + sim.rng.randf_range(0.0, 1.0) - (2.5 if p == me(sim).get("last", "") else 0.0) + 0.8 * float((me(sim).get("learnt", {}) as Dictionary).get(p, 0.0))   # what worked before is tried again
		if v > top:
			top = v
			best = p
	return best


## The minister easiest to win over.
static func wavering(sim: Sim) -> String:
	var out: String = SimCabinet.POSTS[0]
	for post: String in SimCabinet.POSTS:
		if float(SimCabinet.at(sim, post)["loyalty"]) < float(SimCabinet.at(sim, out)["loyalty"]): out = post
	return out


## Whether the ground is still there when the day comes.
static func works(sim: Sim, plan: String) -> bool:
	match plan:
		"minister": return float(SimCabinet.at(sim, wavering(sim))["loyalty"]) < 62.0
		"rally": return float(sim.me()["approval"]) < 50.0
		"pledge": return improvement(sim) < 0.25
		"statesman": return float(me(sim)["standing"]) < float(sim.me()["approval"]) + 5.0
	return false


static func carry_out(sim: Sim) -> void:
	var r := me(sim)
	var plan: String = r["plan"]
	r["plan"] = ""
	r["last"] = plan
	var spec: Dictionary = sim.content["rivals"]["plans"][plan]
	var part: Dictionary = spec["works"] if works(sim, plan) else spec["fails"]
	var learnt: Dictionary = r.get_or_add("learnt", {})
	learnt[plan] = clampf(float(learnt.get(plan, 0.0)) * 0.5 + (1.0 if part == spec["works"] else -1.0), -1.5, 1.5)
	var vars := {"post": wavering(sim)}
	if plan == "minister" and works(sim, plan): SimCabinet.at(sim, wavering(sim))["loyalty"] = maxf(0.0, float(SimCabinet.at(sim, wavering(sim))["loyalty"]) - 14.0)
	sim._outcome(SimText.fill(sim, spec["title"], vars), SimText.fill(sim, part["result"], vars), "failed" if part == spec["works"] else "done")
	SimEffects.apply(sim, part["effects"], sim.s["player"], vars, "Opposition campaign")


## How far the figure the campaign is about has moved the right way since it began. 0.5 ends the argument.
static func improvement(sim: Sim) -> float:
	var r := me(sim)
	return (float(sim.me()[r["issue"]]) - float(r["from"])) * float(Sim.BETTER[r["issue"]]) / float(ISSUES[r["issue"]])


static func step(sim: Sim) -> void:
	var r := me(sim)
	for o: Dictionary in sim.s["report"]["outcomes"]:
		if o["tone"] != "done": shift(sim, 1.0)
	shift(sim, (50.0 + (46.0 - float(sim.me()["approval"])) * 1.3 - float(r["standing"])) * 0.10)
	if r.get("plan", "") != "" and int(sim.s["month"]) >= int(r["plan_at"]): carry_out(sim)
	var better := improvement(sim)
	if better >= 0.5:
		shift(sim, -6.0)
		sim._outcome("%s loses an argument" % r["name"], "The campaign on %s fell flat: the figures have improved." % NAMES[r["issue"]], "done")
		_campaign(sim)
	elif int(sim.s["month"]) - int(r["since"]) >= CAMPAIGN:
		if better < -0.4: shift(sim, 4.0)
		_campaign(sim)


const NAMES := {"growth": "the economy", "inflation": "prices", "unemployment": "jobs", "balance": "the budget", "stability": "public order", "integrity": "corruption", "freedom": "civil rights"}


## Approval points the campaign costs every month it runs.
static func drag(sim: Sim) -> float:
	return -maxf(0.0, float(me(sim)["standing"]) - 45.0) * 0.035 if sim.s.has("rival") else 0.0


## Where nobody votes, a strong rival gathers people who would act.
static func plot(sim: Sim) -> float:
	return -maxf(0.0, float(me(sim)["standing"]) - 50.0) * 0.16 if sim.s.has("rival") and not sim.votes(sim.s["player"]) else 0.0


# --- Answers -----------------------------------------------------------------

static func moves(sim: Sim) -> Array:
	return sim.content["rivals"]["moves"].keys().filter(func(k: String) -> bool: return not sim.content["rivals"]["moves"][k].get("unfree", false) or not sim.is_democracy(sim.s["player"]))


static func why_not(sim: Sim, move: String) -> String:
	if not move in moves(sim):
		return "The courts would not allow it."
	return "Tried recently. Give it time." if int(sim.s["cool"].get("rival:" + move, -1)) > int(sim.s["month"]) else ""


static func chance(sim: Sim, move: String) -> float:
	var m: Dictionary = sim.content["rivals"]["moves"][move]
	if not m.has("chance"): return 1.0
	return clampf(float(m["chance"]) + (float(sim.me()["approval"]) - float(me(sim)["standing"])) * float(m.get("edge", 0.0)), 0.1, 0.9)


static func resolve(sim: Sim, move: String) -> void:
	var m: Dictionary = sim.content["rivals"]["moves"][move]
	sim.s["cool"]["rival:" + move] = int(sim.s["month"]) + int(m["cooldown"])
	var good := sim.rng.randf() < chance(sim, move)
	var part: Dictionary = m if good else m["else"]
	sim._outcome(m["title"], SimText.fill(sim, part["result"], {}), "done" if good else "failed")
	SimEffects.apply(sim, part["effects"], sim.s["player"], {}, m["title"])
