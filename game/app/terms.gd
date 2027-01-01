class_name Terms
extends RefCounted
## Between the language model and the rules. The model answers in short lines ("pay | who: students | sum: 200 euros a month"); this turns them into
## the acts of docs/ai-interface.md: sums in dollars a year, time in months, groups and subjects by their id, a source of money.
##
## What the model infers is welcome: what something belongs to, whom it concerns, what a request implies. What it must not do is make up hard facts.
## So every number in its lines is looked for in what the player wrote, in the draft and in the situation. One that is not there is kept, but
## marked, and the player sees it as a question. Static functions; nothing here changes the game.

## What one unit of a currency was worth in dollars, roughly, in 2025. For turning what a player writes into the game's dollars.
const MONEY := {"euro": 1.13, "euros": 1.13, "eur": 1.13, "pound": 1.32, "pounds": 1.32, "franc": 1.2, "francs": 1.2, "yen": 0.0067, "yuan": 0.14, "renminbi": 0.14, "rupee": 0.0115, "rupees": 0.0115, "rubles": 0.0125, "roubles": 0.0125, "real": 0.18, "reais": 0.18, "pesos": 0.053, "won": 0.0007, "lira": 0.025, "zloty": 0.27, "krona": 0.105, "kroner": 0.1, "kronor": 0.105, "rand": 0.056, "naira": 0.00066, "shillings": 0.0077, "cent": 0.01, "cents": 0.01}
const COUNT := {"a": 1, "an": 1, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10, "eleven": 11, "twelve": 12, "fifteen": 15, "eighteen": 18, "twenty": 20, "thirty": 30, "forty": 40, "fifty": 50, "sixty": 60, "seventy": 70, "eighty": 80, "ninety": 90, "hundred": 100}
const PART := {"half": 0.5, "a half": 0.5, "a third": 0.333, "third": 0.333, "two thirds": 0.667, "a quarter": 0.25, "quarter": 0.25, "three quarters": 0.75, "a fifth": 0.2, "a tenth": 0.1, "tenth": 0.1}
const BIG := {"thousand": 1e3, "k": 1e3, "million": 1e6, "millions": 1e6, "mio": 1e6, "m": 1e6, "billion": 1e9, "billions": 1e9, "bn": 1e9, "trillion": 1e12}
const A_YEAR := {"month": 12.0, "week": 52.0, "day": 365.0, "hour": 1700.0, "year": 1.0, "shift": 220.0, "night": 365.0}
const FIELDS := ["who", "what", "sum", "only", "except", "fund", "start", "end", "if", "why", "ask"]


## "we: money | sum: 2 billion dollars" -> {side: "we", do: "money", sum: "2 billion dollars"}
static func line(text: String) -> Dictionary:
	var out := {"side": "", "do": ""}
	var t := text.strip_edges()
	for s: String in ["we: ", "they: "]:
		if t.begins_with(s):
			out["side"] = s.trim_suffix(": ")
			t = t.trim_prefix(s)
	var parts := t.split(" | ")
	out["do"] = parts[0].strip_edges()
	for p: String in parts.slice(1):
		var k := p.get_slice(": ", 0).strip_edges()
		if k in FIELDS and ": " in p and not out.has(k): out[k] = p.substr(p.find(": ") + 2).strip_edges()
	return out


static func write(x: Dictionary) -> String:
	var out: String = (x["side"] + ": " if x.get("side", "") != "" else "") + String(x["do"])
	for k: String in FIELDS:
		if x.has(k): out += " | %s: %s" % [k, x[k]]
	return out


## Numbers in a line that nobody wrote: the model may have worked them out, or made them up.
static func unfounded(x: Dictionary, source: String) -> Array:
	var have := _numbers(source)
	var out := []
	for k: String in FIELDS:
		if not x.has(k): continue
		for n: float in _numbers(x[k]):
			if not have.any(func(h: float) -> bool: return is_equal_approx(h, n)): out.append([k, x[k]])
	return out


static func _numbers(t: String) -> Array:
	var out := []
	for w: String in t.to_lower().replace("-", " ").split(" ", false):
		var v := _number(w)
		if v > 1.0: out.append(v)
	return out


