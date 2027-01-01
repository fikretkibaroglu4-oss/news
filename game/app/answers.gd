class_name Answers
extends RefCounted
## Answers questions about the state of the country from the figures of the running game. Nothing is invented: every line comes from the simulation.

const ASKS := ["why", "how", "what", "who", "which", "when", "where", "tell", "show", "explain", "list", "is", "are", "am", "will", "does", "do", "did", "has", "have"]
const TOPICS := {   ## the first topic with a word in the question is meant
	"goals": ["goal", "goals", "promise", "promises"],
	"election": ["election", "elections", "win", "reelected", "vote", "voters", "chances"],
	"rival": ["opponent", "opposition", "rival", "challenger"],
	"danger": ["attack", "invade", "threat", "threats", "threatens", "danger", "dangerous", "enemy", "enemies", "safe", "hostile"],
	"friends": ["ally", "allies", "friend", "friends", "partners", "likes"],
	"war": ["war", "front"],
	"cabinet": ["minister", "ministers", "cabinet"],
	"approval": ["approval", "popular", "popularity", "unpopular", "polls", "hate", "like", "support"],
	"inflation": ["inflation", "prices", "price", "expensive", "cost"],
	"unemployment": ["unemployment", "jobs", "unemployed", "work", "jobless"],
	"debt": ["debt", "debts"],
	"balance": ["budget", "deficit", "money", "spending", "balance", "broke", "surplus"],
	"growth": ["growth", "economy", "gdp", "recession", "grow"],
	"stability": ["stability", "order", "unrest", "stable", "protests", "coup", "fall"],
	"integrity": ["corruption", "corrupt", "integrity"],
	"freedom": ["freedom", "rights", "liberties", "free"],
	"next": ["should", "next", "advice", "recommend", "priority", "now", "best"]}


static func asks(text: String, words: PackedStringArray) -> bool:
	return not words.is_empty() and (text.strip_edges().ends_with("?") or (words[0] in ASKS and not (words.size() > 1 and words[0] in ["do", "have", "show"] and words[1] in ["not", "a", "more"])))


## {title, text, facts: [[name, value], ...], choices, go: [title, view, id]} or {} if the question is about something else.
static func to(app: Variant, words: PackedStringArray, other: String) -> Dictionary:
	var g: Sim = app.sim
	if other != "" and not (words.has("war") and words.has("win")):
		return _country(g, other)
	for topic: String in TOPICS:
		for w in words:
			if w in TOPICS[topic]: return _topic(app, topic, words)
	return {}


