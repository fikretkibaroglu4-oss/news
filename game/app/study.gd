class_name Study
extends RefCounted
## From what the player writes to something the rules can work with: a draft law, terms in talks, an answer to an event (docs/ai-interface.md).
##
## The language model is asked several small things: what is ordered, what follows from it, what an unusual word belongs to, how hard a promise is to
## keep. Each answer has a fixed form and is checked here for what it means: that the kinds exist, that nobody gains and loses from the same thing, that
## sums and dates come from the player. What the model inferred is kept apart, so that the page can show it as a reading that the player may correct.
## `ask` is a function (task, text) -> String, so none of this depends on how the model runs. "" means it did not answer.
## Static functions. They run on the thread of Mind, against a copy of the game, and change nothing.

const MOST := 6          ## measures in one law

## What the model is told for each task. The words must stay as they are in tools/mind/examples.py.
const LAW := "Write down what the last message orders, in its own words. One line for each measure."
const DEAL := "Write down what the last message offers and asks for, in its own words. One line for each term."
const PLACE := "Say what this belongs to and how much of it there is."
const MEAN := "Say what follows from this measure: why, whom it touches, what gets better and worse, who gains and who loses."
const STAKE := "Say how hard this is to give and how much it is worth to get."
const IDEAS := "Name three measures a government could take for this goal."

const LAWS := ["pay", "spend", "save", "tax", "untax", "ban", "allow", "require", "cap", "own", "sell", "talk", "force", "speak", "probe", "wait"]
const MOVES := ["propose", "accept", "refuse", "argue", "threaten", "ask", "leave", "greet", "unclear", "unsure"]
const ARGUMENTS := ["past", "threat", "gain", "ties", "need"]


# --- Laws --------------------------------------------------------------------------

## What a message makes of a draft (its lines so far; [] for a new one).
## {kind: law, wish, question, unclear, impossible or "", lines, acts, asks, ends, ideas}. "" means the model gave nothing that could be used.
##   asks: questions only the player can answer. ends: laws in force that are to be ended or changed: [{id, lines}], with [] for an end.
static func law(sim: Sim, ask: Callable, text: String, draft := [], situation := "") -> Dictionary:
	var out := {"kind": "", "lines": [], "acts": [], "asks": [], "ends": [], "ideas": []}
	var user := "Message: " + text
	var force := SimMade.all(sim)
	if not draft.is_empty(): user = "Draft:\n%s\n%s" % ["\n".join(draft), user]
	elif situation != "": user = "Situation: %s\n%s" % [situation, user]
	elif _touches(sim, text): user = "In force: %s.\n%s" % ["; ".join(force.slice(-4).map(func(l: Dictionary) -> String: return l["title"])), user]
	var source := "%s %s %s" % [text, " ".join(draft), situation]
	for t: String in String(ask.call(LAW, user)).split("\n", false).slice(0, MOST):
		var x := Terms.line(t)
		match String(x["do"]):
			"wish", "question", "unclear", "impossible":
				if out["lines"].is_empty(): out["kind"] = x["do"]
				if x.get("ask", "") != "": out["asks"].append(x["ask"])
				if x["do"] == "wish": out["ideas"].append_array(ideas(sim, ask, text))
			"unsure":
				out["asks"].append(x.get("ask", "What exactly do you mean?"))
				if out["lines"].is_empty(): out["kind"] = "unclear"
			"repeal", "change":
				var l := _named(sim, x.get("what", ""))
				if l.is_empty(): out["asks"].append("Which of your laws do you mean?")
				else:
					out["kind"] = "law"
					if x["do"] == "repeal": out["ends"].append({"id": l["id"], "title": l["title"]})
					else: _changed(sim, l, x, out)
			_:
				if not x["do"] in LAWS: continue
				out["kind"] = "law"
				if x.has("ask"):
					out["asks"].append(x["ask"])
					x.erase("ask")
				if not Terms.write(x) in out["lines"]: out["lines"].append(Terms.write(x))
	if out["kind"] == "law":
		out["acts"] = acts(sim, ask, out["lines"], source)
		for gap: Dictionary in SimMade.check(sim, out["acts"])["gaps"]:
			if out["asks"].is_empty(): out["asks"].append(gap["why"])
	return out