## "1,500" "30k" "3.50" "twelve" -> number, or -1
static func _number(w: String) -> float:
	var t := w.trim_suffix(".").trim_suffix(",").trim_suffix(";").trim_suffix(":").trim_suffix("?").trim_suffix("!").trim_prefix("$").trim_prefix("€").trim_prefix("£").trim_suffix("%").trim_suffix("$").trim_suffix("€").trim_prefix("(").trim_suffix(")")
	if COUNT.has(t): return float(COUNT[t])
	var times := 1.0
	for s: String in ["bn", "k", "m"]:
		if t.ends_with(s) and t.trim_suffix(s).replace(",", "").is_valid_float():
			times = BIG[s]
			t = t.trim_suffix(s)
	t = t.replace(",", "")
	return float(t) * times if t.is_valid_float() and not "e" in t and t.length() < 16 else -1.0


## {v, rate, yearly, each, once, unit}: an amount of money or a share, from words. v is in dollars, a year if `yearly`. {} if there is no amount.
static func amount(text: String) -> Dictionary:
	var t := text.to_lower().strip_edges()
	if t == "": return {}
	for k: String in ["double", "twice", "triple"]:
		if t.begins_with(k): return {"times": 2.0 if k != "triple" else 3.0}
	var words := t.replace("%", " percent ").replace("$", " dollars ").replace("€", " euros ").replace("£", " pounds ").split(" ", false)
	var v := -1.0
	for i in words.size():
		var n := _number(words[i])
		if n < 0.0 or v >= 0.0 and words[i] in ["a", "an"]: continue
		if v < 0.0:
			if words[i] in ["a", "an"] and not (i + 1 < words.size() and (BIG.has(words[i + 1]) or words[i + 1] in ["dollar", "euro", "percent", "hundred"])): continue
			v = n
			if i + 1 < words.size() and words[i + 1] == "hundred": v *= 100.0
			if i + 1 < words.size() and BIG.has(words[i + 1]) and words[i + 1].length() > 2: v *= float(BIG[words[i + 1]])
	if "percent" in words or "per cent" in t: return {"rate": v / 100.0} if v >= 0.0 else {}
	for p: String in PART:
		if (t == p or t.begins_with(p + " ") or (" " + p + " ") in (" " + t + " ")) and not "half a " in t:
			if v < 0.0 or p != "half" and v <= 3.0: return {"rate": PART[p]}
			return {"v": v * float(PART[p]), "yearly": false, "each": false}   # "half of 3 billion dollars"
	if "half a " in t: v = 0.5 * float(BIG.get(t.get_slice("half a ", 1).get_slice(" ", 0), 1.0))
	if v < 0.0: return {}
	for w: String in words:
		if MONEY.has(w):
			v *= float(MONEY[w])
			break
	var out := {"v": v, "yearly": false, "each": false}
	for u: String in A_YEAR:
		if "a " + u in t or "an " + u in t or "per " + u in t or "each " + u in t or "every " + u in t or u + "ly" in t and u != "day" or "daily" in t and u == "day":
			out["v"] = v * float(A_YEAR[u])
			out["yearly"] = true
			break
	return out


## Months from words: "five years" -> 60, "2030" -> until then, "March 2028", "next summer". -1 if it is no time, but an event.
static func months(sim: Sim, text: String, from_now := true) -> int:
	var t := text.to_lower().strip_edges()
	var now := int(sim.s["month"])
	var words := t.split(" ", false)
	for i in words.size():   # a year
		var y := words[i].trim_suffix(".").trim_suffix(",")
		if y.length() == 4 and y.is_valid_int() and int(y) >= 2026 and int(y) < 2200:
			var m := 0
			for k in Sim.MONTHS.size():
				if Sim.MONTHS[k].to_lower() in t: m = k
			return maxi(1, (int(y) - 2026) * 12 + m - now)
	for i in words.size():
		for u: Array in [["year", 12.0], ["month", 1.0], ["week", 0.25], ["day", 0.034]]:
			if words[i].begins_with(u[0]):
				var n := _number(words[i - 1]) if i > 0 else 1.0
				if i > 1 and n == 100.0 and words[i - 1] == "hundred": n = 100.0 * maxf(1.0, _number(words[i - 2]))
				if i > 0 and words[i - 1] in ["first", "this", "next"]: n = 1.0
				return maxi(1, roundi((n if n > 0.0 else 1.0) * float(u[1])))
	for k in Sim.MONTHS.size():
		if Sim.MONTHS[k].to_lower() in t: return posmod(k - now % 12 - 1, 12) + 1
	for s: Array in [["spring", 3], ["easter", 3], ["summer", 6], ["autumn", 9], ["fall", 9], ["winter", 12], ["christmas", 11]]:
		if s[0] in t: return posmod(int(s[1]) - now % 12 - 1, 12) + 1
	if "end of my term" in t or "election" in t: return maxi(1, sim.months_to_election(sim.s["player"]))
	return 1 if t in ["now", "today", "tonight", "tomorrow", "at once", "immediately"] else -1


