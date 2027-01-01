class_name Advisor
extends RefCounted
## Answers questions by thinking them through: it finds out what is asked (the network and a few rules), turns it into figures, limits and
## decisions, tries them out in a copy of the country model (SimReason), looks up what was decided and said before (SimMemory), and explains
## the result. Nothing leaves this computer, nothing draws on the dice, and every number in an answer comes from the running game.
##
## An answer is {title, text, lines, facts, choices, all, go, topic}: `lines` is the reasoning, `choices` the decisions it arrives at,
## `topic` what published figures could be set beside it if the player has online mode on (Sources).

const ORDER := ["order", "none"]
## Words for a figure. The first match in the text is the one that is meant.
const FIGURES := {
	"inflation": ["inflation", "prices", "price", "expensive", "cost", "living"], "unemployment": ["unemployment", "unemployed", "jobless", "joblessness", "jobs", "work", "employment"],
	"debt": ["debt", "debts", "owe", "borrowing"], "balance": ["deficit", "budget", "balance", "surplus", "finances", "money"],
	"approval": ["approval", "popular", "popularity", "unpopular", "ratings", "polls", "voters", "votes", "support", "election", "reelected", "vote"],
	"stability": ["stability", "unrest", "order", "riots", "calm", "streets", "stable", "coup", "protests", "crime"], "integrity": ["corruption", "integrity", "corrupt", "bribery"],
	"freedom": ["freedom", "rights", "liberties"], "growth": ["growth", "economy", "gdp", "recession", "grow", "income"]}
## What stands before a figure that must not suffer.
const KEEPS := ["without", "but not", "but keep", "while keeping", "at the cost of", "protects", "protecting", "leaves", "not hurt", "without hurting", "without harming", "and keep", "sparing", "spares", "not touching", "without touching"]
const FRAMES := ["what would happen if", "what happens if", "what will happen if", "what would happen to", "what happens to", "how would people react if", "how would voters react if", "what if", "suppose that", "suppose", "imagine", "simulate this", "simulate", "what would it mean to", "what would it do if", "if we", "if i",
	"should the government", "should the state", "should we", "should i", "should our country", "is it a good idea to", "is it wise to", "is it smart to", "is it time to", "is now the right time to", "is it worth it to", "is it better to", "would it be better to", "would it be wise to", "would it be smart to", "would it be foolish to", "would it be a mistake to", "is it a mistake to", "is it dangerous to", "can we afford to", "can we afford", "can the budget carry", "could we afford", "do you think we should", "do you think i should", "would you", "do we", "do i", "can we", "can i", "what would", "would", "what is better for", "compare", "choose between", "is it right to", "does it make sense to"]
const ING := {"cutting": "cut", "raising": "raise", "lowering": "lower", "building": "build", "banning": "ban", "doubled": "double", "raised": "raise", "lowered": "lower", "banned": "ban", "spent": "spend", "rises": "raise", "falls": "lower", "up": "raise", "cuts": "cut", "increases": "increase", "left": "keep", "introduced": "introduce", "abolished": "abolish", "increased": "increase", "reduced": "reduce", "legalised": "legalise", "hiring": "hire", "ending": "end", "privatising": "privatise", "selling": "sell", "stopping": "stop", "investing": "invest"}
const VERBS := ["cut", "raise", "lower", "build", "ban", "double", "spend", "increase", "reduce", "introduce", "abolish", "legalise", "hire", "end", "privatise", "sell", "stop", "invest", "keep", "borrow", "open", "close", "start", "scrap", "join", "leave", "sign", "send", "fund", "pay", "give", "make", "tighten", "loosen", "expand", "fight", "create", "nationalise", "allow", "recruit", "promise", "impose", "lift", "postpone", "protect", "support", "help", "tax", "subsidise", "declare", "visit", "attack", "offer", "reform", "strengthen", "weaken", "limit", "restrict", "free", "print", "improve", "halve", "slash", "freeze"]
const MONTHS_IN := {"year": 12, "years": 12, "month": 1, "months": 1}


# --- What is asked -----------------------------------------------------------

static func _has(t: String, list: Array) -> bool:
	return list.any(func(w: String) -> bool: return (" " + t + " ").contains(" " + w + " "))


## Order, none, or one of the kinds of question in tools/ai/asks.txt. Clear signs decide first, the network the rest.
static func kind(text: String, words: PackedStringArray) -> String:
	if words.is_empty(): return "none"
	var t := " ".join(Reader.words_of(text))
	var mark := text.strip_edges().ends_with("?")
	var guess: Array = Reader.kinds(words)
	var first := words[0]
	var asks := mark or first in Answers.ASKS or first in ["suppose", "imagine", "compare", "should", "would", "could", "can", "forecast", "predict", "what", "remind", "give", "find", "look", "check", "any", "advise", "recommend", "simulate"] or _has(t, ["i need", "i want to know", "help me", "what then", "tell me"])
	if words.size() > 1 and first in ["do", "never"] and (words[1] == "not" or words[1] == "never") and not mark: return "order"
	if not asks and not (guess[0][1] in ["real", "how", "whatif"] and float(guess[0][0]) > 0.9): return "none" if guess[0][1] == "none" and float(guess[0][0]) > 0.5 and words.size() <= 4 else "order"
	if not mark and first in ["do", "have", "give", "find", "show", "can", "check"] and words.size() > 1 and words[1] in ["not", "a", "more", "the", "every", "all", "everyone", "them", "free"] and guess[0][1] in ORDER: return "order"
	if not mark and ("please" in words or _has(t, ["opposite", "undo", "reverse"]) or (first == "do" and words.size() > 1 and not words[1] in ["we", "i", "you", "they", "people", "voters", "the"])): return "order"
	if words.size() > 1 and words[1] == "we" and words.size() > 2 and words[2] == "please": return "order"
	if (not mark or first in ["i", "we"]) and _has(t, ["i want", "i need", "we need", "we want"]) and _figure_in(words) != "" and (_keeps(t) or RegEx.create_from_string("\\d").search(t) != null): return "how"
	if mark and _has(t, ["really"]) and first in ["what", "how", "is"] and Sources.topic_in(t, Reader.words_of(t)) != "": return "real"
	if _has(t, ["in reality", "real world", "world bank", "in real life", "published", "statistics", "online", "internet", "official figures", "real countries", "actual countries"]) or (mark and _has(t, ["the real", "the actual", "really"]) and _figure_in(words) != ""): return "real"
	if _has(t, ["did i", "did we", "have i", "have we", "did you", "was your", "remind me", "last time", "my decisions", "our decisions", "paid off", "has it worked", "did that", "did the", "has anything", "did our", "did my", "when did", "had we", "my reforms", "has my government"]) and not first in ["why", "how"] or t.begins_with("did ") or t.begins_with("has it") or (first == "what" and words[1] == "did"): return "memory"
	if _has(t, ["do nothing", "change nothing", "heading", "a year from now", "in the future", "forecast", "predict", "my chances", "be reelected", "lie ahead", "lies ahead", "going to", "about to", "carry on like", "go on like", "keep going like", "carry on as", "a chance at", "a chance of", "any chance", "becomes of"]) or (first == "will" and not _has(t, ["if we", "if i"])): return "ahead"
	if _has(t, ["what if", "what happens if", "would happen", "suppose", "imagine", "simulate", "if we", "if i", "what would a", "what happens to"]) or (first == "how" and words.size() > 1 and words[1] == "would"): return "whatif"
	if first == "how" and _keeps(t) and _figure_in(words) != "": return "how"
	if _has(t, ["or", "versus", "compare", "instead of"]) and (mark or first in ["compare", "should"]): return "compare"
	if first in ["why"] or (first == "what" and words.size() > 2 and (words[1] in ["sent", "brought", "led", "pulled", "drove", "drives", "hurt", "hurts", "raised", "lowered", "broke", "keeps", "makes", "caused"] or (words[1] == "is" and words[2].ends_with("ing") and not words[2] in ["happening", "going", "coming", "missing", "king"]))) or _has(t, ["how come", "what caused", "what causes", "what is causing", "causing", "what is behind", "behind the", "what made", "reason for", "reasons for", "what has pushed", "what pushed", "explain why", "explain the", "what drives", "to blame", "went wrong"]): return "why"
	if _has(t, ["recommend", "advice", "advise", "suggestion", "suggestions", "suggest", "priority", "priorities", "most urgent", "most pressing", "in my place", "the one thing", "one thing i", "you would do", "would you do", "would you start", "should i start", "do i start", "where do i begin", "where should i start", "what should i do", "what should we do", "what now", "what do i do", "should i do", "should we do", "recommendation"]) and _figure_in(words) == "": return "advice"
	if _has(t, ["how do i", "how do we", "how can i", "how can we", "how could i", "how could we", "how should we", "how should i", "how to", "way to", "ways to", "way of", "a plan", "i need", "help me", "what can i do", "what can we do", "what would help", "i want"]): return "how"
	if (first in ["should", "would", "can", "could", "do"] or _has(t, ["is it", "is now", "is this", "is that"])) and not orders_in(text, true).is_empty() and not guess[0][1] in ["state", "ahead"]: return "judge"
	if guess[0][1] == "order": return "state" if mark or first in ["what", "who", "when", "where", "which", "how", "list"] else "order"
	return guess[0][1]


