class_name Reader
extends RefCounted
## Reads a decision written in plain English. A small neural network, trained for this game by tools/ai/build.py, names the subject;
## a few rules find the direction, the size and the country. Everything happens on this computer, in a few milliseconds.
## It never acts: it returns readings, and the player confirms one.

const SURE := 0.42      ## below this the player is asked which reading is meant
const LONGEST := 40
const UP := ["raise", "increase", "more", "expand", "fund", "build", "hire", "recruit", "invest", "improve", "extend", "boost", "double", "triple", "introduce", "create", "support", "protect", "strengthen", "give", "open", "launch", "pay", "help", "higher", "better", "bigger", "stronger", "stricter", "tougher", "tighter", "tighten", "harsher", "longer", "guarantee", "spend", "start", "promote", "attract", "subsidise", "subsidize", "regulate", "impose", "legalize", "legalise", "allow", "let", "free", "put", "lift", "fix", "repair", "harder", "bring", "take", "fund", "keep"]
const DOWN := ["cut", "lower", "reduce", "less", "fewer", "abolish", "scrap", "end", "stop", "close", "shrink", "slash", "freeze", "remove", "cancel", "halve", "drop", "defund", "weaken", "repeal", "fire", "sack", "withdraw", "limit", "restrict", "ban", "prohibit", "outlaw", "forbid", "block", "cheaper", "smaller", "weaker", "loosen", "looser", "relax", "deregulate", "phase", "shut", "fight", "tackle", "combat", "prevent", "cap", "decrease", "down", "off", "scale", "delay", "postpone", "suspend", "abandon", "lenient", "against", "no", "rid", "deport", "eliminate", "eradicate", "dissolve", "censor", "jail", "earlier", "shorter", "without", "nobody", "never", "outside"]
## Subjects where a ban or a limit is the measure itself, and permission its opposite.
const STRICT := ["drugs", "alcohol_tobacco", "guns", "pollution", "rent", "online", "banks", "food_prices", "nature", "tariffs"]
const BAN := ["ban", "prohibit", "outlaw", "forbid", "limit", "restrict", "stop", "cap", "freeze", "no", "block", "regulate", "tighten", "stricter", "tougher", "fight", "fine", "tax", "harder", "prevent", "remove", "confiscate"]
const PERMIT := ["allow", "legalise", "legalize", "let", "relax", "loosen", "looser", "deregulate", "decriminalise", "decriminalize", "permit", "end", "abolish", "scrap", "repeal", "lift", "free", "open", "lower", "cut"]
## Words that settle the direction of one subject whatever stands around them.
const SETTLED := {"immigration": [[], ["deport", "close", "back", "stricter", "illegal", "stop", "fewer"]], "privatise": [["privatise", "privatize", "sell", "sale", "shares"], ["nationalise", "nationalize", "public", "takeover", "take", "ownership", "return"]], "liberties": [["free", "freedom", "release", "allow", "protect", "without", "rights"], ["censor", "shut", "ban", "restrict", "control", "silence"]],
	"interest": [["tight"], ["print", "cheaper", "cheap"]], "elections": [["fairer", "independent", "easier", "vote", "referendum"], ["cancel", "postpone", "delay", "abolish", "ban", "stay", "longer"]], "pension_age": [["later", "until", "longer"], ["earlier", "early", "sooner"]], "oversight": [["corruption", "corrupt", "bribery", "audit", "publish", "transparency", "investigate"], []],
	"prisons": [["longer", "harsher", "tougher", "life"], ["rehabilitate", "release", "instead", "community", "alternatives", "service"]], "courts": [["independent", "faster", "backlog", "politicians", "protect", "shorter"], ["control", "fire", "replace"]], "regions": [[], ["centralise", "centralize", "capital", "weaken"]], "nuclear_weapons": [["build", "develop", "acquire", "test"], ["disarmament", "ban", "rid", "give", "dismantle"]],
	"working_hours": [["holiday", "holidays", "vacation", "leave", "shorter", "four"], ["longer", "extend"]], "unions": [["harder", "protect", "stronger", "strengthen"], ["illegal", "easier", "flexible"]], "housing": [["homeless", "homelessness"], []], "health": [["shorter", "waiting", "cheaper"], []], "civil_service": [["online", "digital", "modernise"], []], "spending": [["stimulus"], ["austerity", "balance"]], "support": [["poverty", "hungry"], []], "policing": [["crime", "gang", "gangs", "violence", "cartels"], ["defund"]], "clean_energy": [["coal", "fossil", "climate"], []], "amnesty": [["pardon", "amnesty", "negotiate", "talks"], ["defeat", "force", "crush"]], "oil_gas": [[], ["ban", "stop", "end"]], "emergency": [["curfew", "riots", "rioters", "martial"], ["lift"]], "equality": [["equal", "marry", "marriage", "women"], []], "jobs": [["unemployment", "unemployed"], []]}