## The group or subject a phrase names, by the longest known word in it: [id, exactly, all of it]. ["", false, false] if none is known.
## "Private jets" are exactly a known word, and only a part of the luxury goods they belong to: the last one is false.
static func find(sim: Sim, kind: String, phrase: String) -> Array:
	var t := " %s " % " ".join(_bare(phrase))
	var best := ""
	var size := 0
	var full := false
	var all: Dictionary = SimMade.society(sim)[kind]
	for id: String in all:
		for w: String in (all[id]["words"] as Array) + [all[id]["name"]]:
			var x := " %s " % " ".join(_bare(w))
			if x in t and w.length() > size or x == t:
				best = id
				size = w.length() if x != t else 999
				full = x == t or t.trim_prefix(" the") == x or t.trim_prefix(" all") == x or t.trim_prefix(" every") == x
	return [best, full, best != "" and " ".join(_bare(String(all[best]["name"]))) == t.strip_edges()]


## Words without their plural, so that "every farmer" finds the farmers.
static var _known := {}
static func _bare(t: String) -> PackedStringArray:
	if _known.has(t): return _known[t]
	var out := Reader.words_of(t)
	for i in out.size():
		if out[i].length() > 3 and out[i].ends_with("ies"): out[i] = out[i].trim_suffix("ies") + "y"
		elif out[i].length() > 3 and out[i].ends_with("s") and not out[i].ends_with("ss") and not out[i].ends_with("us"): out[i] = out[i].trim_suffix("s")
	if _known.size() > 4000: _known.clear()
	_known[t] = out
	return out


## One line as an act. `more` holds what the model said on further questions: {"place": {phrase: [id, size]}}. What could not be settled is in
## act["open"]: [[kind, phrase], ...], to be asked from the model, or from the player.
static func act(sim: Sim, x: Dictionary, more := {}) -> Dictionary:
	var out := {"do": x["do"], "what": "", "who": "", "about": x.get("what", x.get("who", "")), "size": 1.0, "months": 0, "fund": {}, "said": said(x), "open": []}
	var placed: Dictionary = more.get("place", {})
	for pair: Array in [["who", "groups"], ["what", "things"]]:
		if not x.has(pair[0]): continue
		var phrase: String = x[pair[0]]
		var got := find(sim, pair[1], phrase)
		if got[1]:
			out[pair[0]] = got[0]
			if pair[0] == "what" and got[2] and x["do"] != "supply": out["about"] = ""
			if pair[0] == "what" and not got[2] and x["do"] in ["tax", "untax", "own", "sell", "ban", "save"]:   # how much there is of it makes the difference
				if placed.has(phrase): out["market"] = placed[phrase][1]
				else: out["open"].append([pair[1], phrase])
		elif placed.has(phrase):
			out[pair[0]] = placed[phrase][0]
			if pair[0] == "who": out["heads"] = SimMade.REACH.get(placed[phrase][1], 0.05)
			else: out["market"] = placed[phrase][1]
		else:
			out[pair[0]] = got[0]
			out["open"].append([pair[1], phrase])
	if x.has("sum"):
		var a := amount(x["sum"])
		if a.has("rate"): out["rate"] = a["rate"]
		elif a.has("times"): out["size"] = a["times"]
		elif a.has("v"):
			out["sum"] = a["v"]
			var total: bool = float(a["v"]) >= 2e6 or "in total" in x["sum"] or x["do"] in ["spend", "own", "sell", "money", "loan", "forgive", "supply"]
			out["each"] = not total and x["do"] in ["pay", "tax", "untax", "require"]
			out["yearly"] = a["yearly"]
			if not a["yearly"]: out["once"] = true
			if x["do"] in ["cap", "supply", "require", "ban", "allow"] or x["do"] in ["tax", "untax"] and not a["yearly"]: out.erase("sum")   # a price or a limit, no bill for the state
		if String(x["sum"]).begins_with("a little") or "a bit" in x["sum"]: out["size"] = 0.5
	if x.has("only") or x.has("except"): out["part"] = true
	if x.has("end"):
		var m := months(sim, x["end"])
		if m > 0: out["months"] = m
	if x.has("fund"): out["fund"] = fund(sim, x["fund"], placed, out["open"])
	if out.get("once", false) and out.has("sum") and not x["do"] in ["own", "sell"]:   # a fixed sum is spread over the time it is meant for
		var span := clampi(int(out["months"]) if int(out["months"]) > 0 else (36 if float(out["sum"]) > 2e8 and x["do"] == "spend" else 12), 12, 120)
		out["sum"] = float(out["sum"]) / (span / 12.0) if not x["side"] in ["we", "they"] else out["sum"]
		out["months"] = span
		out["once"] = false
	return out