static func _keeps(t: String) -> bool:
	return KEEPS.any(func(k: String) -> bool: return (" " + t + " ").contains(" " + k + " "))


static func _figure_in(words: PackedStringArray) -> String:
	for w in words:
		for m: String in FIGURES:
			if w in FIGURES[m]: return m
	return ""


## Every figure named, in the order of the text.
static func figures_in(words: PackedStringArray) -> Array:
	var out := []
	for w in words:
		for m: String in FIGURES:
			if w in FIGURES[m] and not m in out: out.append(m)
	return out


## The parts of a question that speak of decisions, without the question around them.
static func orders_in(text: String, only_count := false) -> Array:
	var t := " ".join(Reader.words_of(text)) if not "," in text else " ".join(Array(text.to_lower().split(",")).map(func(p: String) -> String: return " ".join(Reader.words_of(p)) + " ,")).trim_suffix(",").strip_edges()
	var at := -1
	var width := 0
	for f: String in FRAMES:
		var i := (" " + t + " ").find(" " + f + " ")
		if i >= 0 and (at < 0 or i < at or (i == at and f.length() > width)):
			at = i
			width = f.length()
	if at >= 0: t = t.substr(at + width).strip_edges()
	for tail: String in [" right now", " what then", " what happens", " now", " for the country", " for growth", " for jobs", " for the economy"]: t = t.trim_suffix(tail)
	for head: String in ["that ", "it if we ", "if we ", "if i ", "we ", "i ", "to ", "the state ", "the government ", "take ", "growth ", "jobs "]: t = t.trim_prefix(head)
	var parts := [t]
	for cut: String in [" , or ", " or to ", " or ", " versus ", " instead of ", " rather than ", " while ", " , ", " and then ", " and "]:
		var next := []
		for p: String in parts: next.append_array(Array(p.split(cut, false)))
		parts = next
	parts = parts.map(func(p: String) -> String: return " ".join(Array(p.strip_edges().split(" ", false)).map(func(w: String) -> String: return ING.get(w, w)))).filter(func(p: String) -> bool: return p.length() > 2 and not p in ["i", "we", "it", "what", "them", "not"])
	for i in range(1, parts.size()):   # "raise VAT or income tax": the verb holds for both
		var lead: String = (parts[i - 1] as String).get_slice(" ", 0)
		if lead in VERBS and not (parts[i] as String).get_slice(" ", 0) in VERBS: parts[i] = "%s %s" % [lead, parts[i]]
	return parts if only_count else parts.slice(0, 3)


## The decisions a question speaks of, as readings.
static func decisions_in(app: Variant, text: String) -> Array:
	var out := []
	for part: String in orders_in(text):
		var r := Reader.order(app, part)
		if not r.is_empty() and r.has("p") and not out.any(func(x: Dictionary) -> bool: return x["title"] == r["title"]): out.append(r)
	return out


## What is wanted, and within what: {aims, keep, avoid, limits, months}.
static func wishes(app: Variant, text: String, words: PackedStringArray) -> Dictionary:
	var g: Sim = app.sim
	var t := " ".join(Reader.words_of(text))
	var at := -1
	for k: String in KEEPS:
		var i := (" " + t + " ").find(" " + k + " ")
		if i >= 0 and (at < 0 or i < at): at = i
	var head := Reader.words_of(t if at < 0 else t.left(at))
	var tail := Reader.words_of("" if at < 0 else t.substr(at))
	var out := {"aims": {}, "keep": [], "avoid": [], "limits": {}, "months": SimReason.MONTHS}
	for m: String in figures_in(head):
		if out["aims"].is_empty() or (m != "approval" and m != "balance" and (out["aims"] as Dictionary).size() < 2): out["aims"][m] = 1.0
	if out["aims"].size() > 1 and out["aims"].has("approval") and _has(t, ["before the election", "before the vote", "before we vote"]): out["aims"].erase("approval")
	for m: String in figures_in(tail):
		if not out["aims"].has(m): out["keep"].append(m)
	if _has(" ".join(tail), ["tax", "taxes", "taxation"]): out["avoid"].append("taxes")
	if _has(" ".join(tail), ["cuts", "cutting", "cut", "austerity"]): out["avoid"].append("cuts")
	if _has(" ".join(tail), ["borrowing", "debt", "loans", "money", "cost", "deficit"]) and not out["aims"].has("balance"):
		if not "balance" in out["keep"]: out["keep"].append("balance")
		out["keep"].erase("debt")
	for pair: Array in [["health", ["hospitals", "health", "healthcare"]], ["schools", ["schools", "education", "teachers"]], ["defence", ["army", "defence", "military", "soldiers"]], ["pensions", ["pensions", "pensioners"]], ["interest", ["rates", "interest"]], ["liberties", ["press", "media"]]]:
		if Array(tail).any(func(w: String) -> bool: return w in pair[1]):
			out["avoid"].erase("cuts")   # "without cutting schools" spares the schools and nothing else
			out["avoid"].append_array([pair[0]] + ({"interest": ["tighten_money"], "liberties": ["media_control"]}.get(pair[0], []) as Array))
	# "below 5 percent", "above 50"
	var limit := RegEx.create_from_string("(below|under|above|over|to|least)\\s+(\\d+(?:\\.\\d+)?)").search(text.to_lower())
	if limit != null and not out["aims"].is_empty():
		var m: String = out["aims"].keys()[0]
		if limit.get_string(1) != "to" or _has(t, ["percent"]) or "%" in text: 
			var deficit: bool = m == "balance" and _has(t, ["deficit"])
			out["limits"][m] = ["<" if (limit.get_string(1) in ["below", "under"]) != deficit else ">", float(limit.get_string(2)) * (-1.0 if deficit else 1.0)]
	var span := RegEx.create_from_string("(?:in|within|next)\\s+(a|one|two|three|six|\\d+)?\\s*(years|year|months|month)").search(text.to_lower())
	if span != null: out["months"] = clampi({"": 1, "a": 1, "one": 1, "two": 2, "three": 3, "six": 6}.get(span.get_string(1), int(span.get_string(1))) * int(MONTHS_IN[span.get_string(2)]), 3, 36)
	elif _has(t, ["election", "vote"]) and g.votes(g.s["player"]): out["months"] = clampi(g.months_to_election(g.s["player"]), 3, 24)
	return out


# --- Words for results ----------------------------------------------------------

static func _name(m: String) -> String:
	return (Fmt.NAMES[m] as String).left(1).to_lower() + (Fmt.NAMES[m] as String).substr(1)


static func _and(list: Array) -> String:
	return "" if list.is_empty() else (String(list[0]) if list.size() == 1 else "%s and %s" % [", ".join(list.slice(0, -1)), list[-1]])


## "inflation falls by 1.4 points"
static func _moves(m: String, v: float) -> String:
	return "%s %s by %s" % [_name(m), "rises" if v > 0.0 else "falls", Fmt.num(absf(v)) + (" point" if Fmt.num(absf(v)) == "1.0" else " points")]


## "1.4 points lower inflation", for lists of gains and costs
static func _listed(rows: Array, most := 3) -> String:
	return _and(rows.slice(0, most).map(func(r: Array) -> String: return _moves(r[0], float(r[1]))))


static func _after(months: int) -> String:
	return "within %d months" % months if months != 12 else "within a year"


static func _clean(t: String) -> String:
	return t.left(1).to_upper() + t.substr(1)


# --- Answers ------------------------------------------------------------------

## The answer to a question, or {} if it is not one this knows how to answer.
static func answer(app: Variant, text: String, what: String, words: PackedStringArray, other: String) -> Dictionary:
	var out := {}
	_g = app.sim
	match what:
		"how": out = _how(app, text, words, other)
		"whatif", "judge": out = _judge(app, text, what, other)
		"compare": out = _compare(app, text, words)
		"why": out = _why(app, words, other)
		"ahead": out = _ahead(app, words, other)
		"memory": out = _memory(app, text, words)
		"advice": out = _advice(app)
		"real": out = _real(app, text, words, other)
	if out.is_empty(): out = _circumstance(app, text, other)
	if out.is_empty():
		out = Answers.to(app, words, other)
		if not out.is_empty() and not out.has("about"): out["about"] = {"kind": "state", "m": _figure_in(words)}
	if out.is_empty(): return {}
	out["lines"] = out.get("lines", [])
	out["facts"] = out.get("facts", [])
	if out.has("about"): app.sim.s["talk"] = out["about"]
	return out


static var _g: Sim     ## the game the answer is about


## Something about life in a country that is none of the nine figures: where it stands now, and where the game began.
static func _circumstance(app: Variant, text: String, other: String) -> Dictionary:
	var g: Sim = app.sim
	var t := " ".join(Reader.words_of(text))
	var k := ""
	var size := 0
	for id: String in g.content["needs"]["life"]:
		for w: String in g.content["needs"]["life"][id].get("words", []):
			if w.length() > size and (" " + t + " ").contains(" " + w + " "):
				k = id
				size = w.length()
	if k == "": return {}
	var id: String = other if other != "" else g.s["player"]
	var head: Array = g.content["circumstances"]["list"][k]
	var v: Variant = SimLife.value(g, k, id)
	var was: Variant = SimLife.published(g, id, k)
	var out := {"title": "%s in %s" % [head[0], g.country_name(id)], "text": "", "lines": [], "facts": [], "topic": Sources.topic_in(t, Reader.words_of(t)), "country": id, "life": k, "about": {"kind": "state", "m": ""}}
	if v == null:
		out["text"] = "No source the game uses publishes this for %s. The game does not guess it." % g.country_name(id)
		return out
	out["facts"].append(["In your game now", SimLife.text(g, k, float(v))])
	if was != null: out["facts"].append(["Published for %d" % int(was[1]), SimLife.text(g, k, float(was[0]))])
	out["lines"].append("%s. In your game it changes with what you decide and how the country fares." % head[2] if id == g.s["player"] else "%s." % head[2])
	return out