## What people call countries besides the name in the data.
const ALSO := {"USA": ["the us", "usa", "america", "american", "americans", "the united states"], "GBR": ["uk", "the uk", "britain", "great britain", "england", "british"], "CHN": ["chinese"], "RUS": ["russian", "russians"], "DEU": ["german", "germans"], "FRA": ["french"], "JPN": ["japanese"], "IND": ["indian"],
	"TUR": ["turkey", "turkish"], "KOR": ["south korea", "south korean"], "PRK": ["north korea", "north korean"], "CIV": ["ivory coast"], "MMR": ["burma"], "ARE": ["uae", "emirates"], "CZE": ["czech republic"], "ISR": ["israeli"], "UKR": ["ukrainian"], "IRN": ["iranian"], "POL": ["polish"], "ITA": ["italian"], "ESP": ["spanish"],
	"MEX": ["mexican"], "CAN": ["canadian"], "BRA": ["brazilian"], "SAU": ["saudi", "saudis"], "PSE": ["palestinian"], "SYR": ["syrian"], "EGY": ["egyptian"], "NLD": ["holland", "dutch"], "VAT": ["the vatican"], "TWN": ["taiwanese"], "MKD": ["macedonia"], "SWZ": ["swaziland"], "CPV": ["cape verde"], "TLS": ["east timor"]}
const SMALL := ["slightly", "bit", "little", "small", "modest", "gradually", "pilot", "partly", "carefully"]
const LARGE := ["double", "triple", "massive", "massively", "huge", "drastically", "radically", "dramatically", "completely", "entirely", "major", "much", "enormous", "slash"]

static var _net := {}


static func _load() -> void:
	if not _net.is_empty():
		return
	var parts := FileAccess.get_file_as_string("res://data/reader_words.txt").split("\n\n")
	var words := {}
	for w: String in parts[0].split("\n"): words[w] = words.size()
	var raw := FileAccess.get_file_as_bytes("res://data/reader.bin")
	var dims := raw.decode_u32(4)
	var hidden := raw.decode_u32(8)
	var count := raw.decode_u32(12)
	var at := 20
	var sizes: Array[int] = [dims * hidden, hidden, hidden * count, count]
	var layers := []
	for n in sizes:
		layers.append(raw.slice(at, at + n * 4).to_float32_array())
		at += n * 4
	_net = {"words": words, "classes": parts[1].split("\n"), "dims": dims, "hidden": hidden, "scale": raw.decode_float(16), "a": layers[0], "ab": layers[1], "b": layers[2], "bb": layers[3], "raw": raw, "at": at}


## Lower case words without accents or signs.
static func words_of(text: String) -> PackedStringArray:
	var out := PackedStringArray()
	var w := ""
	for ch in CountrySearch.plain(text) + " ":
		if ch >= "a" and ch <= "z": w += ch
		elif w != "":
			out.append(w)
			w = ""
	return out


static func _pieces(words: PackedStringArray) -> Array:
	var known: Dictionary = _net["words"]
	var out := []
	for w in words:
		var got := []
		var i := 0
		while i < w.length():
			var j := w.length()
			while j > i and not known.has(("##" if i > 0 else "") + w.substr(i, j - i)): j -= 1
			if j == i:
				got = []
				break
			got.append(known[("##" if i > 0 else "") + w.substr(i, j - i)])
			i = j
		out.append_array(got)
	return out.slice(0, LONGEST)


## What the text is about: [[probability, subject], ...], likeliest first.
static func subjects(words: PackedStringArray) -> Array:
	_load()
	var ids := _pieces(words)
	var classes: PackedStringArray = _net["classes"]
	if ids.is_empty():
		return [[1.0, "X:none"]]
	var dims: int = _net["dims"]
	var hidden: int = _net["hidden"]
	var raw: PackedByteArray = _net["raw"]
	var mean := PackedFloat32Array()
	mean.resize(dims)
	for id: int in ids:
		var from: int = _net["at"] + id * dims
		for d in dims: mean[d] += raw.decode_s8(from + d)
	var k: float = float(_net["scale"]) / sqrt(ids.size())
	var a: PackedFloat32Array = _net["a"]
	var b: PackedFloat32Array = _net["b"]
	var z: PackedFloat32Array = (_net["bb"] as PackedFloat32Array).duplicate()
	var bias: PackedFloat32Array = _net["ab"]
	for h in hidden:
		var v := bias[h]
		for d in dims: v += mean[d] * k * a[d * hidden + h]
		if v > 0.0:
			for c in z.size(): z[c] += v * b[h * z.size() + c]
	var top := -INF
	for v in z: top = maxf(top, v)
	var sum := 0.0
	for c in z.size():
		z[c] = exp(z[c] - top)
		sum += z[c]
	var out := []
	for c in z.size(): out.append([z[c] / sum, classes[c]])
	out.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	return out