## "tax on luxury cars" -> {by: "tax", what: "luxury"}
static func fund(sim: Sim, text: String, placed: Dictionary, open: Array) -> Dictionary:
	var t := text.to_lower()
	var by := "tax"
	var rest := text
	for k: Array in [["tax on ", "tax"], ["taxes on ", "tax"], ["cuts to ", "cut"], ["cuts in ", "cut"], ["sale of ", "sale"], ["fines for ", "fines"], ["fines on ", "fines"], ["profits of ", "profits"]]:
		if t.begins_with(k[0]):
			by = k[1]
			rest = text.substr(String(k[0]).length())
	if "borrow" in t or t in ["debt", "new debt"]: return {"by": "debt", "said": text}
	var out := {"by": by, "what": "", "who": "", "said": text}
	for kind: String in ["things", "groups"]:
		var got := find(sim, kind, rest)
		if got[0] != "":
			out["what" if kind == "things" else "who"] = got[0]
			if kind == "things" and placed.has(rest): out["market"] = placed[rest][1]
			elif kind == "things" and not got[2]: open.append(["things", rest])
			return out
	if placed.has(rest):
		out["what"] = placed[rest][0]
		out["market"] = placed[rest][1]
	else: open.append(["things", rest])
	return out


## When it should begin or under which condition, as SimOrders keeps it, or {}. What cannot be watched by a figure stays in words.
static func when(sim: Sim, x: Dictionary) -> Dictionary:
	if x.has("if"):
		var c := Advisor.condition("If %s, act" % x["if"])
		if not c.is_empty(): return c["when"]
	if x.has("start"):
		var m := months(sim, x["start"])
		if m > 1: return {"at": int(sim.s["month"]) + m - 1}
	return {}


# --- In words again -------------------------------------------------------------------------

static func _up(t: String) -> String:
	return t.left(1).to_upper() + t.substr(1)