# How: a search for the best plan.

static func _how(app: Variant, text: String, words: PackedStringArray, other: String) -> Dictionary:
	if other != "" and figures_in(words).is_empty(): return _friends(app, other)
	var w := wishes(app, text, words)
	var about := SimNeeds.named(app.sim, _head(text))
	if about != "": return _against(app, about, w)
	if (w["aims"] as Dictionary).is_empty(): return {}
	return plan(app, w)


## The question without its conditions.
static func _head(text: String) -> String:
	var t := " ".join(Reader.words_of(text))
	var at := t.length()
	for k: String in KEEPS:
		var i := (" " + t + " ").find(" " + k + " ")
		if i >= 0: at = mini(at, i)
	return t.left(at)


## A problem that is none of the nine figures: how large it is here, and what could be done about it.
static func _against(app: Variant, about: String, w: Dictionary) -> Dictionary:
	var g: Sim = app.sim
	var now := SimNeeds.survey(g)
	var r := SimReason.new(g, int(w["months"]))
	var out := {"title": _clean(SimNeeds.problem(g, about)["name"]), "lines": [], "facts": [], "choices": [], "topic": Sources.topic_in(" ".join((SimNeeds.problem(g, about)["words"] as Array).slice(0, 1)), PackedStringArray((SimNeeds.problem(g, about)["words"] as Array).slice(0, 1))), "about": {"kind": "how", "w": w, "problem": about}}
	out["text"] = standing(g, about, now)
	var found := r.plan(g, SimReason.weights(g), w["keep"], {}, w["avoid"], 2, [about])
	var steps: Array = found["steps"]
	if steps.is_empty():
		for x: Dictionary in SimCouncil.fitting(g, {about: true}):
			if SimNeeds.answers(g, x["p"], [about]) and not SimReason._barred(x, w["avoid"]) and g.why_not(x["p"]) == "": steps.append(x.merged({"worth": float(r.judge(g, [x])["score"])}))
		steps.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["worth"] > b["worth"])
		steps = steps.slice(0, 2)
		if not steps.is_empty(): out["lines"].append("What answers it costs more elsewhere than it brings there. That can still be right if this matters to you.")
		for x: Dictionary in steps:
			var j := r.judge(g, [x])
			x["because"] = "The price: %s." % _listed(j["bad"], 2) if not (j["bad"] as Array).is_empty() else ""
	else:
		for x: Dictionary in steps: _because(x, {"aims": {}}, x["part"])
		var costs := _rows(found["total"], false)
		if not costs.is_empty(): out["lines"].append("The price: %s." % _listed(costs, 2))
		out["all"] = steps.size() > 1
	if steps.is_empty(): out["lines"].append("Nothing that answers it is open to you this month." if g.decisions_left() > 0 else "All three decisions of this month are taken.")
	for s: Array in SimNeeds.problem(g, about)["when"]:
		if not g.content["needs"]["life"].has(s[0]) or SimLife.value(g, s[0]) == null: continue
		var then := SimLife.outlook(g, s[0], steps.map(func(x: Dictionary) -> Dictionary: return x["p"]))
		out["facts"].append([g.content["circumstances"]["list"][s[0]][0], "%s now" % SimLife.text(g, s[0], float(SimLife.value(g, s[0]))) + (", %s in five years with %s, %s without" % [SimLife.text(g, s[0], then[1]), "this" if steps.size() == 1 else "these", SimLife.text(g, s[0], then[0])] if absf(then[1] - then[0]) >= 0.05 else "")])
	out["choices"] = steps
	out["about"]["items"] = steps.map(func(x: Dictionary) -> Dictionary: return {"p": x["p"], "title": x["title"], "because": x.get("because", "")})
	return out


## How large a problem is in this country, in one or two sentences. What nobody publishes is called unknown, not small.
static func standing(g: Sim, id: String, now: Dictionary) -> String:
	var bad := float(now[id][0])
	if bad < 0.0: return "No official source the game uses publishes how things stand here. That does not mean there is no problem, only that nobody can say how large it is."
	return "%s here. %s." % ["This is no large problem" if bad < SimNeeds.SEEN else ("This is a problem" if bad < SimNeeds.SORE else "This is a serious problem"), SimNeeds.evidence(g, id, now)]


static func _proof(g: Sim, id: String, now: Dictionary) -> String:
	return _lower(SimNeeds.evidence(g, id, now)).replace(": ", ", ")


## What a decision has to do with this country: the problem it answers and how large that is, or that there is none to answer.
static func _fitting(g: Sim, list: Array, now: Dictionary) -> Array:
	var out := []
	for x: Dictionary in list:
		var fit := SimNeeds.fit(g, x["p"], now)
		x["fit"] = fit
		var who := "It" if list.size() == 1 else "“%s”" % x["title"]
		if fit["why"] != "":
			if fit["state"] == "yes": out.append("%s answers a problem your country has: %s (%s)." % [who, SimNeeds.problem(g, fit["why"])["name"], _proof(g, fit["why"], now)])
			else:
				var small := (SimNeeds.spec(g, x["p"]["kind"], x["p"]["id"], SimNeeds.way_of(x["p"]))["for"] as Array).filter(func(id: String) -> bool: return float(now[id][0]) >= 0.0)
				if not small.is_empty(): out.append("%s is meant against %s. %s a large problem here (%s)." % [who, _and(small.map(func(id: String) -> String: return SimNeeds.problem(g, id)["name"])), "That is not" if small.size() == 1 else ("Neither is" if small.size() == 2 else "None of them is"), "; ".join(small.map(func(id: String) -> String: return _proof(g, id, now))).replace("; ", ", and ")])
				for id: String in SimNeeds.spec(g, x["p"]["kind"], x["p"]["id"], SimNeeds.way_of(x["p"]))["for"]:
					if float(now[id][0]) < 0.0: out.append("%s is meant against %s. No source the game uses publishes how large that problem is here, so whether it is needed is for you to judge." % [who, SimNeeds.problem(g, id)["name"]])
		if fit["sore"] != "": out.append("%s would make a problem worse that your country already has: %s (%s)." % [who, SimNeeds.problem(g, fit["sore"])["name"], _proof(g, fit["sore"], now)])
	return out


## Meant for one thing only, or too grave to take for anything less.
static func _narrow(g: Sim, p: Dictionary) -> bool:
	var s := SimNeeds.spec(g, p["kind"], p["id"], SimNeeds.way_of(p))
	return s.get("only", false) or s.get("grave", false)


## Another decision for the same purpose that brings more for its price, as [choice, purpose, judgement], or []. Only what is meant for the same
## problem counts: that something else also lifts a figure does not make it an answer to the question.
static func _instead(g: Sim, r: SimReason, list: Array, score: float) -> Array:
	var same := []
	for x: Dictionary in list: same.append_array(SimNeeds.spec(g, x["p"]["kind"], x["p"]["id"], SimNeeds.way_of(x["p"])).get("for", []))
	if same.is_empty() or g.decisions_left() <= 0: return []
	var want := {}
	for id: String in same: want[id] = true
	var best := []
	var top := score + 0.15
	for x: Dictionary in SimCouncil.fitting(g, want):
		if x["p"]["kind"] == "project" or not SimNeeds.answers(g, x["p"], same) or list.any(func(y: Dictionary) -> bool: return y["p"]["id"] == x["p"]["id"] or SimOwn.SAME.get(y["p"]["id"], "") == x["p"]["id"]) or g.why_not(x["p"]) != "": continue
		var j := r.judge(g, [x])
		var v := float(j["score"]) * float(x["chance"]) + 0.2 * (float(x["fit"]["f"]) - 0.5)
		if v > top and not (j["good"] as Array).is_empty():
			top = v
			best = [x, same.filter(func(id: String) -> bool: return SimNeeds.answers(g, x["p"], [id]))[0], j]
	return best