static func _topic(app: Variant, topic: String, words: PackedStringArray) -> Dictionary:
	var g: Sim = app.sim
	var pid: String = g.s["player"]
	match topic:
		"goals":
			return {"title": "Your goals", "text": "", "facts": SimPolitics.open_goals(g).map(func(x: Dictionary) -> Array: return [x["title"], Panels._goal_text(g, x)]), "go": ["Open Goals", "goals", ""]}
		"election":
			if not g.votes(pid): return {"title": "No election is due", "text": "Your government does not face voters. It ends if public order breaks down.", "facts": [["Stability", str(roundi(float(g.me()["stability"])))], ["In danger below", str(roundi(SimPolitics.breaking_point(g)))]], "go": ["Open Politics", "area", "politics"]}
			return {"title": "The next election", "text": "Approval decides most. Your opponent’s standing counts too.", "facts": [["Date", g.date_text(g.months_to_election(pid))], ["Chance to win today", Panels.odds(SimPolitics.win_chance(g, pid))], ["Approval", Fmt.metric("approval", g.me()["approval"])], [SimRival.me(g)["name"], str(roundi(float(SimRival.me(g)["standing"])))]], "go": ["Open Politics", "area", "politics"]}
		"rival":
			var r := SimRival.me(g)
			return {"title": r["name"], "text": "Campaigns on %s. %s" % [SimRival.NAMES[r["issue"]], plan_text(g)], "facts": [["Standing", str(roundi(float(r["standing"])))], ["Your approval", str(roundi(float(g.me()["approval"])))]], "go": ["Open Opponent", "rival", ""]}
		"danger":
			var list := SimCouncil.dangers(g)
			if list.is_empty(): return {"title": "No neighbour threatens you", "text": "None of your neighbours is hostile enough to consider an attack.", "facts": [], "go": ["Open Security", "area", "security"]}
			return {"title": "Hostile neighbours", "text": "Allies, stronger forces and better relations all deter an attack.", "facts": list.slice(0, 4).map(func(d: Array) -> Array: return [SimText.tidy(g.country_name(d[0])), "%s times your strength, %s" % [Fmt.num(d[1], 1), "deterred" if d[3] else "not deterred"]]), "go": ["Open Security", "area", "security"]}
		"friends":
			var ids: Array = g.data.keys().filter(func(i: String) -> bool: return i != pid)
			ids.sort_custom(func(a: String, b: String) -> bool: return g.rel(pid, a) + log(1.0 + float(g.s["c"][a]["gdp"])) * 3.0 > g.rel(pid, b) + log(1.0 + float(g.s["c"][b]["gdp"])) * 3.0)
			return {"title": "Your closest partners", "text": "", "facts": ids.slice(0, 5).map(func(i: String) -> Array: return [SimText.tidy(g.country_name(i)), g.relation_word(g.rel(pid, i)) + (", ally" if g.allied(pid, i) else "")]), "go": ["Open Diplomacy", "diplomacy", ""]}
		"war":
			var foes := g.at_war(pid)
			if foes.is_empty(): return {"title": "You are not at war", "text": "", "facts": [], "go": ["Open Security", "area", "security"]}
			return {"title": "War with %s" % g.country_name(foes[0]), "text": "", "facts": [["Your strength", "%s to 1" % Fmt.num(SimWorld.war_strength(g, pid, foes[0]) / maxf(0.001, SimWorld.war_strength(g, foes[0], pid)), 1)], ["Chance they accept a ceasefire", Panels.odds(g.action_chance("ceasefire", foes[0]))]], "go": ["Open War", "war", foes[0]]}
		"cabinet":
			return {"title": "Your ministers", "text": "", "facts": SimCabinet.POSTS.map(func(p: String) -> Array: return [SimCabinet.at(g, p)["name"], "%s, %s" % [SimCabinet.skill_word(float(SimCabinet.at(g, p)["skill"])), SimCabinet.loyalty_word(float(SimCabinet.at(g, p)["loyalty"])).to_lower()]]), "go": ["Open the Cabinet", "cabinet", ""]}
		"next":
			return {"title": "What your ministers propose", "text": "Ordered by what the country needs most, in their view.", "facts": [], "choices": SimCouncil.proposals(g).slice(0, 4)}
	# A figure: where it stands, what moved it last month, and what would improve it.
	var now := Fmt.metric(topic, g.me()[topic])
	var facts := [["Now", now], ["At the start", Fmt.metric(topic, g.s["b"][pid][topic])]]
	var moved := Panels.causes(g, topic, 4)
	for c: Array in moved: facts.append([c[0], Fmt.signed(c[1]) + " last month"])
	var how: bool = words.has("how") or words.has("lower") or words.has("raise") or words.has("improve") or words.has("reduce") or words.has("should")
	return {"title": Fmt.NAMES[topic], "text": "" if not moved.is_empty() else "The causes of its changes appear after the first month.", "facts": facts.slice(0, 2) if how else facts, "choices": SimCouncil.toward(g, topic) if how else SimCouncil.toward(g, topic, 2), "go": ["Open Goals" if topic == "" else "See the history", "area", {"growth": "economy", "inflation": "economy", "balance": "economy", "debt": "economy", "unemployment": "society", "stability": "security"}.get(topic, "politics")]}


static func _country(g: Sim, id: String) -> Dictionary:
	var pid: String = g.s["player"]
	var facts := [["Relations", "%s, %d" % [g.relation_word(g.rel(pid, id)), roundi(g.rel(pid, id))]]]
	for p: Array in g.rel_parts(pid, id).slice(0, 5): facts.append([p[0], Fmt.signed(p[1])])
	facts.append(["Armed forces", "%s times yours" % Fmt.num(g.military(id) / maxf(0.001, g.military(pid)), 1)])
	return {"title": SimText.tidy(g.country_name(id)), "text": "What relations rest on.", "facts": facts, "go": ["Open %s" % g.data[id]["name"], "country", id]}


## What the opponent is preparing, as far as it can be seen.
static func plan_text(g: Sim) -> String:
	var r := SimRival.me(g)
	if r.get("plan", "") == "": return "No larger step is expected soon."
	var wait := int(r["plan_at"]) - int(g.s["month"])
	return "Expected %s: %s" % ["this month" if wait <= 0 else ("next month" if wait == 1 else "in %d months" % wait), (g.content["rivals"]["plans"][r["plan"]]["expect"] as String).left(1).to_lower() + (g.content["rivals"]["plans"][r["plan"]]["expect"] as String).substr(1)]