## "up" for more of it, "down" for less. The first word with a direction decides, unless it speaks of something the measure is against.
static func way(words: PackedStringArray, subject: String, against: Array) -> String:
	if SETTLED.has(subject):
		for w in words:
			if w in SETTLED[subject][0]: return "up"
			if w in SETTLED[subject][1]: return "down"
	if subject in STRICT:
		for w in words:
			if w in BAN: return "down" if words.size() > 1 and _next_in(words, w, against) and subject == "rent" and w == "end" else "up"
			if w in PERMIT: return "up" if subject in ["food_prices", "rent"] and _next_in(words, w, against) and not w in ["end", "abolish", "scrap", "lift"] else "down"
	for i in words.size():
		if words[i] in DOWN: return "up" if _next_in(words, words[i], against) else "down"
		if words[i] in UP: return "down" if words[i] in ["raise", "increase", "higher", "double", "more"] and _next_in(words, words[i], against) else "up"
	return "up"


static func _next_in(words: PackedStringArray, from: String, list: Array) -> bool:
	var i := words.find(from)
	for w in words.slice(i + 1, i + 4):
		if w in list: return true
	return false


static func size_of(words: PackedStringArray) -> float:
	for w in words:
		if w in SMALL: return 0.5
		if w in LARGE: return 1.5
	return 1.0


## The country that is meant, or "", and the words with its name taken out.
static func place(app: Main, text: String) -> Array:
	var said := " " + " ".join(words_of(text)) + " "
	var best := ""
	var found := ""
	for id: String in app.names:
		if id == app.sim.s["player"]: continue
		var forms := [" ".join(words_of(app.names[id])), " ".join(words_of(app.sim.data[id].get("official", "")))]
		forms.append_array(ALSO.get(id, []))
		for f: String in forms:
			if f.length() > 2 and f.length() > found.length() and said.contains(" %s " % f):
				best = id
				found = f
	return [best, said.replace(" %s " % found, " them ").strip_edges().split(" ", false) if best != "" else words_of(text)]


## Two wishes in one sentence are read one by one, if each says what to do.
static func clauses(text: String) -> Array:
	var parts := []
	for s in text.replace(";", ".").replace("\n", ".").split(".", false):
		var open := [s]
		for cut: String in [" and ", ", "]:
			var next := []
			for o: String in open:
				var bits: PackedStringArray = o.split(cut, false)
				var all_act := bits.size() > 1
				for b in bits:
					var w := words_of(b)
					if w.size() < 2 or not (w[0] in UP or w[0] in DOWN or w[0] in ["make", "tax", "send", "sell", "declare", "impose", "sign", "offer", "nationalise", "privatise"]): all_act = false
				next.append_array(Array(bits) if all_act else [o])
			open = next
		for o: String in open:
			if words_of(o).size() > 0: parts.append(o.strip_edges())
	return parts.slice(0, 3)


## All readings of a text: [{said, sure, readings: [{p, title, text, effects, area}], note}, ...], one for each thing asked.
static func read(app: Main, text: String) -> Array:
	return clauses(text).map(func(c: String) -> Dictionary: return _clause(app, c))


static func _clause(app: Main, said: String) -> Dictionary:
	var at := place(app, said)
	var words: PackedStringArray = at[1]
	var list := subjects(words)
	var out := {"said": said, "sure": false, "readings": [], "note": "", "open": ""}
	for x: Array in list:
		if (x[1] == "X:refuse" and x[0] > 0.12) or _cruel(words):
			out["note"] = "Your ministers will not carry out violence against people who are no threat. No law would cover it."
			return out
	if list[0][1] == "X:none" and float(list[0][0]) > 0.3 and float(list[0][0]) > 2.0 * float(list[1][0]):
		out["note"] = "This names nothing a government could change. Say what should change, and in which direction."
		return out
	for x: Array in list.slice(0, 4):
		if float(x[0]) < 0.05 or String(x[1]).begins_with("X:"): continue
		var r := _reading(app, x[1], words, at[0], said)
		if not r.is_empty() and not (out["readings"] as Array).any(func(y: Dictionary) -> bool: return y["title"] == r["title"]):
			r["sure"] = x[0]
			out["readings"].append(r)
	out["readings"] = (out["readings"] as Array).slice(0, 3)
	if (out["readings"] as Array).is_empty():
		out["note"] = "Name the country you mean." if String(list[0][1]).begins_with("A:") else "Your officials could not turn this into a measure. Try naming what should change."
		return out
	out["sure"] = float(out["readings"][0]["sure"]) >= SURE
	return out