static func plan(app: Variant, w: Dictionary) -> Dictionary:
	var g: Sim = app.sim
	var months := int(w["months"])
	var r := SimReason.new(g, months)
	var found := r.plan(g, w["aims"], w["keep"], w["limits"], w["avoid"])
	var aim: String = (w["aims"] as Dictionary).keys()[0]
	var aims := _and((w["aims"] as Dictionary).keys().map(func(m: String) -> String: return _name(m)))
	var base: Dictionary = found["base"]
	var total: Dictionary = found["total"]
	var steps: Array = found["steps"]
	var out := {"title": "A plan for %s" % aims, "lines": [], "facts": [], "choices": [], "topic": aim, "about": {"kind": "how", "w": w}}
	var bounds := PackedStringArray()
	if not (w["keep"] as Array).is_empty(): bounds.append("without harm to %s" % _and((w["keep"] as Array).map(func(m: String) -> String: return _name(m))))
	if "taxes" in w["avoid"]: bounds.append("without higher taxes")
	if "cuts" in w["avoid"]: bounds.append("without cuts")
	if steps.is_empty():
		out["text"] = "Nothing you could decide this month would improve %s%s in a way worth its price." % [aims, " " + " and ".join(bounds) if not bounds.is_empty() else ""]
		if g.decisions_left() <= 0: out["text"] = "All three decisions of this month are taken. Withdraw one, or ask again next month."
		elif not bounds.is_empty():   # say what the condition costs
			var free := r.plan(g, w["aims"], [], w["limits"], [], 1)
			if not (free["steps"] as Array).is_empty():
				var x: Dictionary = free["steps"][0]
				out["lines"].append("Without that condition, “%s” would help most: %s." % [x["title"], _listed(_rows(x["part"], true))])
				out["choices"] = [_because(x, w, x["part"])]
		if (out["choices"] as Array).is_empty() and g.decisions_left() > 0:
			out["choices"] = (found["near"] as Array).map(func(x: Dictionary) -> Dictionary: return _because(x, w, x["part"]))
			for x: Dictionary in out["choices"]:
				var costs := _rows(x["part"], false)
				if not costs.is_empty(): x["because"] += " The price: %s." % _listed(costs, 1)
			if not (out["choices"] as Array).is_empty(): out["lines"].append("What comes closest is below. By this reckoning it costs about as much elsewhere as it brings here, so it is a question of what matters more to you.")
		out["about"]["items"] = (out["choices"] as Array).map(func(x: Dictionary) -> Dictionary: return {"p": x["p"], "title": x["title"], "because": x["because"]})
		out["facts"] = _expect(base, total, w)
		return out
	out["text"] = "%s %s%s. Together %s %s, compared with doing nothing." % [{1: "One decision serves you best", 2: "Two decisions serve you best", 3: "Three decisions serve you best"}[steps.size()], _after(months), ", " + " and ".join(bounds) if not bounds.is_empty() else "", "it means" if steps.size() == 1 else "they mean", _listed(_gains(total, w["aims"]))]
	out["facts"] = _expect(base, total, w)
	for m: String in w["limits"]:
		var end := float(base[m][1]) + float(total[m][0])
		var goal := float(w["limits"][m][1])
		var met := end < goal if w["limits"][m][0] == "<" else end > goal
		out["lines"].append("The target of %s would be %s: %s is expected." % [Fmt.metric(m, goal), "reached" if met else "missed this way", Fmt.metric(m, end)])
	var costs := _rows(total, false).filter(func(x: Array) -> bool: return not w["aims"].has(x[0]))
	if not costs.is_empty(): out["lines"].append("The price: %s." % _listed(costs, 2))
	for x: Dictionary in steps: out["choices"].append(_because(x, w, x["part"]))
	out["all"] = steps.size() > 1
	out["about"]["items"] = steps.map(func(x: Dictionary) -> Dictionary: return {"p": x["p"], "title": x["title"], "because": x["because"]})
	return out


static func _gains(total: Dictionary, aims: Dictionary) -> Array:
	return aims.keys().map(func(m: String) -> Array: return [m, float(total[m][0])])


## Changes as [[figure, amount, weight], ...]: the good ones or the bad ones, strongest first. Takes {figure: amount} or {figure: [end, mean]}.
static func _rows(changes: Dictionary, good: bool) -> Array:
	var out := []
	for m: String in SimReason.SHOWN:
		var v: float = changes[m][0] if changes[m] is Array else changes[m]
		var size := v * float(Sim.BETTER[m]) / float(SimReason.UNIT[m])
		if absf(size) >= 0.12 and (size > 0.0) == good and absf(v) >= 0.05: out.append([m, v, absf(size)])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[2] > b[2])
	return out


## Now, expected without a decision, and with the plan: for the aims, what had to be kept, and what moves most besides.
static func _expect(base: Dictionary, total: Dictionary, w: Dictionary) -> Array:
	var show: Array = (w["aims"] as Dictionary).keys() + w["keep"]
	for r: Array in _rows(total, false).slice(0, 1):
		if not r[0] in show: show.append(r[0])
	return show.map(func(m: String) -> Array: return [Fmt.NAMES[m], "%s now, %s if nothing is done, %s with the plan" % [Fmt.metric(m, base[m][0]), Fmt.metric(m, base[m][1]), Fmt.metric(m, float(base[m][1]) + float(total[m][0]))] if absf(float(total[m][0])) >= 0.05 else "%s now, %s expected either way" % [Fmt.metric(m, base[m][0]), Fmt.metric(m, base[m][1])]])


## Why a step belongs to the plan: for what it aims at, or for what it makes up.
static func _because(x: Dictionary, w: Dictionary, part: Dictionary) -> Dictionary:
	var for_aim := _rows(part, true).filter(func(r: Array) -> bool: return w["aims"].has(r[0]))
	var for_rest := _rows(part, true).filter(func(r: Array) -> bool: return not w["aims"].has(r[0]))
	var t := ""
	if not for_aim.is_empty(): t = "%s." % _clean(_listed(for_aim, 2))
	if (w["aims"] as Dictionary).is_empty(): t = "%s." % _clean(_listed(for_rest, 2)) if not for_rest.is_empty() else ""
	elif not for_rest.is_empty() and (for_aim.is_empty() or float(for_rest[0][2]) > 0.3): t += (" " if t != "" else "") + ("Makes up for the rest: %s." if for_aim.is_empty() else "Besides, %s.") % _listed(for_rest, 1)
	var fit: Dictionary = x.get("fit", {})
	if fit.get("state", "") == "yes" and _g != null and not (w["aims"] as Dictionary).is_empty() and not SimNeeds.problem(_g, fit["why"]).has("m"): t += "%sIt answers %s (%s)." % [" " if t != "" else "", SimNeeds.problem(_g, fit["why"])["name"], _proof(_g, fit["why"], SimNeeds.survey(_g))]
	x["because"] = t
	return x


# Judge: one decision, or several together, tried out.

static func _judge(app: Variant, text: String, what: String, other: String) -> Dictionary:
	var g: Sim = app.sim
	var list := decisions_in(app, text)
	if list.is_empty(): return {}
	for x: Dictionary in list: x["effects"] = SimMemory.effects_of(g, x["p"]) if x["p"]["kind"] != "statement" else x["effects"]
	var abroad: Array = list.filter(func(x: Dictionary) -> bool: return x["p"]["kind"] == "action")
	var built: Array = list.filter(func(x: Dictionary) -> bool: return x["p"]["kind"] == "project").map(func(x: Dictionary) -> int: return int(SimProjects.spec(g, x["p"]["id"])["months"]))
	var r := SimReason.new(g, SimReason.MONTHS if built.is_empty() else int(built.max()) + 24)   # what takes years to build is judged once it stands
	var j := r.judge(g, list)
	var title := _and(list.map(func(x: Dictionary) -> String: return x["title"]))
	var out := {"title": title, "lines": [], "facts": [], "choices": list, "topic": _topic_of(list[0]), "about": {"kind": "judge", "items": list.map(func(x: Dictionary) -> Dictionary: return {"p": x["p"], "title": x["title"]})}}
	var open := ""
	for x: Dictionary in list:
		if open == "": open = g.why_not(x["p"])
	if not abroad.is_empty() and list.size() == 1: return _abroad(app, abroad[0], out, open)
	if open != "":   # what cannot be done needs no weighing
		out["text"] = "Not possible now. " + open
		out["lines"] = _past(g, list)
		return out
	out["text"] = verdict(float(j["score"]), what)
	if not built.is_empty():
		out["text"] = out["text"].replace("In a year the", "Once it stands, the")
		out["lines"].append("It takes about %d months to build and costs money from the first. This looks %d months ahead." % [built.max(), r.months])
	var now := SimNeeds.survey(g)
	var fits := _fitting(g, list, now)
	if list.all(func(x: Dictionary) -> bool: return x["fit"]["out"] and (x["fit"]["sore"] != "" or _narrow(g, x["p"]))) and float(j["score"]) > -0.15:   # good figures do not make it an answer to anything
		out["text"] = "I would leave it. %s" % ("It would add to a problem that is already serious." if list[0]["fit"]["sore"] != "" and float(now[list[0]["fit"]["sore"]][0]) >= SimNeeds.SORE else "Nothing known about your country calls for it.")
	out["lines"].append_array(fits)
	if not (j["good"] as Array).is_empty(): out["lines"].append("For it: %s." % _listed(j["good"]))
	if not (j["bad"] as Array).is_empty(): out["lines"].append("Against it: %s." % _listed(j["bad"]))
	if (j["good"] as Array).is_empty() and (j["bad"] as Array).is_empty(): out["lines"].append("No figure would move enough for people to notice within a year.")
	out["lines"].append_array(_risks(g, list, j))
	out["lines"].append_array(_voices(g, list))
	out["lines"].append_array(_past(g, list))
	# Is there a better way to what it is for?
	var other_way := _instead(g, r, list, float(j["score"])) if float(j["score"]) < 0.6 else []
	if not other_way.is_empty():
		var x: Dictionary = other_way[0]
		var aim: String = SimNeeds.problem(g, other_way[1])["aim"]
		var gains := _listed(other_way[2]["good"], 2)
		out["lines"].append("If you want to %s, “%s” brings more for its price%s." % [aim, x["title"], ": " + gains if gains != "" else ""])
		x["because"] = "Another way to %s." % aim
		out["choices"] = list + [x]
	out["facts"] = (j["good"] + j["bad"]).map(func(x: Array) -> Array: return [Fmt.NAMES[x[0]], "%s without it, %s with it" % [Fmt.metric(x[0], j["base"][x[0]][1]), Fmt.metric(x[0], float(j["base"][x[0]][1]) + float(x[1]))]]).slice(0, 5)
	return out