## The lines of a law as acts, with what follows from each.
static func acts(sim: Sim, ask: Callable, lines: Array, source: String) -> Array:
	return lines.map(func(l: String) -> Dictionary:
		var x := Terms.line(l)
		var a := _act(sim, ask, x)
		a["line"] = l
		a["guessed"] = Terms.unfounded(x, source).map(func(u: Array) -> String: return u[1])
		if a["do"] != "wait": a["sense"] = sense(sim, ask, a)
		return a)


static func _act(sim: Sim, ask: Callable, x: Dictionary) -> Dictionary:
	var a := Terms.act(sim, x)
	if (a["open"] as Array).is_empty(): return a
	var placed := {}
	for o: Array in a["open"]:
		var p := place(sim, ask, o[0], o[1])
		if not p.is_empty(): placed[o[1]] = p
	return Terms.act(sim, x, {"place": placed}) if not placed.is_empty() else a


## What a phrase nobody prepared belongs to: [id of a group or subject, how much of it there is], or [].
static func place(sim: Sim, ask: Callable, kind: String, phrase: String) -> Array:
	var got := String(ask.call(PLACE, "%s: %s" % ["People" if kind == "groups" else "Subject", phrase])).strip_edges().split(" | ")
	if got.size() != 2 or not (SimMade.REACH if kind == "groups" else SimMade.TRADE).has(got[1]): return []
	for id: String in SimMade.society(sim)[kind]:
		if String(SimMade.society(sim)[kind][id]["name"]).to_lower() == got[0].to_lower(): return [id, got[1]]
	return []


## What follows from a measure, as the model sees it, without what cannot be. {} if it gave no usable answer.
static func sense(sim: Sim, ask: Callable, a: Dictionary) -> Dictionary:
	var out := Terms.sense(sim, String(ask.call(MEAN, "Measure: " + String(a["said"]))))
	if out.is_empty(): return out
	for pair: Array in [["better", "worse"], ["for", "against"]]:   # nobody gains and loses by the same thing
		var both: Array = (out[pair[0]] as Array).filter(func(x: String) -> bool: return x in out[pair[1]])
		for side: String in pair: out[side] = (out[side] as Array).filter(func(x: String) -> bool: return not x in both)
	var who: String = a.get("who", "")
	if who != "":   # who gets something has something from it, and who pays does not
		var gains: bool = a["do"] in ["pay", "untax"]
		if gains or a["do"] == "tax":
			out["against" if gains else "for"].erase(who)
			if not who in out["for" if gains else "against"]: out["for" if gains else "against"].push_front(who)
	return out


static func ideas(sim: Sim, ask: Callable, goal: String) -> Array:
	var out := []
	for t: String in String(ask.call(IDEAS, "Country: %s\nGoal: %s" % [sim.country_name(sim.s["player"]), goal])).split("\n", false).slice(0, 3):
		var x := Terms.line(t)
		if x["do"] in LAWS and (x.has("what") or x.has("who")): out.append(Terms.write(x))
	return out


## Whether a message could be about a law in force: it names a word of its title, or speaks of ending and changing something.
static func _touches(sim: Sim, text: String) -> bool:
	if SimMade.all(sim).is_empty(): return false
	var words := Terms._bare(text)
	for w: String in ["repeal", "scrap", "abolish", "undo", "stop", "end", "cancel", "again", "back", "more", "less", "instead", "that", "them", "it"]:
		if w in words: return true
	return SimMade.all(sim).any(func(l: Dictionary) -> bool: return Array(Terms._bare(l["title"])).any(func(w: String) -> bool: return w.length() > 3 and w in words))


## The law in force that is meant by a few words of its title, or {} if none or two fit equally well.
static func _named(sim: Sim, what: String) -> Dictionary:
	var words := Terms._bare(what)
	var best := {}
	var most := 0.0
	var tie := false
	for l: Dictionary in SimMade.all(sim):
		var title := Terms._bare(l["title"])
		var hit := 0.0
		for w in title: if w.length() > 2 and w in words: hit += 1.0
		hit /= maxf(1.0, title.size())
		if hit > most + 0.01:
			best = l
			most = hit
			tie = false
		elif hit > 0.0 and absf(hit - most) <= 0.01: tie = true
	return {} if tie or most < 0.3 else best