## A short title for a measure, in the player's words: "200 euros a month for students".
static func said(x: Dictionary) -> String:
	var what: String = x.get("what", "")
	var who: String = x.get("who", "")
	var sum: String = x.get("sum", "")
	var on := what if what != "" else who
	match String(x["do"]):
		"pay", "money":
			var thing := what if what != "" else ""
			return ((sum if sum != "" else "") + ((" towards " if sum != "" else "") + thing if thing != "" else "") + (" for " + who if who != "" else "")).strip_edges()
		"spend": return (_sum(sum) + on + (" for " + who if who != "" and what != "" else "")).strip_edges()
		"save": return "less for %s%s" % [on, " (%s)" % sum if sum != "" else ""]
		"tax": return "%stax on %s" % [sum + " " if sum != "" else "", on]
		"untax": return "%sno tax on %s" % ["", on] if sum == "" else "tax on %s lower by %s" % [on, sum]
		"ban": return "ban on %s%s" % [what if what != "" else who, " for " + who if who != "" and what != "" else ""]
		"allow": return "%s may %s" % [who, what] if who != "" and what != "" else "permission: " + on
		"require": return ("%s must %s" % [who, what] if who != "" and what != "" else "duty: " + on) + (" (%s)" % sum if sum != "" else "")
		"cap": return "limit on %s%s" % [on, " of " + sum if sum != "" else ""]
		"own": return "public ownership of " + on
		"sell": return "sale of " + on
		"loan": return "a loan" + (" of " + sum if sum != "" else "")
		"forgive": return "debt relief" + (" of " + sum if sum != "" else "")
		"trade": return "lower tariffs" + (" on " + what if what != "" else "")
		"supply", "arms", "research", "prisoners", "backing", "end", "reform", "peace", "leave", "troops", "visas", "post", "vote", "join", "stay": return ({"end": "an end to ", "vote": "votes for ", "post": ""}.get(x["do"], "") + what if what != "" else String(SimPact.WORDS.get(x["do"], x["do"]))) + (" (%s)" % sum if sum != "" else "")
		"protect", "unsanction": return String(SimPact.WORDS[x["do"]])
		"talk": return "talks" + (" with " + who if who != "" else "") + (": " + what if what != "" else "")
		"speak": return "in public: " + on
		"probe": return "an inquiry: " + on
		"force": return ("%s: %s" % [who, what] if what != "" and who != "" else on) + " by order"
		"wait": return "no action"
	return on


static func _sum(t: String) -> String:
	return t + " for " if t != "" else ""


static func title(x: Dictionary) -> String:
	var t := _up(said(x)).strip_edges()
	return t if t.length() <= 70 else t.left(67).strip_edges() + "…"


## What was understood, as rows to read: [[name, words], ...].
static func rows(x: Dictionary) -> Array:
	var names := {"who": "For" if x["do"] in ["pay", "spend", "untax", "allow"] else "Who", "sum": "How much", "only": "Only", "except": "Except", "fund": "Paid by", "start": "From", "end": "Until" if months_like(x.get("end", "")) == 0 else "For", "if": "If"}
	var out := []
	for k: String in ["who", "sum", "only", "except", "fund", "start", "end", "if"]:
		if x.has(k): out.append([names[k], _up(String(x[k]))])
	return out


static func months_like(t: String) -> int:
	return 1 if t.contains("year") or t.contains("month") or t.contains("week") or t.contains("day") else 0


## "why: … | reach: some | felt: somewhat | better: … | worse: … | for: … | against: …" -> a sense, with only what the game knows.
static func sense(sim: Sim, text: String) -> Dictionary:
	var out := {"why": "", "reach": "", "felt": "", "better": [], "worse": [], "for": [], "against": []}
	var names := {}
	for id: String in SimMade.society(sim)["groups"]: names[SimMade.group(sim, id)["name"]] = id
	for p: String in text.strip_edges().split(" | "):
		var k := p.get_slice(": ", 0)
		var v := p.substr(p.find(": ") + 2).strip_edges()
		match k:
			"why": out["why"] = v
			"reach": out["reach"] = v if SimMade.REACH.has(v) else ""
			"felt": out["felt"] = v if SimMade.FELT.has(v) else "somewhat"
			"better", "worse": out[k] = Array(v.split(", ")).filter(func(a: String) -> bool: return SimMade.AREAS.has(a))
			"for", "against": out[k] = Array(v.split(", ")).filter(func(a: String) -> bool: return names.has(a)).map(func(a: String) -> String: return names[a])
	return out if out["reach"] != "" else {}


## "light" and so on for a term in talks.
static func stake(text: String) -> Dictionary:
	var x := {}
	for p: String in text.strip_edges().split(" | "): x[p.get_slice(": ", 0)] = p.substr(p.find(": ") + 2).strip_edges()
	return {"why": x.get("why", ""), "give": x["give"], "get": x["get"]} if SimPact.GIVE.has(x.get("give", "")) and SimPact.GET.has(x.get("get", "")) else {}