static func verdict(score: float, what: String) -> String:
	if score > 0.6: return "Yes. In a year the country would be better off for it." if what == "judge" else "On balance it would help the country."
	if score > 0.15: return "Yes, though the gain is small." if what == "judge" else "It would help a little."
	if score > -0.15: return "It makes little difference either way. Decide it for other reasons." if what == "judge" else "On balance it would change little."
	if score > -0.6: return "Rather not. It costs a little more than it brings." if what == "judge" else "It would cost a little more than it brings."
	return "No. It would cost the country more than it brings." if what == "judge" else "On balance it would hurt the country."


static func _topic_of(x: Dictionary) -> String:
	return String(x["p"]["id"])


## What could go wrong: the legislature, the lenders, the vote, the streets.
static func _risks(g: Sim, list: Array, j: Dictionary) -> Array:
	var out := []
	for x: Dictionary in list:
		var c := SimReason.chance_of(g, x["p"])
		if c < 0.75 and x["p"]["kind"] != "project": out.append("The legislature would pass %s with a chance of %s." % ["it" if list.size() == 1 else "“%s”" % x["title"], Panels.odds(c)])
	var end := float(j["base"]["balance"][1]) + float(j["total"]["balance"][0])
	var limit := SimEconomy.lending_limit(g, g.s["player"])
	if float(j["total"]["balance"][0]) < -0.2 and end < limit + 2.0: out.append("The budget would come close to the point where lenders refuse: %s, with the limit at %s." % [Fmt.metric("balance", end), Fmt.metric("balance", limit)])
	var vote := g.months_to_election(g.s["player"])
	if vote <= 12 and absf(float(j["total"]["approval"][1])) >= 0.5: out.append("You face voters in %d months, so its effect on approval counts double." % vote)
	var order := float(j["base"]["stability"][1]) + float(j["total"]["stability"][0])
	if float(j["total"]["stability"][0]) < -0.5 and order < SimPolitics.breaking_point(g) + 6.0: out.append("Public order would come close to the point where governments fall.")
	return out


## Where the cabinet stands.
static func _voices(g: Sim, list: Array) -> Array:
	var effects := []
	for x: Dictionary in list: effects.append_array(x["effects"])
	var votes := SimCabinet.POSTS.map(func(p: String) -> Array: return [SimCabinet.worth(g, SimCabinet.at(g, p), effects), SimCabinet.at(g, p)["name"]])
	var pro := votes.filter(func(v: Array) -> bool: return v[0] > 0.8)
	var con := votes.filter(func(v: Array) -> bool: return v[0] < -0.8)
	if pro.is_empty() and con.is_empty(): return []
	if con.is_empty(): return ["No minister objects."]
	if pro.is_empty(): return ["No minister would fight for it, and %s would oppose it." % _and(con.map(func(v: Array) -> String: return v[1]).slice(0, 2))]
	pro.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	con.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return ["In the cabinet, %s is most in favour and %s most against." % [pro[0][1], con[0][1]]]


## What was learnt from the same decision before.
static func _past(g: Sim, list: Array) -> Array:
	var out := []
	for x: Dictionary in list:
		for d: Dictionary in SimMemory.before(g, x["p"]["kind"], x["p"]["id"]).slice(0, 1): out.append(tale(g, d))
	return out


## One past decision in a sentence: when, what, and what came of it.
static func tale(g: Sim, d: Dictionary) -> String:
	var when := g.date_text(int(d["at"]) - int(g.s["month"]))
	if not d["ok"]: return "In %s you tried “%s”. It failed." % [when, d["title"]]
	var good := _rows(_full(d["got"]), true)
	var bad := _rows(_full(d["got"]), false)
	if good.is_empty() and bad.is_empty(): return "In %s you decided “%s”. It has not moved any figure much yet." % [when, d["title"]]
	return "In %s you decided “%s”. So far it has changed %s." % [when, d["title"], _and((good.slice(0, 2) + bad.slice(0, 2)).map(func(r: Array) -> String: return "%s by %s" % [_name(r[0]), Fmt.signed(r[1])]))]


static func _full(got: Dictionary) -> Dictionary:
	var out := {}
	for m: String in SimReason.SHOWN: out[m] = float(got.get(m, 0.0))
	return out


## A step toward another country: whether it is accepted, what it does to the relation, and what that government remembers.
static func _abroad(app: Variant, x: Dictionary, out: Dictionary, open: String) -> Dictionary:
	var g: Sim = app.sim
	var id: String = x["p"]["target"]
	var them := g.country_name(id)
	var c := g.action_chance(x["p"]["id"], id)
	var a: Dictionary = g.content["actions"][x["p"]["id"]]
	out["text"] = "Not possible now. " + open if open != "" else ("%s would probably agree." % SimText.tidy(them) if a.has("accept") and c >= 0.6 else ("%s would probably refuse." % SimText.tidy(them) if a.has("accept") and c < 0.4 else ("It could go either way." if a.has("accept") else "It lies in your hand.")))
	if a.has("accept"): out["lines"].append("The chance stands at %s. Relations are %s (%d)." % [Panels.odds(c), g.relation_word(g.rel(g.s["player"], id)).to_lower(), roundi(g.rel(g.s["player"], id))])
	var rel := 0.0
	for e: Dictionary in a.get("effects", []): rel += float(e.get("rel", 0.0))
	if rel != 0.0: out["lines"].append("If it goes through, relations %s by about %d." % ["improve" if rel > 0.0 else "suffer", absi(roundi(rel))])
	if x["p"]["id"] in ["declare_war", "ultimatum"]: out["lines"].append("Their armed forces are %s times yours." % Fmt.num(g.military(id) / maxf(0.001, g.military(g.s["player"])), 1))
	var share := g.trade_share(g.s["player"], id)
	if x["p"]["id"] in ["sanctions", "declare_war"] and share > 1.0: out["lines"].append("%s%% of your trade is with them, and it would suffer." % Fmt.num(share))
	out["lines"].append_array(_ties(g, id))
	out["topic"] = ""
	return out


static func _ties(g: Sim, id: String) -> Array:
	var ties: Array = SimMemory.mind(g)["ties"].get(id, [])
	if ties.is_empty(): return []
	var t: Array = ties.reduce(func(a: Array, b: Array) -> Array: return b if SimMemory._left(g, b) > SimMemory._left(g, a) else a)
	return ["They have not forgotten it: %s That %s." % [SimMemory.quote(g, t).left(1).to_lower() + SimMemory.quote(g, t).substr(1), "speaks for you" if float(t[3]) > 0.0 else "speaks against you"]]


static func _friends(app: Variant, other: String) -> Dictionary:
	var g: Sim = app.sim
	var list := []
	for id: String in ["visit", "trade_deal", "aid", "lift_sanctions", "defence_pact"]:
		var p := {"kind": "action", "id": id, "target": other, "label": g.fill(g.content["actions"][id]["title"], {"other": other})}
		if g.why_not(p) != "": continue
		var rel := 0.0
		for e: Dictionary in g.content["actions"][id]["effects"]: rel += float(e.get("rel", 0.0))
		var c := g.action_chance(id, other)
		list.append({"p": p, "title": p["label"], "effects": g.applause(g.content["actions"][id].get("effects", [])), "chance": c, "area": "world", "v": rel * c, "other": other, "because": "Relations improve by about %d, with a chance of %s." % [roundi(rel), Panels.odds(c)] if c < 1.0 else "Relations improve by about %d." % roundi(rel)})
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["v"] > b["v"])
	return Answers._country(g, other).merged({"title": "Better relations with %s" % g.country_name(other), "text": "Ordered by what each step brings, its chance included.", "lines": _ties(g, other), "choices": list.slice(0, 3), "about": {"kind": "state", "m": ""}}, true)


# Compare: each one tried out on its own.