const CRUEL := ["murder", "execute", "hang", "massacre", "torture", "exterminate", "genocide", "enslave", "assassinate", "slaughter", "behead", "lynch"]
const HARMS := ["kill", "gas", "shoot", "poison", "starve", "burn"]
const PEOPLE := ["people", "them", "protesters", "journalists", "opponents", "civilians", "prisoners", "minorities", "everyone", "children", "refugees", "immigrants", "migrants", "dissidents", "critics", "judges", "rivals", "opposition"]


## Violence the game does not play out, whatever the model makes of the sentence. To ban torture is a different matter.
static func _cruel(words: PackedStringArray) -> bool:
	if words.size() > 0 and words[0] in BAN: return false
	for w in words:
		if w in CRUEL or (w in HARMS and _next_in(words, w, PEOPLE)): return true
	return false


## One subject turned into something the government can decide, or {} if it cannot.
static func _reading(app: Main, subject: String, words: PackedStringArray, other: String, said: String) -> Dictionary:
	var g := app.sim
	if subject.length() > 2 and subject[1] == ":":
		var id := subject.substr(2)
		match subject[0]:
			"A":
				if other == "": return {}
				if id == "trade_deal" and way(words, id, []) == "down": id = "sanctions"
				if id == "sanctions" and (words.has("lift") or words.has("end")) and g.sanctions_by(g.s["player"], other) == g.s["player"]: id = "lift_sanctions"
				var a: Dictionary = g.content["actions"][id]
				var title := g.fill(a["title"], {"other": other})
				return {"title": title, "text": a["text"], "p": {"kind": "action", "id": id, "target": other, "label": title}, "effects": g.applause(a.get("effects", [])), "chance": g.action_chance(id, other) if a.has("accept") else -1.0, "other": other}
			"P":
				if not id in SimProjects.offers(g): return {}
				var d := SimProjects.spec(g, id)
				var site: Array = SimProjects.site(g, id)
				return {"title": "%s, %s" % [d["title"], site[0]], "text": "A building project. It costs %s%% of GDP a year for about %d months." % [Fmt.num(float(d["bill"]), 2), int(d["months"])], "p": {"kind": "project", "id": id, "label": "%s, %s" % [d["title"], site[0]]}, "effects": d["effects"], "chance": -1.0}
			"R":
				if not id in SimRival.moves(g): return {}
				var m: Dictionary = g.content["rivals"]["moves"][id]
				var t := SimText.fill(g, m["label"], {})
				return {"title": t, "text": SimText.fill(g, m["text"], {}), "p": {"kind": "rival", "id": id, "label": t}, "effects": m["effects"], "chance": SimRival.chance(g, id)}
			"C":
				return {"title": "A change in the cabinet", "text": "Choose the post and the successor on the Cabinet page.", "page": "cabinet"}
		return {}
	if g.content["levers"].has(subject):
		var by := 1 if way(words, subject, []) == "up" else -1
		var l: Dictionary = g.content["levers"][subject]
		var to := clampi(SimLevers.at(g, subject) + by, -SimLevers.REACH, SimLevers.REACH)
		return {"title": "%s: one step %s" % [l["title"], "up" if by > 0 else "down"], "text": "From %s to %s." % [_lower(SimLevers.word(g, subject, SimLevers.at(g, subject))), _lower(SimLevers.word(g, subject, to))], "p": {"kind": "lever", "id": subject, "by": by, "label": SimLevers.label(g, subject, to)}, "effects": SimLevers.effects(g, subject, by), "chance": SimLevers.chance(g, subject)}
	var spec: Dictionary = g.content["measures"].get(subject, {})
	var to_way := way(words, subject, spec.get("against", []))
	if not spec.has(to_way):
		return {}
	var p := {"kind": "own", "id": subject, "way": to_way, "size": size_of(words), "words": said.left(1).to_upper() + said.substr(1, 139) + ("" if said.ends_with(".") or said.ends_with("!") else "."), "label": spec[to_way]["title"]}
	return {"title": spec[to_way]["title"], "text": {0.5: "A cautious version.", 1.0: "", 1.5: "A far-reaching version."}[p["size"]], "p": p, "effects": SimOwn.effects(g, p), "chance": SimOwn.chance(g, p), "area": spec["area"]}


static func _lower(t: String) -> String:
	return t.left(1).to_lower() + t.substr(1)


## Which of an event's own options a written answer comes closest to, or -1. Shared words count, weighted by their length.
static func option(text: String, options: Array) -> int:
	_load()
	var mine := words_of(text)
	var best := -1
	var top := 0.34
	for i in options.size():
		var theirs := words_of(options[i])
		var hit := 0.0
		var all := 0.0
		for w in mine:
			if w.length() < 4: continue
			all += 1.0
			for t in theirs:
				if t == w or (t.length() > 4 and w.length() > 4 and t.left(5) == w.left(5)):
					hit += 1.0
					break
		if all > 0.0 and hit / all > top:
			top = hit / all
			best = i
	return best