static func _changed(_sim: Sim, l: Dictionary, x: Dictionary, out: Dictionary) -> void:
	var lines := []
	for i in (l["acts"] as Array).size():
		var old := Terms.line(l["acts"][i].get("line", ""))
		if old["do"] == "": return
		if i == 0:
			for k: String in x:
				if not k in ["do", "what", "side"]: old[k] = x[k]
		lines.append(Terms.write(old))
	out["lines"].append_array(lines)
	out["ends"].append({"id": l["id"], "title": l["title"], "anew": true})


# --- Talks ------------------------------------------------------------------------------

## What a message does to the talks with a country: {move, argument, table, asks, note}. `lines` are the terms on the table, seen from the player.
## `table` is {} where the terms stay as they are, and move is "" if the model gave nothing that could be used.
static func deal(sim: Sim, ask: Callable, id: String, lines: Array, last: String, text: String) -> Dictionary:
	var out := {"move": "", "argument": "", "table": {}, "lines": lines, "asks": [], "guessed": []}
	var user := "Talks with %s\nOn the table:\n%s\nThey said: %s\nMessage: %s" % [sim.country_name(id), "\n".join(lines) if not lines.is_empty() else "nothing", last if last != "" else "We are listening.", text]
	var got := String(ask.call(DEAL, user)).split("\n", false)
	if got.is_empty(): return out
	var first := Terms.line(got[0])
	if not first["do"] in MOVES: return out
	out["move"] = first["do"]
	if first["do"] == "argue": out["argument"] = first.get("why", "") if first.get("why", "") in ARGUMENTS else "gain"
	if first.has("ask"): out["asks"].append(first["ask"])
	if got.size() < 2 or got[1].strip_edges() == "=": return out
	var new := []
	for t: String in got.slice(1, 1 + MOST):
		var x := Terms.line(t)
		if x["side"] == "" or not (x["do"] in SimPact.DO or x["do"] in LAWS or x["do"] in ["vote", "join", "stay", "post"]): continue
		if x.has("ask"):
			out["asks"].append(x["ask"])
			x.erase("ask")
		if not Terms.write(x) in new: new.append(Terms.write(x))
		for u: Array in Terms.unfounded(x, "%s %s %s" % [text, " ".join(lines), last]): out["guessed"].append(u[1])
	if new.is_empty(): return out
	out["lines"] = new
	out["table"] = table(sim, ask, id, new)
	for gap: Dictionary in SimPact.check(sim, out["table"])["gaps"]:
		if out["asks"].is_empty(): out["asks"].append(gap["why"])
	return out


static func table(sim: Sim, ask: Callable, id: String, lines: Array) -> Dictionary:
	var out := {"with": id, "give": [], "get": [], "months": 0}
	for t: String in lines:
		var x := Terms.line(t)
		var a := Terms.act(sim, x)
		a["line"] = t
		a["about"] = x.get("what", "")
		if not a["do"] in ["loan", "forgive", "trade", "unsanction", "peace", "protect"] and not (a["do"] in ["money", "pay", "spend"] and a.has("sum")):   # what has no price of its own
			a["stake"] = Terms.stake(String(ask.call(STAKE, "Term: %s %s" % ["we" if x["side"] == "we" else "they", _acted(x)])))
		out["give" if x["side"] == "we" else "get"].append(a)
	return out


## A term as something one side does: "stop clearing the forest".
static func _acted(x: Dictionary) -> String:
	var what: String = x.get("what", "")
	var does: String = {"money": "give", "supply": "deliver", "arms": "send weapons", "troops": "send", "leave": "withdraw", "visas": "ease visas", "research": "share research", "prisoners": "release", "backing": "support", "reform": "allow", "end": "stop", "vote": "vote", "join": "join", "stay": "stay out of",
		"ban": "ban", "allow": "allow", "require": "make a duty of", "post": "give up", "own": "take over", "sell": "sell"}.get(x["do"], x["do"])
	return " ".join([does, x.get("who", ""), what, x.get("sum", "")].filter(func(t: String) -> bool: return t != ""))