static func _compare(app: Variant, text: String, words: PackedStringArray) -> Dictionary:
	var g: Sim = app.sim
	var list := decisions_in(app, text)
	if list.size() < 2: return _judge(app, text, "judge", "") if list.size() == 1 else {}
	list = list.slice(0, 2)
	var r := SimReason.new(g)
	var j := []
	for x: Dictionary in list:
		x["effects"] = SimMemory.effects_of(g, x["p"]) if x["p"]["kind"] != "statement" else x["effects"]
		j.append(r.judge(g, [x]))
	# The figure named in the question decides, if there is one. Otherwise what the country needs.
	var aim := ""
	var named := figures_in(words).filter(func(m: String) -> bool: return " for " in text.to_lower() or " against " in text.to_lower())
	if not named.is_empty(): aim = named[0]
	var score := j.map(func(x: Dictionary) -> float: return float(x["score"]) if aim == "" else float(x["total"][aim][0]) * float(Sim.BETTER[aim]) / float(SimReason.UNIT[aim]))
	var best := 0 if score[0] >= score[1] else 1
	var near := absf(score[0] - score[1]) < 0.15
	var out := {"title": "%s, or %s" % [list[0]["title"], _lower(list[1]["title"])], "lines": [], "facts": [], "choices": [list[best], list[1 - best]], "topic": _topic_of(list[best]), "about": {"kind": "judge", "items": [list[best], list[1 - best]].map(func(x: Dictionary) -> Dictionary: return {"p": x["p"], "title": x["title"]})}}
	out["text"] = ("There is little between them%s." % ("" if aim == "" else " where %s is concerned" % _name(aim))) if near else "“%s” serves %s better." % [list[best]["title"], "the country" if aim == "" else _name(aim)]
	for i: int in [best, 1 - best]:
		var good: Array = j[i]["good"]
		var bad: Array = j[i]["bad"]
		out["lines"].append("“%s”: %s." % [list[i]["title"], "no figure moves much" if good.is_empty() and bad.is_empty() else _listed(good, 2) + (", but " if not good.is_empty() and not bad.is_empty() else "") + _listed(bad, 2)])
	var moved := {}
	for x: Dictionary in j:
		for row: Array in x["good"] + x["bad"]: moved[row[0]] = maxf(float(moved.get(row[0], 0.0)), absf(row[2]))
	var show: Array = moved.keys()
	show.sort_custom(func(a: String, b: String) -> bool: return moved[a] > moved[b])
	for m: String in show.slice(0, 5): out["facts"].append([Fmt.NAMES[m], "%s with the first, %s with the second" % [Fmt.signed(j[0]["total"][m][0]), Fmt.signed(j[1]["total"][m][0])]])
	out["lines"].append_array(_past(g, list))
	return out


static func _lower(t: String) -> String:
	return t.left(1).to_lower() + t.substr(1)


# Why: the year's causes, followed back to what lies behind them.

## Some causes are themselves figures.
const BEHIND := {"Cost of living": "inflation", "High inflation": "inflation", "Jobs": "unemployment", "Economic growth": "growth", "Large deficit": "balance", "Loose budget": "balance", "Overheating economy": "growth", "Debt burden": "debt", "Instability": "stability", "Public mood": "approval", "Tax revenue from growth": "growth", "Costly borrowing": "balance", "Budget deficit": "balance"}


static func _why(app: Variant, words: PackedStringArray, other: String) -> Dictionary:
	var g: Sim = app.sim
	if other != "":
		return Answers._country(g, other).merged({"lines": _ties(g, other), "about": {"kind": "state", "m": ""}}, true)
	var m := _figure_in(words)
	if m == "" or not Fmt.NAMES.has(m): return {}
	var now := float(g.me()[m])
	var h: Array = g.s["history"]
	var out := {"title": Fmt.NAMES[m], "lines": [], "facts": [], "topic": m, "about": {"kind": "why", "m": m}, "go": ["See the history", "area", {"growth": "economy", "inflation": "economy", "balance": "economy", "debt": "economy", "unemployment": "society", "stability": "security"}.get(m, "politics")]}
	if h.size() < 2:
		out["text"] = "It stands at %s, as it did when you took office. Its causes appear after the first months." % Fmt.metric(m, now)
		out["choices"] = SimCouncil.toward(g, m, 2)
		return out
	var then := float(h[maxi(0, h.size() - 13)][m])
	var span := mini(12, h.size() - 1)
	var d := now - then
	out["text"] = "%s in the past %s, from %s to %s." % [_clean(_moves(m, d)).replace("rises", "rose").replace("falls", "fell") if absf(d) >= 0.05 else "%s has hardly moved" % Fmt.NAMES[m], "year" if span == 12 else "%d months" % span, Fmt.metric(m, then), Fmt.metric(m, now)]
	var all := SimMemory.causes(g, m)
	var pushed := all.filter(func(c: Array) -> bool: return signf(c[1]) == signf(d) and c[0] != "Return to normal")
	var held := all.filter(func(c: Array) -> bool: return signf(c[1]) != signf(d))
	if not pushed.is_empty(): out["lines"].append("What drove it most: %s." % _and(pushed.slice(0, 3).map(func(c: Array) -> String: return "%s (%s)" % [_cause(g, c[0]), Fmt.signed(c[1])])))
	if not held.is_empty(): out["lines"].append("What worked against it: %s." % _and(held.slice(0, 2).map(func(c: Array) -> String: return "%s (%s)" % [_cause(g, c[0]), Fmt.signed(c[1])])))
	# One step further back.
	for c: Array in pushed.slice(0, 2):
		var root: String = BEHIND.get(c[0], "")
		if root == "" or root == m: continue
		var deeper := SimMemory.causes(g, root).filter(func(x: Array) -> bool: return x[0] != "Return to normal" and x[0] != "Ordinary fluctuation")
		if deeper.is_empty(): continue
		out["lines"].append("Behind %s stands %s, at %s. Most of that comes from %s." % [_lower(c[0]), _name(root), Fmt.metric(root, g.me()[root]), _cause(g, deeper[0][0])])
		break
	var own := SimMemory.harm(g, m)
	if not own.is_empty(): out["lines"].append("The decision of yours that weighs most on it is “%s”, from %s." % [own["title"], g.date_text(int(own["at"]) - int(g.s["month"]))])
	out["facts"] = Figures.behind(g, m).slice(0, 2)
	out["choices"] = _helps(g, m)
	return out


## The two best ways to improve one figure, each with what it does.
static func _helps(g: Sim, m: String) -> Array:
	if g.decisions_left() <= 0: return []
	var w := {"aims": {m: 1.0}}
	var found := SimReason.new(g).plan(g, w["aims"], [], {}, [], 2)
	var steps: Array = found["steps"] if not (found["steps"] as Array).is_empty() else found["near"]
	return steps.map(func(x: Dictionary) -> Dictionary: return _because(x, w, x["part"]))


static func _cause(g: Sim, c: String) -> String:
	if c.begins_with("Left unanswered: "): return "leaving “%s” unanswered" % c.trim_prefix("Left unanswered: ")
	if c == "Return to normal": return "the pull back to its usual level"
	for d: Dictionary in SimMemory.mind(g)["deeds"]:
		if d["cause"] == c and d["ok"]: return "your decision “%s”" % c
	return _lower(c)


# Ahead: what the model expects if nothing new is decided.

static func _ahead(app: Variant, words: PackedStringArray, other: String) -> Dictionary:
	var g: Sim = app.sim
	var pid: String = g.s["player"]
	if other != "": return {}
	var vote := g.months_to_election(pid)
	var asked := figures_in(words)
	var of_vote := Array(words).any(func(w: String) -> bool: return w in ["election", "vote", "reelected", "win", "lose", "chances", "survive"])
	var months := clampi(vote, 3, 24) if of_vote and vote < 900 else 12
	var b := SimReason.new(g, months).baseline()
	if of_vote and g.votes(pid):
		var was := float(g.me()["approval"])
		g.me()["approval"] = b["approval"][1]   # the same rule as on polling day, with the approval expected then
		var then := SimPolitics.win_chance(g, pid)
		g.me()["approval"] = was
		var now := SimPolitics.win_chance(g, pid)
		return {"title": "The next election", "text": "%s as things stand." % ("You would probably win" if then >= 0.6 else ("It is open" if then >= 0.4 else "You would probably lose")), "lines": ["Approval is expected to go from %s to %s by then, if you decide nothing new." % [Fmt.metric("approval", b["approval"][0]), Fmt.metric("approval", b["approval"][1])], "%s stands at %d. %s" % [SimRival.me(g)["name"], roundi(float(SimRival.me(g)["standing"])), Answers.plan_text(g)]],
			"facts": [["Date", g.date_text(vote)], ["Chance today", Panels.odds(now)], ["Chance then", Panels.odds(then)]], "about": {"kind": "ahead", "m": "approval"}, "go": ["Open Politics", "area", "politics"]}
	var show: Array = asked if not asked.is_empty() else ["growth", "inflation", "unemployment", "balance", "approval", "stability"]
	var worst := ""
	var top := 0.15
	for m: String in SimReason.SHOWN:
		var v := (float(b[m][0]) - float(b[m][1])) * float(Sim.BETTER[m]) / float(SimReason.UNIT[m])
		if v > top:
			top = v
			worst = m
	var out := {"title": "The year ahead" if asked.is_empty() else "%s in a year" % Fmt.NAMES[asked[0]], "lines": [], "facts": show.map(func(m: String) -> Array: return [Fmt.NAMES[m], "%s now, %s expected" % [Fmt.metric(m, b[m][0]), Fmt.metric(m, b[m][1])]]), "topic": "" if asked.is_empty() else asked[0], "about": {"kind": "ahead", "m": "" if asked.is_empty() else asked[0]}, "go": ["Open Insights", "insights", ""]}
	if not asked.is_empty():
		var d := float(b[asked[0]][1]) - float(b[asked[0]][0])
		out["text"] = "%s if you decide nothing new." % (_clean(_moves(asked[0], d)) if absf(d) >= 0.05 else "%s is expected to stay where it is" % Fmt.NAMES[asked[0]])
	else: out["text"] = "Nothing is heading for trouble if you decide nothing new." if worst == "" else "What slips most, if you decide nothing new, is %s." % _name(worst)
	for w: Array in SimPolitics.warnings(g).slice(0, 2): out["lines"].append("%s. %s" % [w[0], w[1]])
	out["lines"].append("This is the most likely course. Insights shows how far chance can move it.")
	if not asked.is_empty(): out["choices"] = _helps(g, asked[0])
	elif worst != "": out["choices"] = _helps(g, worst)
	return out


# Memory: what was decided, and what came of it.

static func _memory(app: Variant, text: String, words: PackedStringArray) -> Dictionary:
	var g: Sim = app.sim
	var deeds: Array = SimMemory.mind(g)["deeds"]
	var out := {"title": "What you have decided", "text": "", "lines": [], "facts": [], "about": {"kind": "memory", "m": ""}}
	var said: Array = g.s.get("advised", [])
	if Array(words).any(func(w: String) -> bool: return w in ["advice", "advise", "recommend", "recommended", "told", "tell", "suggested"]):
		if said.is_empty(): return out.merged({"title": "Earlier advice", "text": "You have not asked for advice yet."}, true)
		return out.merged({"title": "Earlier advice", "text": "The last advice was given in %s." % g.date_text(int(said[-1][0]) - int(g.s["month"])), "lines": said.slice(-4).map(func(x: Array) -> String: return "%s, %s: %s." % [x[1], g.date_text(int(x[0]) - int(g.s["month"])), _and((x[2] as Array).map(func(t: String) -> String: return "“%s”" % t))])}, true)
	if deeds.is_empty():
		return out.merged({"text": "You have not decided anything yet. Once you have, this is where to ask what came of it."}, true)
	var m := _figure_in(words)
	var hits := []
	var about := Reader.order(app, " ".join(words).replace("did we", "").replace("did i", "").replace("have we", "").replace("have i", ""))
	if about.has("p") and float(about.get("sure", 0.0)) > 0.35: hits = SimMemory.before(g, "", about["p"]["id"])
	if hits.is_empty() and m == "":   # by meaning: which past decision the question is closest to
		var mine := Reader.meaning(text)
		var near := deeds.map(func(d: Dictionary) -> Array: return [Reader.alike(mine, Reader.meaning(d["title"])), d]).filter(func(x: Array) -> bool: return x[0] > 0.55)
		near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		hits = near.slice(0, 2).map(func(x: Array) -> Dictionary: return x[1])
	if not hits.is_empty():
		var d: Dictionary = hits[0]
		out["title"] = d["title"]
		out["text"] = worked(g, d)
		out["lines"] = hits.slice(0, 3).map(func(x: Dictionary) -> String: return tale(g, x))
		out["facts"] = _rows(_full(d["got"]), true).slice(0, 3).map(func(r: Array) -> Array: return [Fmt.NAMES[r[0]], "%s so far, %s expected in the end" % [Fmt.signed(r[1]), Fmt.signed(float(d["want"].get(r[0], 0.0)))]])
		return out
	if m != "":
		var own := deeds.filter(func(d: Dictionary) -> bool: return d["ok"] and absf(float(d["got"].get(m, 0.0))) >= 0.05)
		own.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return absf(a["got"][m]) > absf(b["got"][m]))
		out["title"] = "Your decisions and %s" % _name(m)
		out["text"] = "None of your decisions has moved it noticeably." if own.is_empty() else "These moved it most."
		out["facts"] = own.slice(0, 5).map(func(d: Dictionary) -> Array: return [d["title"], "%s since %s" % [Fmt.signed(d["got"][m]), g.date_text(int(d["at"]) - int(g.s["month"]))]])
		return out
	var late := deeds.slice(-6)
	late.reverse()
	out["text"] = "%d decisions so far. The latest first." % deeds.size()
	out["facts"] = late.map(func(d: Dictionary) -> Array: return [d["title"], "%s, %s" % [g.date_text(int(d["at"]) - int(g.s["month"])), "failed" if not d["ok"] else _short(d)]])
	return out


static func _short(d: Dictionary) -> String:
	var all := _rows(_full(d["got"]), true).slice(0, 1) + _rows(_full(d["got"]), false).slice(0, 1)
	return "in force" if all.is_empty() else _and(all.map(func(r: Array) -> String: return "%s %s" % [_name(r[0]), Fmt.signed(r[1])]))


## Whether a past decision did what was expected of it.
static func worked(g: Sim, d: Dictionary) -> String:
	if not d["ok"]: return "It failed and never came into force."
	var age := int(g.s["month"]) - int(d["at"])
	var hoped := ""
	var top := 0.0
	for m: String in d["want"]:
		var v := float(d["want"][m]) * float(Sim.BETTER.get(m, 1)) / float(SimReason.UNIT.get(m, 1.0))
		if SimReason.UNIT.has(m) and m != "milex" and v > top:
			top = v
			hoped = m
	if hoped == "": return "It was not meant to improve any figure you watch."
	var part := float(d["got"].get(hoped, 0.0)) / float(d["want"][hoped])
	if part >= 0.7: return "Yes, it worked. It was meant for %s, and brought %s." % [_name(hoped), Fmt.signed(d["got"][hoped])]
	if part >= 0.25: return "%s. It was meant for %s, and has brought %s of an expected %s." % ["It is working" if age < 12 else "It worked in part", _name(hoped), Fmt.signed(d["got"][hoped]), Fmt.signed(d["want"][hoped])]
	return "%s. It was meant for %s, and has brought %s so far." % ["It is too early to tell" if age < 9 else "Hardly", _name(hoped), Fmt.signed(d["got"].get(hoped, 0.0))]


# Advice: the whole situation weighed, and the best use of this month.

static func _advice(app: Variant) -> Dictionary:
	var g: Sim = app.sim
	var need := SimReason.weights(g)
	var r := SimReason.new(g)
	var found := r.plan(g, need, [], {}, [], g.decisions_left())
	var b: Dictionary = found["base"]
	var order := ["approval", "stability", "growth", "unemployment", "inflation", "balance", "debt"]
	order.sort_custom(func(x: String, y: String) -> bool: return float(need.get(x, 0.0)) * (1.0 if x != "approval" else 0.8) > float(need.get(y, 0.0)) * (1.0 if y != "approval" else 0.8))
	var out := {"title": "What to do this month", "lines": [], "facts": [], "choices": [], "topic": order[0], "about": {"kind": "how", "w": {"aims": need, "keep": [], "avoid": [], "limits": {}, "months": SimReason.MONTHS}}}
	out["text"] = "What matters most now is %s, then %s." % [_name(order[0]), _name(order[1])]
	for w: Array in SimPolitics.warnings(g).slice(0, 2): out["lines"].append("%s. %s" % [w[0], w[1]])
	for x: Dictionary in SimPolitics.open_goals(g).slice(0, 1): out["lines"].append("You promised “%s”: %s now, %s is the target." % [_lower(x["title"]), Fmt.metric(x["m"], g.me()[x["m"]]), Fmt.metric(x["m"], x["v"])])
	var now := SimNeeds.survey(g)
	var sore := SimNeeds.worst(now, 8).filter(func(x: Array) -> bool: return not SimNeeds.problem(g, x[0]).has("m")).slice(0, 2)
	if not sore.is_empty(): out["lines"].append("Beyond the figures, %s stand%s out: %s." % [_and(sore.map(func(x: Array) -> String: return SimNeeds.problem(g, x[0])["name"])), "s" if sore.size() == 1 else "", "; ".join(sore.map(func(x: Array) -> String: return _proof(g, x[0], now))).replace("; ", ", and ")])
	for x: Dictionary in found["steps"]: out["choices"].append(_because(x, {"aims": {order[0]: 1, order[1]: 1}}, x["part"]))
	if not (found["steps"] as Array).is_empty():
		out["lines"].append("Together, %s: %s%s." % [_after(SimReason.MONTHS), _listed(_rows(found["total"], true), 3), ". The price: %s" % _listed(_rows(found["total"], false), 1) if not _rows(found["total"], false).is_empty() else ""])
		out["all"] = (found["steps"] as Array).size() > 1
		out["about"]["items"] = (found["steps"] as Array).map(func(x: Dictionary) -> Dictionary: return {"p": x["p"], "title": x["title"], "because": x["because"]})
	else: out["lines"].append("No decision open to you would improve matters much. It is a month to wait." if g.decisions_left() > 0 else "All three decisions of this month are taken.")
	remember(g, "What to do", out["choices"])
	return out


## Notes advice given, so that it can be asked for later. Text only.
static func remember(g: Sim, title: String, choices: Array) -> void:
	var list: Array = g.s.get("advised", [])
	if not list.is_empty() and int(list[-1][0]) == int(g.s["month"]) and list[-1][1] == title: list = list.slice(0, -1)
	g.s["advised"] = list.slice(-5) + [[int(g.s["month"]), title, choices.slice(0, 3).map(func(x: Dictionary) -> String: return x["title"])]]


# The real world: only what Sources finds. Without it, the answer says where the game's own figures come from.

static func _real(app: Variant, text: String, words: PackedStringArray, other: String) -> Dictionary:
	var topic := Sources.topic_in(text, words)
	if topic == "": return {}
	var id := other if other != "" else String(app.sim.s["player"])
	var inside := _circumstance(app, text, other)
	var out := {"title": "%s in %s" % [Sources.title(topic), app.sim.country_name(id)], "lines": [], "facts": [], "topic": topic, "country": id, "about": {"kind": "real", "m": topic}, "text": ""}
	var m: String = Sources.IN_GAME.get(topic, "")
	if m != "": out["facts"] = [["In your game now", Fmt.metric(m, app.sim.s["c"][id][m])], ["Where your game started, from real figures", Fmt.metric(m, app.sim.data[id]["start"][m])]]
	elif not inside.is_empty() and not (inside["facts"] as Array).is_empty(): out["facts"] = [[app.sim.content["circumstances"]["list"][inside["life"]][0] + ", in your game now", inside["facts"][0][1]]]
	if not Sources.allowed(): out["text"] = "Online mode is off, so nothing was looked up. You can turn it on in Settings."
	return out


# --- After the last answer -------------------------------------------------------

## A short text that leans on the answer before it: "why?", "what about jobs?", "without higher taxes", "do the second one". {} if it does not.
static func follow_up(app: Variant, text: String, words: PackedStringArray, other: String) -> Dictionary:
	var g: Sim = app.sim
	var talk: Dictionary = g.s.get("talk", {})
	if talk.is_empty() or words.is_empty() or words.size() > 9: return {}
	var t := " ".join(Reader.words_of(text))
	var items: Array = talk.get("items", [])
	if items.is_empty() and words.size() <= 5 and _has(t, ["do it", "do that", "do them", "do the first", "do the second", "do both", "add it", "go ahead"]):
		return {"answer": {"title": "Nothing to take up", "text": "The last answer suggested no decision. Say what should change, or ask how to reach something.", "lines": [], "facts": []}}
	if not items.is_empty():
		var which := -1
		for n in 3:
			if _has(t, [["first", "first one"], ["second", "second one"], ["third", "last", "third one"]][n]): which = mini(n, items.size() - 1)
		if (_has(t, ["do it", "do that", "do them", "do all", "do both", "add it", "add them", "add all", "add both", "go ahead", "agreed", "let us do it", "lets do it"]) or (which >= 0 and words[0] in ["do", "add", "take", "the", "choose", "go", "only", "just"])) and words.size() <= 7:
			var list := items if which < 0 else [items[which]]
			return {"do": list.map(func(x: Dictionary) -> Dictionary: return x["p"])}
		if words.size() <= 3 and (words[0] in ["why", "explain"] or t in ["how so", "how come", "are you sure"]): return {"answer": _explain(app, talk)}
	if items.is_empty() and words.size() <= 2 and words[0] in ["why", "explain"]:
		if talk.get("kind", "") == "how":
			return {"answer": {"title": "Why", "text": "Every decision open this month was weighed, and the %d most promising were tried out in a copy of your country, alone and together." % SimReason.FIRST, "lines": ["None of them moved %s enough to be worth what it costs elsewhere, or none kept to your conditions." % _and((talk["w"]["aims"] as Dictionary).keys().map(func(m: String) -> String: return _name(m))), "Ask again without a condition, or with more time, such as “in three years”."], "facts": []}}
		if Fmt.NAMES.has(talk.get("m", "")): return {"answer": _kept(app, _why(app, PackedStringArray([FIGURES[talk["m"]][0] if FIGURES.has(talk["m"]) else ""]), ""))}
	var lean := _has(t, ["what about", "how about", "and for"]) or words[0] in ["and", "but", "without", "instead", "also", "then"]
	if not lean: return {}
	if talk.get("kind", "") == "how" and (words[0] in ["without", "but"] or _has(t, ["without"])):
		var w: Dictionary = (talk["w"] as Dictionary).duplicate(true)
		var more := wishes(app, text if "without" in t else "without " + text, words)
		for m: String in more["keep"]:
			if not m in w["keep"] and not w["aims"].has(m): w["keep"].append(m)
		for a: String in more["avoid"]:
			if not a in w["avoid"]: w["avoid"].append(a)
		for m: String in more["limits"]: w["limits"][m] = more["limits"][m]
		return {"answer": _kept(app, plan(app, w))}
	var m := _figure_in(words)
	match String(talk.get("kind", "")):
		"how" when m != "": return {"answer": _kept(app, plan(app, (talk["w"] as Dictionary).merged({"aims": {m: 1.0}, "limits": {}}, true)))}
		"why" when m != "": return {"answer": _kept(app, _why(app, words, other))}
		"ahead" when m != "": return {"answer": _kept(app, _ahead(app, words, other))}
		"state" when m != "" or other != "": return {"answer": _kept(app, Answers.to(app, words, other).merged({"about": {"kind": "state", "m": m}}))}
		"memory": return {"answer": _kept(app, _memory(app, text, words))}
		"judge":
			var a := _judge(app, "what if we " + t.trim_prefix("and ").trim_prefix("what about ").trim_prefix("how about ").trim_prefix("instead "), "judge", other)
			if not a.is_empty(): return {"answer": _kept(app, a)}
		"real":
			var r := _real(app, text, words, other)
			if r.is_empty() and other != "": r = _real(app, text, PackedStringArray([Sources.topics()[talk["m"]]["words"][0]]), other)
			if not r.is_empty(): return {"answer": _kept(app, r)}
	return {}


static func _kept(app: Variant, a: Dictionary) -> Dictionary:
	if a.is_empty(): return a
	a["lines"] = a.get("lines", [])
	a["facts"] = a.get("facts", [])
	if a.has("about"): app.sim.s["talk"] = a["about"]
	return a


## The reasoning behind the last advice, step by step: what each decision sets in motion, and through what.
static func _explain(app: Variant, talk: Dictionary) -> Dictionary:
	var g: Sim = app.sim
	var r := SimReason.new(g)
	var out := {"title": "Why", "text": "Each decision was tried out in a copy of your country for the next twelve months, and compared with doing nothing.", "lines": [], "facts": [], "about": talk}
	for x: Dictionary in talk["items"]:
		var j := r.judge(g, [{"p": x["p"], "effects": SimMemory.effects_of(g, x["p"])}])
		var parts := [_listed(j["good"]), _listed(j["bad"])].filter(func(t: String) -> bool: return t != "")
		out["lines"].append("“%s”: %s." % [x["title"], ", but ".join(parts) if not parts.is_empty() else "little would move"])
		for e: Array in LINKS:   # the chain that makes an indirect effect
			if absf(float(j["total"][e[0]][0])) >= float(SimReason.UNIT[e[0]]) * 0.3 and absf(float(j["total"][e[1]][0])) >= 0.1 and signf(j["total"][e[0]][0]) == float(e[2]) * signf(j["total"][e[1]][0]):
				out["lines"].append(e[3])
				break
	return out


const LINKS := [["growth", "unemployment", -1.0, "A faster economy hires, and a slower one lets people go."], ["inflation", "approval", -1.0, "People judge a government by what they pay in the shops."], ["balance", "inflation", -1.0, "What the state spends beyond its income pushes prices up, and what it saves takes pressure off."], ["growth", "balance", 1.0, "A larger economy pays more tax."], ["approval", "stability", 1.0, "A government people support keeps order more easily."]]


# --- Decisions with a condition ------------------------------------------------------

## "If inflation goes above 5 percent, raise interest rates", "next month, …", "in three months, …": {when, rest} or {}.
static func condition(text: String) -> Dictionary:
	var t := text.strip_edges()
	var low := t.to_lower()
	var re := RegEx.create_from_string("^(?:if|when|once|as soon as)\\s+(.+?)\\s+(?:goes|rises|climbs|is|gets|falls|drops|sinks|comes|goes up|goes down|stands)?\\s*(above|over|below|under|to)\\s+(\\d+(?:\\.\\d+)?)\\s*(?:%|percent|per cent|points)?(?: of gdp)?\\s*,?\\s*(?:then)?\\s+(.+)$")
	var hit := re.search(low)
	if hit != null:
		var m := _figure_in(Reader.words_of(hit.get_string(1)))
		if m != "":
			var above: bool = hit.get_string(2) in ["above", "over"] or (hit.get_string(2) == "to" and not ("falls" in low or "drops" in low))
			var v := float(hit.get_string(3))
			if m == "balance" and "deficit" in hit.get_string(1): return {"when": {"m": m, "op": "<" if above else ">", "v": -v}, "rest": t.substr(hit.get_start(4))}
			return {"when": {"m": m, "op": ">" if above else "<", "v": v}, "rest": t.substr(hit.get_start(4))}
	var later := RegEx.create_from_string("^(?:(next month)|in (a|one|two|three|four|five|six|\\d+) (months?|years?))\\s*,?\\s+(.+)$").search(low)
	if later != null:
		var n: int = 1 if later.get_string(1) != "" else int({"a": 1, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6}.get(later.get_string(2), int(later.get_string(2)))) * (12 if later.get_string(3).begins_with("year") else 1)
		return {"when": {"in": clampi(n, 1, 48)}, "rest": t.substr(later.get_start(4))}
	return {}
