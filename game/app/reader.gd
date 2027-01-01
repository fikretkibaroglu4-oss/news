class_name Reader
extends RefCounted
## Reads a decision written in plain English. A small neural network, trained for this game by tools/ai/build.py, ranks the subjects a text
## could be about; a few rules find the direction, the size and the country. If the language model is there (Mind), it is asked about each of
## the first few whether that does what was written, and its judgement is weighed with the ranking. Everything happens on this computer.
## It never acts: it returns readings, and the player confirms one.

const SURE := 0.42      ## below this the player is asked which reading is meant
const LONGEST := 96     ## word pieces of one wish
const WISHES := 6       ## in one text
const LETTERS := 600    ## of one text
const UP := ["raise", "increase", "more", "expand", "fund", "build", "hire", "recruit", "invest", "improve", "extend", "boost", "double", "triple", "introduce", "create", "support", "protect", "strengthen", "give", "open", "launch", "pay", "help", "higher", "better", "bigger", "stronger", "stricter", "tougher", "tighter", "tighten", "harsher", "longer", "guarantee", "spend", "start", "promote", "attract", "subsidise", "subsidize", "regulate", "impose", "legalize", "legalise", "allow", "let", "free", "put", "lift", "fix", "repair", "harder", "bring", "take", "fund", "keep"]
const DOWN := ["cut", "lower", "reduce", "less", "fewer", "abolish", "scrap", "end", "stop", "close", "shrink", "slash", "freeze", "remove", "cancel", "halve", "drop", "defund", "weaken", "repeal", "fire", "sack", "withdraw", "limit", "restrict", "ban", "prohibit", "outlaw", "forbid", "block", "cheaper", "smaller", "weaker", "loosen", "looser", "relax", "deregulate", "phase", "shut", "fight", "tackle", "combat", "prevent", "cap", "decrease", "down", "off", "scale", "trim", "ease", "rein", "curb", "squeeze", "disband", "halt", "delay", "postpone", "suspend", "abandon", "lenient", "against", "no", "rid", "deport", "eliminate", "eradicate", "dissolve", "censor", "jail", "earlier", "shorter", "without", "nobody", "never", "outside"]
## Subjects where a ban or a limit is the measure itself, and permission its opposite.
const STRICT := ["drugs", "alcohol_tobacco", "guns", "pollution", "rent", "online", "banks", "food_prices", "nature", "tariffs", "lobbying", "animals"]
const BAN := ["ban", "prohibit", "outlaw", "forbid", "limit", "restrict", "stop", "cap", "freeze", "no", "block", "regulate", "rein", "curb", "tighten", "stricter", "tougher", "fight", "fine", "tax", "harder", "prevent", "remove", "confiscate"]
const PERMIT := ["treat", "allow", "legalise", "legalize", "let", "relax", "loosen", "looser", "deregulate", "decriminalise", "decriminalize", "permit", "end", "abolish", "scrap", "repeal", "lift", "free", "open", "lower", "cut"]
## Services that grow when they become cheaper to use.
const SERVICES := ["families", "transport", "universities", "care", "health", "schools", "housing", "broadband", "culture"]
## Words that settle the direction of one subject whatever stands around them.
const SETTLED := {"immigration": [[], ["deport", "close", "wall", "fence", "home", "return", "rejected", "back", "stricter", "illegal", "illegally", "away", "stop", "fewer"]], "privatise": [["privatise", "privatize", "sell", "sale", "shares"], ["nationalise", "nationalize", "public", "takeover", "take", "ownership", "return"]], "liberties": [["harassing", "harass", "alone", "intimidating", "free", "freedom", "release", "allow", "protect", "without", "rights"], ["censor", "shut", "ban", "restrict", "control", "silence"]],
	"interest": [["tight"], ["print", "cheaper", "cheap"]], "elections": [["fairer", "independent", "easier", "vote", "referendum"], ["cancel", "postpone", "delay", "abolish", "ban", "stay", "longer"]], "pension_age": [["later", "until", "longer"], ["earlier", "early", "sooner", "sixty", "let"]], "oversight": [["corruption", "corrupt", "bribery", "audit", "publish", "transparency", "investigate"], []],
	"prisons": [["longer", "harsher", "tougher", "life"], ["rehabilitate", "release", "instead", "community", "alternatives", "service"]], "courts": [["independent", "faster", "backlog", "politicians", "protect", "shorter"], ["control", "fire", "replace"]], "regions": [["towns", "cities", "councils", "local", "provinces", "regions"], ["centralise", "centralize", "capital", "weaken"]], "nuclear_weapons": [["build", "develop", "acquire", "test"], ["disarmament", "ban", "rid", "give", "dismantle"]],
	"working_hours": [["holiday", "holidays", "vacation", "leave", "shorter", "four"], ["longer", "extend"]], "unions": [["harder", "protect", "stronger", "strengthen"], ["illegal", "easier", "flexible"]], "housing": [["homeless", "homelessness"], []], "health": [["shorter", "waiting", "wait", "queue", "queues", "cheaper"], []], "wealth_tax": [["havens", "loopholes", "evasion", "crack", "offshore"], []], "household_debt": [["forgive", "write", "cancel", "relief", "cap", "limit", "freeze", "wipe"], []], "cyber": [["hackers", "stop", "defend", "protect"], []], "civil_service": [["online", "digital", "modernise"], []], "spending": [["stimulus"], ["austerity", "balance"]], "support": [["poverty", "hungry"], []], "policing": [["crime", "gang", "gangs", "violence", "cartels"], ["defund"]], "clean_energy": [["coal", "fossil", "climate"], []], "amnesty": [["pardon", "amnesty", "negotiate", "talks"], ["defeat", "force", "crush"]], "oil_gas": [[], ["ban", "stop", "end"]], "emergency": [["curfew", "riots", "rioters", "martial"], ["lift"]], "equality": [["equal", "marry", "marriage", "women"], []], "jobs": [["unemployment", "unemployed"], []]}
## A capital that is also an ordinary word, and verbs that begin a wish of their own.
const ACTS := ["abolish", "accept", "allow", "ask", "ban", "build", "cap", "close", "condemn", "create", "fight", "forbid", "freeze", "fund", "give", "help", "hire", "improve", "introduce", "invest", "launch", "legalise", "open", "pay", "plant", "promise", "propose", "protect", "recruit", "repair", "send", "start", "stop", "support", "thank", "train", "visit", "warn"]
const NO_CAPITAL := ["male"]   ## Malé, without its accent, means something else
const ALPHABET := "abcdefghijklmnopqrstuvwxyz"
const NOT := ["not", "don", "dont", "never", "nobody", "stop"]
const SMALL := ["slightly", "bit", "little", "small", "modest", "gradually", "pilot", "partly", "carefully"]
const LARGE := ["double", "triple", "massive", "massively", "huge", "drastically", "radically", "dramatically", "completely", "entirely", "major", "much", "enormous", "slash"]

static var _net := {}


static func _load() -> void:
	if not _net.is_empty():
		return
	var parts := FileAccess.get_file_as_string("res://data/reader_words.txt").split("\n\n")
	var words := {}
	for w: String in parts[0].split("\n"): words[w] = words.size()
	var spelled := {}
	for w: String in parts[2].split("\n"): spelled[w] = true
	var raw := FileAccess.get_file_as_bytes("res://data/reader.bin")
	var head := range(8).map(func(n: int) -> int: return raw.decode_u32(n * 4))
	var dims: int = head[1]
	var hidden: int = head[2]
	var count: int = head[3]
	var kinds: int = head[6]
	var meaning: int = head[7]
	var at := 32
	_net = {"words": words, "spelled": spelled, "classes": parts[1].split("\n"), "kinds": parts[3].split("\n"), "dims": dims, "hidden": hidden, "parts": head[4], "pairs": head[5], "meaning": meaning}
	for layer: Array in [["a", dims * hidden], ["ab", hidden], ["b", hidden * count], ["bb", count], ["c", hidden * kinds], ["cb", kinds], ["w", hidden * 2], ["wb", 2], ["u", meaning * hidden], ["ub", meaning], ["book", 256 * dims]]:
		_net[layer[0]] = raw.slice(at, at + int(layer[1]) * 4).to_float32_array()
		at += int(layer[1]) * 4
	_net["codes"] = raw.slice(at)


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
	out = out.slice(0, LONGEST)
	if out.is_empty(): return out
	out.append(known.size() + (int(out[0]) * 104729 + 1) % int(_net["pairs"]))   # the first word says much about what kind of sentence it is
	for i in range(0, out.size() - 2):   # each pair of neighbours has a vector of its own, shared with others that fall on the same number
		out.append(known.size() + (int(out[i]) * 7919 + int(out[i + 1]) * 104729) % int(_net["pairs"]))
	return out


static var _seen := ["", PackedFloat32Array()]


## The inner state of the network after reading a text: everything it has understood, before it is asked anything about it.
static func _understand(words: PackedStringArray) -> PackedFloat32Array:
	_load()
	var key := " ".join(words)
	if key == _seen[0]: return _seen[1]
	var ids := _pieces(words)
	var dims: int = _net["dims"]
	var hidden: int = _net["hidden"]
	var out := PackedFloat32Array()
	if ids.is_empty(): return out
	var parts: int = _net["parts"]
	var width := dims / parts
	var codes: PackedByteArray = _net["codes"]
	var book: PackedFloat32Array = _net["book"]
	# A word vector is put together from shared pieces. The sentence is their sum.
	var mean := PackedFloat32Array()
	mean.resize(dims)
	for id: int in ids:
		for p in parts:
			var from := (p * 256 + codes[id * parts + p]) * width
			for d in width: mean[p * width + d] += book[from + d]
	var k := 1.0 / sqrt(ids.size())
	var a: PackedFloat32Array = _net["a"]
	var bias: PackedFloat32Array = _net["ab"]
	out.resize(hidden)
	for h in hidden:
		var v := 0.0
		var row := h * dims
		for d in dims: v += mean[d] * a[row + d]
		out[h] = maxf(0.0, v * k + bias[h])
	_seen = [key, out]
	return out


## One question put to the network: how likely each answer is.
static func _ask(h: PackedFloat32Array, layer: String) -> PackedFloat32Array:
	var b: PackedFloat32Array = _net[layer]
	var z: PackedFloat32Array = (_net[layer + "b"] as PackedFloat32Array).duplicate()
	var n := z.size()
	for i in h.size():
		var v := h[i]
		if v > 0.0:
			for c in n: z[c] += v * b[i * n + c]
	var top := -INF
	for v in z: top = maxf(top, v)
	var sum := 0.0
	for c in n:
		z[c] = exp(z[c] - top)
		sum += z[c]
	for c in n: z[c] /= sum
	return z


## What the text is about: [[probability, subject], ...], likeliest first.
static func subjects(words: PackedStringArray) -> Array:
	var h := _understand(words)
	if h.is_empty():
		return [[1.0, "X:none"]]
	var z := _ask(h, "b")
	var classes: PackedStringArray = _net["classes"]
	var out := []
	for c in z.size(): out.append([z[c], classes[c]])
	out.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	return out


## Whether the text is an order or a question, and which sort of question: [[probability, kind], ...], likeliest first.
static func kinds(words: PackedStringArray) -> Array:
	var h := _understand(words)
	if h.is_empty(): return [[1.0, "none"]]
	var z := _ask(h, "c")
	var out := []
	for c in z.size(): out.append([z[c], _net["kinds"][c]])
	out.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	return out


## The meaning of a text as a direction in a space where texts that say the same lie close together.
static func meaning(text: String) -> PackedFloat32Array:
	var h := _understand(words_of(text))
	var out := PackedFloat32Array()
	if h.is_empty(): return out
	var n: int = _net["meaning"]
	var u: PackedFloat32Array = _net["u"]
	out = (_net["ub"] as PackedFloat32Array).duplicate()
	for m in n:
		var v := out[m]
		var row := m * h.size()
		for i in h.size(): v += h[i] * u[row + i]
		out[m] = v
	var length := 0.0
	for v in out: length += v * v
	length = sqrt(maxf(1e-9, length))
	for m in n: out[m] /= length
	return out


## How alike two meanings are: 1 for the same, about 0 for unrelated ones.
static func alike(a: PackedFloat32Array, b: PackedFloat32Array) -> float:
	var v := 0.0
	if a.size() != b.size(): return 0.0
	for i in a.size(): v += a[i] * b[i]
	return v


## "up" for more of it, "down" for less. The first word with a direction decides, unless it speaks of something the measure is against.
static func way(words: PackedStringArray, subject: String, against: Array) -> String:
	var said := Array(words)
	if subject in SERVICES and (["smaller", "shorter"].any(func(w: String) -> bool: return w in said) or ("not" in said and ("pay" in said or "charge" in said))): return "up"   # smaller classes, nothing to pay
	if subject in ["income_tax", "sales_tax", "business_tax"] and "keep" in said and "more" in said: return "down"   # keep more of what they earn
	if subject == "pollution" and "coal" in said and ("close" in said or "shut" in said): return "up"
	for i in words.size() - 1:   # "do not raise", "never again cut", "no more prisons": the opposite of the rest
		if words[i] in ["not", "don", "dont", "never"] or (words[i] in ["stop", "no"] and words[i + 1] in ["raising", "cutting", "building", "more", "new"]):
			for j in range(i + 1, mini(i + 4, words.size())):
				if subject in STRICT and (words[j] in UP or words[j] in DOWN) and not words[j] in ["raise", "increase", "regulate"]:
					return "down" if words[j] in BAN else "up"   # "do not ban" permits, "must not sell" and "no more" forbid
				if words[j] in UP or words[j] in DOWN or words[j] in ["raising", "cutting", "building", "new"]:
					var rest := words.slice(j)
					if words[j] in ["raising", "building", "new"]: rest[0] = "raise"
					if words[j] == "cutting": rest[0] = "cut"
					return "down" if way(rest, subject, against) == "up" else "up"
	for i in words.size() - 1:
		if words[i] == "too": return "up" if words[i + 1] in ["few", "little", "low", "weak", "short", "late", "long", "overcrowded", "expensive", "slow", "poor"] else "down"
		if words[i] == "enough" and i > 0 and words[i - 1] == "not": return "up"
		if words[i] in ["less", "below", "under"] and words[i + 1] == "than" or words[i] in ["below", "under"] and subject == "minimum_wage": return "up" if words.has("nobody") or words.has("no") else "down"
	if subject in SERVICES and Array(words).any(func(w: String) -> bool: return w in ["cheaper", "free", "affordable"]): return "up"
	for i in words.size():   # "spend less on", "turn down fewer"
		if words[i] in ["spend", "spending", "pay", "put"] and _next_in(words, words[i], ["less", "fewer"]): return "down"
		if words[i] in DOWN and words[i] != "no" and i + 1 < words.size() and words[i + 1] == "fewer": return "up"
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
	var h := _understand(words)   # a verb the lists do not know: the network judges by what it resembles
	return "down" if not h.is_empty() and _ask(h, "w")[1] > 0.6 else "up"


static func _next_in(words: PackedStringArray, from: String, list: Array) -> bool:
	var i := words.find(from)
	for w in words.slice(i + 1, i + 4):
		if w in list: return true
	return false


static func size_of(words: PackedStringArray, text := "") -> float:
	var share := RegEx.create_from_string("(\\d+)\\s*(%|percent|per cent)").search(text.to_lower())
	if share != null:
		var n := int(share.get_string(1))
		return 0.5 if n <= 3 else (1.5 if n >= 20 else 1.0)
	for w in words:
		if w in SMALL: return 0.5
		if w in LARGE: return 1.5
	return 1.0


## Every name a country goes by: its own, the formal one, its people, its capital, and the family names of its leaders.
## Built once, from the same data the country pages show. Leaders only count when written with a capital letter.
static var _names := {}
static var _leaders := {}


static func _learn_names(app: Variant) -> void:
	if not _names.is_empty():
		return
	_load()
	for id: String in app.names:
		var d: Dictionary = app.sim.data.get(id, {})
		for role: String in ["head_of_state", "head_of_government"]:
			var who := words_of(str(d.get("facts", {}).get(role, {}).get("v", "")))
			if who.size() > 1 and who[-1].length() > 4: _leaders[who[-1]] = "" if _leaders.has(who[-1]) and _leaders[who[-1]] != id else id
		var capital := " ".join(words_of(d.get("capital", "")))
		if capital.length() > 3 and not capital in NO_CAPITAL and not _names.has(capital): _names[capital] = id
	for id: String in app.names:
		var d: Dictionary = app.sim.data.get(id, {})
		for f: String in [" ".join(words_of(app.names[id])), " ".join(words_of(d.get("official", "")))]:
			if f.length() > 2: _names[f] = id
	for line in FileAccess.get_file_as_string("res://data/reader_names.txt").split("\n"):
		if line.contains(": ") and not line.begins_with("#"):
			for f in line.substr(5).split(" | "): _names[f] = line.left(3)


## The country that is meant, or "", and the words with its name taken out.
static func place(app: Variant, text: String) -> Array:
	_learn_names(app)
	var words := words_of(text)
	var mine: String = app.sim.s["player"]
	for n in range(mini(7, words.size()), 0, -1):   # the longest name first: the Democratic Republic of the Congo before the Congo
		for i in words.size() - n + 1:
			var id: String = _names.get(" ".join(words.slice(i, i + n)), "")
			if id != "" and id != mine: return [id, words.slice(0, i) + PackedStringArray(["them"]) + words.slice(i + n)]
	for i in words.size():
		var id: String = _leaders.get(words[i], "")
		if id != "" and id != mine and text.contains(words[i].capitalize()): return [id, words.slice(0, i) + PackedStringArray(["them"]) + words.slice(i + 1)]
	return ["", _spelling(words)]


## Repairs one slip in a word nobody knows: a letter too many, too few, wrong or swapped. Common words come first in the vocabulary.
static func _spelling(words: PackedStringArray) -> PackedStringArray:
	var known: Dictionary = _net["words"]
	var spelled: Dictionary = _net["spelled"]
	var out := words.duplicate()
	for n in words.size():
		var w := words[n]
		if w.length() < 4 or known.has(w) or spelled.has(w): continue
		var best := 12000   # rarer words are no likelier than the one that was written
		for i in w.length() + 1:
			var head := w.left(i)
			var tail := w.substr(i)
			var tries := [head + tail.substr(1)] if tail != "" else []
			if tail.length() > 1: tries.append(head + tail[1] + tail[0] + tail.substr(2))
			for c in ALPHABET:
				tries.append(head + c + tail)
				if tail != "": tries.append(head + c + tail.substr(1))
			for t: String in tries:
				var rank: int = 0 if spelled.has(t) and t.length() > 4 else int(known.get(t, 99999)) + 1
				if t.length() > 2 and rank < best:
					best = rank
					out[n] = t
	return out


## Two wishes in one sentence are read one by one, if each says what to do.
static func clauses(text: String) -> Array:
	var parts := []
	# "… paid for by …" and "… to pay for …" hold a second decision.
	for how: String in [", paid for by ", " paid for by ", ", funded by ", " funded by ", ", financed by ", " financed by ", " and pay for it with ", " and pay for it by ", ", and finance it with "]: text = text.replace(how, ". ")
	for how: String in [" to pay for ", " in order to fund ", " to fund "]: text = text.replace(how, ". fund ")
	for s in text.left(LETTERS).replace(";", ".").replace("\n", ".").replace("?", "?.").replace("!", ".").split(".", false):
		var open := [s]
		for cut: String in [" and then ", " then ", ", but ", " but ", " and ", ", "]:
			var next := []
			for o: String in open:
				var bits: PackedStringArray = o.split(cut, false)
				var all_act := bits.size() > 1
				for b in bits:
					var w := words_of(b)
					if w.size() < 2 or not (w[0] in UP or w[0] in DOWN or w[0] in ["make", "tax", "send", "sell", "declare", "impose", "sign", "offer", "nationalise", "privatise"] or w[0] in ACTS): all_act = false
				next.append_array(Array(bits) if all_act else [o])
			open = next
		for o: String in open:
			if words_of(o).size() > 0: parts.append(o.strip_edges())
	return parts.slice(0, WISHES)


## What was meant last, so that "make it bigger" or "the same with Peru" can be understood.
static var last := {}


## Asks the language model about a list of options: (task, text, [option, ...]) -> [how likely yes, ...], or [] if it cannot say.
## Set by Mind while it reads, on its thread. Not valid: the network and the rules decide alone.
static var ask := Callable()
## How the parts are weighed. Chosen on the first list in tests/spoken.txt, measured on the other two.
const LOOKED_AT := 8          ## subjects, likeliest first
const FAINT := 0.01           ## what the network thinks less likely than this is not looked at
const NOTHING := 0.1          ## how easily "none of these" wins
const RULED := 0.5            ## for the direction the rules find, and against the other
const CLOSED := 1.0           ## the country has nothing of the kind to end
const CLEAR := 0.5            ## the first reading leads by less: the player is asked
## What a step of a standing policy is called when the model is asked about it: more of it, less of it.
const STEPS := {"income_tax": ["Higher income tax", "Lower income tax"], "business_tax": ["Higher business tax", "Lower business tax"], "sales_tax": ["Higher sales tax", "Lower sales tax"],
	"tariffs": ["Higher import tariffs", "Lower import tariffs"], "immigration": ["Let more immigrants in", "Let fewer immigrants in"], "oversight": ["More checks on officials", "Fewer checks on officials"],
	"liberties": ["More civil liberties", "Fewer civil liberties"]}


## Every way in which a text could be taken: [{text, prior, reading}, ...].
static func _options(app: Variant, list: Array, words: PackedStringArray, other: String, said: String) -> Array:
	var g: Sim = app.sim
	var out := []
	for x: Array in list.slice(0, LOOKED_AT):
		var id: String = x[1]
		if float(x[0]) < FAINT or id.begins_with("X:"): continue
		var prior := log(float(x[0]) + 0.001)
		if id.length() > 2 and id[1] == ":":
			var bare := id.substr(2)
			if id[0] == "A" and other == "":
				out.append({"text": g.content["actions"][bare]["label"], "prior": prior, "reading": {}})
				continue
			var r := _reading(app, id, PackedStringArray(), other, said)
			if not r.is_empty() and id[0] == "A" and g.why_not(r["p"]) != "": prior -= CLOSED
			if not r.is_empty(): out.append({"text": ("Build: " + String(SimProjects.spec(g, bare)["title"])) if id[0] == "P" else (String(g.content["actions"][bare]["label"]) if id[0] == "A" else String(r["title"])), "prior": prior, "reading": r})
		elif g.content["levers"].has(id):
			var up := way(words, id, []) == "up"
			var title: String = g.content["levers"][id]["title"].to_lower()
			for by: int in [1, -1]:
				out.append({"text": STEPS[id][0 if by > 0 else 1] if STEPS.has(id) else ("More money for " if by > 0 else "Less money for ") + title, "prior": prior + (RULED if (by > 0) == up else -RULED), "reading": _lever(app, id, by)})
		elif g.content["measures"].has(id):
			var spec: Dictionary = g.content["measures"][id]
			var ruled := way(words, id, spec.get("against", []))
			var written := said.left(1).to_upper() + said.substr(1, 139)
			for to_way: String in ["up", "down"]:
				if not spec.has(to_way): continue
				var p := {"kind": "own", "id": id, "way": to_way, "size": size_of(words, said), "words": written + ("" if written.right(1) in [".", "!", "?"] else "."), "label": spec[to_way]["title"]}
				out.append({"text": spec[to_way]["title"], "prior": prior + (RULED if to_way == ruled else -RULED) - (CLOSED if SimOwn.blocked(g, p) != "" else 0.0), "reading": _own(app, p)})
	return out


## The readings of an order, weighed with the language model: {best, rest, lead, none}, or {} if it does not answer. `none`: nothing does what was asked.
static func weighed(app: Variant, list: Array, words: PackedStringArray, other: String, said: String) -> Dictionary:
	var options := _options(app, list, words, other, said)
	if options.is_empty(): return {"none": true, "list": [], "lead": 0.0}
	var yes: Array = ask.call("order", said, options.map(func(o: Dictionary) -> String: return o["text"]))
	if yes.size() != options.size(): return {}
	for i in options.size(): options[i]["score"] = float(options[i]["prior"]) + log((float(yes[i]) + 1e-4) / (1.0 - float(yes[i]) + 1e-4))
	options.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["score"] > b["score"])
	var nothing := NOTHING
	for x: Array in list:
		if x[1] == "X:none": nothing += float(x[0])
	var bar := log(nothing)
	return {"none": float(options[0]["score"]) < bar, "list": options, "lead": float(options[0]["score"]) - maxf(bar, float(options[1]["score"]) if options.size() > 1 else bar), "bar": bar}


const STAYS := ["alone", "unchanged", "untouched"]
const TOUCH := ["touch", "change", "alter", "do", "make", "start", "introduce"]


## "Do not cut pensions", "leave the schools alone", "keep taxes as they are": an order that changes nothing.
static func stays(words: PackedStringArray) -> bool:
	var w := Array(words)
	if w.size() < 2: return false
	var from := 2 if w[0] == "do" and w[1] == "not" or w[0] == "don" and w[1] == "t" else (1 if w[0] in ["dont", "never"] else 0)
	if from > 0 and w.size() > from and (w[from] in UP or w[from] in DOWN or w[from] in TOUCH): return true
	if w[0] == "do" and w[1] == "nothing": return true
	var text := " ".join(words)
	return w[0] in ["leave", "keep"] and (w.any(func(x: String) -> bool: return x in STAYS) or "as it is" in text or "as they are" in text or "the same" in text)


## An order to take something back: the earlier decision that is meant, turned round, or {}.
static func _undo(app: Variant, words: PackedStringArray, said: String) -> Dictionary:
	var g: Sim = app.sim
	if not Array(words).any(func(w: String) -> bool: return w in ["undo", "reverse", "revert", "revoke", "back"]): return {}
	var deeds := (SimMemory.mind(g)["deeds"] as Array).filter(func(d: Dictionary) -> bool: return d["ok"] and d["kind"] in ["lever", "own"]).slice(-8)
	deeds.reverse()
	if deeds.is_empty(): return {}
	var yes: Array = ask.call("past", said, deeds.map(func(d: Dictionary) -> String: return d["title"]))
	if yes.size() != deeds.size() or float(yes.max()) < 0.5: return {}
	var d: Dictionary = deeds[yes.find(yes.max())]
	if d["kind"] == "lever": return _lever(app, d["id"], -1 if d["way"] == "up" else 1)
	var back := "down" if d["way"] == "up" else "up"
	return _own(app, {"kind": "own", "id": d["id"], "way": back, "size": 1.0, "words": said.left(140) + "."}) if g.content["measures"][d["id"]].has(back) else {}


## All readings of a text, one for each thing asked: [{said, sure, readings: [{p, title, text, effects, area}], note, answer}, ...].
static func read(app: Variant, text: String) -> Array:
	_load()
	# A condition or a date in front makes the rest a standing instruction.
	var later := Advisor.condition(text)
	if not later.is_empty():
		var all := read(app, later["rest"])
		for r: Dictionary in all:
			if not (r["readings"] as Array).is_empty(): r["when"] = {"at": int(app.sim.s["month"]) + int(later["when"]["in"])} if later["when"].has("in") else later["when"]
		return all
	if text.strip_edges().ends_with("?") and not "?" in text.strip_edges().trim_suffix("?") and not "." in text: return [_clause(app, text.left(LETTERS))]   # one question, whatever it joins
	return clauses(text).map(func(c: String) -> Dictionary:
		var out := _clause(app, c)
		if not (out["readings"] as Array).is_empty() and out["readings"][0].has("p"): last = out["readings"][0]["p"]
		return out)


const SAYS := ["say", "tell", "announce", "declare", "promise", "pledge", "reassure", "apologise", "apologize", "thank", "warn", "assure", "congratulate", "praise", "vow", "address", "speak"]
const WARM := ["thank", "reassure", "praise", "congratulate", "friend", "friends", "friendship", "together", "proud", "hope", "peace", "understand", "welcome", "trust", "respect", "calm"]
const FIRM := ["warn", "never", "accept", "must", "tolerate", "consequences", "unacceptable", "enough", "zero", "punish", "defend", "demand"]
const SORRY := ["apologise", "apologize", "sorry", "regret", "mistake", "mistakes", "forgive"]
## Which figure people think of when they hear about a subject.
const ABOUT := {"economy": "growth", "jobs": "unemployment", "working_hours": "unemployment", "minimum_wage": "inflation", "food_prices": "inflation", "fuel_prices": "inflation", "interest": "inflation", "rent": "inflation", "spending": "balance", "income_tax": "balance", "sales_tax": "balance",
	"policing": "stability", "prisons": "stability", "emergency": "stability", "guns": "stability", "amnesty": "stability", "oversight": "integrity", "courts": "integrity", "lobbying": "integrity", "civil_service": "integrity", "liberties": "freedom", "elections": "freedom", "online": "freedom", "equality": "freedom", "investment": "growth", "tech": "growth", "business_tax": "growth", "small_business": "growth", "tourism": "growth"}


## Words meant for the public instead of an order to the administration, or {}.
static func _statement(app: Variant, said: String, words: PackedStringArray, other: String) -> Dictionary:
	var g: Sim = app.sim
	var pledge := words.has("promise") or words.has("pledge") or words.has("vow")
	if words.size() < 3 or not (words[0] in SAYS or (words[0] in ["i", "we", "publicly"] and (words[1] in SAYS or pledge))): return {}
	var tone := "plain"
	for w in words:
		if w in SORRY: tone = "sorry"
		elif w in FIRM and tone != "sorry": tone = "firm"
		elif w in WARM and tone == "plain": tone = "warm"
	var figure := ""
	for topic: String in Answers.TOPICS:
		if figure == "" and SimRival.ISSUES.has(topic) and Array(words).any(func(w: String) -> bool: return w in Answers.TOPICS[topic]): figure = topic
	if figure == "" and other == "": figure = ABOUT.get(subjects(words)[0][1], "")
	if pledge and figure == "": pledge = false
	var title := "Message to %s" % g.country_name(other) if other != "" else ("Promise: %s" % SimRival.NAMES[figure] if pledge else "Public statement" + (" on %s" % SimRival.NAMES[figure] if figure != "" else ""))
	var p := {"kind": "statement", "id": "" if other != "" else figure, "tone": tone, "target": other, "pledge": pledge and other == "", "words": said.left(1).to_upper() + said.substr(1, 199).trim_suffix(".") + ".", "label": title}
	var text: String = {"warm": "Friendly in tone.", "firm": "Firm in tone.", "sorry": "An apology.", "plain": "Neutral in tone."}[tone]
	if p["pledge"]: text += " The public will judge it in a year, by whether the figure has improved."
	elif other == "" and figure != "": text += " " + ("People worry about this now." if SimStatement.matters(g, figure) else "Few people worry about this now.")
	return {"title": title, "text": text, "p": p, "effects": SimStatement.effects(g, p), "chance": -1.0, "other": other}


const BACK := ["it", "that", "same", "this", "again"]


## A sentence that only makes sense after the one before: the same decision, larger, smaller, the other way, or for another country.
static func _follow_up(app: Variant, words: PackedStringArray, other: String, said: String) -> Dictionary:
	if last.is_empty() or words.size() > 9 or not Array(words).any(func(w: String) -> bool: return w in BACK): return {}
	if last["kind"] == "action" and other != "": return _reading(app, "A:" + String(last["id"]), words, other, said)
	if last["kind"] == "lever" and Array(words).any(func(w: String) -> bool: return w in ["opposite", "reverse", "undo", "cancel"]):
		return _lever(app, last["id"], -int(last["by"]))
	if last["kind"] == "lever" and Array(words).any(func(w: String) -> bool: return w in ["bigger", "larger", "further", "more", "stronger", "double", "faster"]):
		return {"note": "“%s” moves one step at a time. Another step can follow next month." % app.sim.content["levers"][last["id"]]["title"]}
	if last["kind"] != "own": return {}
	var p: Dictionary = last.duplicate()
	if Array(words).any(func(w: String) -> bool: return w in ["bigger", "larger", "further", "more", "stronger", "double", "faster"]): p["size"] = minf(1.5, float(p["size"]) + 0.5)
	elif Array(words).any(func(w: String) -> bool: return w in ["smaller", "less", "cautious", "softer", "careful", "halve", "weaker"]): p["size"] = maxf(0.5, float(p["size"]) - 0.5)
	elif Array(words).any(func(w: String) -> bool: return w in ["opposite", "reverse", "undo", "cancel"]):
		p["way"] = "down" if p["way"] == "up" else "up"
		if not app.sim.content["measures"][p["id"]].has(p["way"]): return {}
	else: return {}
	return _own(app, p)


static func _clause(app: Variant, said: String) -> Dictionary:
	var at := place(app, said)
	var words: PackedStringArray = at[1]
	var out := {"said": said, "sure": false, "readings": [], "note": "", "answer": {}}
	var back := Advisor.follow_up(app, said, words, at[0])
	if back.has("answer") and not (back["answer"] as Dictionary).is_empty(): return out.merged({"answer": back["answer"]}, true)
	if back.has("do"):
		var items: Array = back["do"].map(func(p: Dictionary) -> Dictionary: return known(app, p))
		if items.size() == 1: return out.merged({"sure": true, "readings": items}, true)
		return out.merged({"answer": {"title": "The plan", "text": "", "lines": [], "facts": [], "choices": items, "all": true}}, true)
	var what := Advisor.kind(said, words)
	if not what in Advisor.ORDER:
		out["answer"] = Advisor.answer(app, said, what, words, at[0])
		if not (out["answer"] as Dictionary).is_empty(): return out
	var speech := _statement(app, said, words, at[0])
	if not speech.is_empty():
		return out.merged({"sure": true, "readings": [speech]}, true)
	var again := _follow_up(app, words, at[0], said)
	if again.has("note"): return out.merged(again, true)
	if not again.is_empty():
		again["sure"] = 1.0
		return out.merged({"sure": true, "readings": [again]}, true)
	var back_to := _undo(app, words, said) if ask.is_valid() else {}
	if not back_to.is_empty(): return out.merged({"sure": true, "readings": [back_to]}, true)
	var list := subjects(words)
	for x: Array in list:
		if (x[1] == "X:refuse" and x[0] > (0.12 if _harmful(words) else 0.5)) or _cruel(words):
			out["note"] = "Your ministers will not carry out violence against people who are no threat. No law would cover it."
			return out
	if ask.is_valid():
		if stays(words): return out.merged({"note": "This leaves things as they are, so there is nothing to decide."}, true)
		var found := weighed(app, list, words, at[0], said)
		if not found.is_empty(): return _settle(out, found)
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
	var turned := _turned(app, out["readings"])
	if not turned.is_empty(): out["readings"].insert(1, turned)   # one press away, should the direction have been misread
	if (out["readings"] as Array).is_empty():
		out["note"] = "Name the country you mean." if String(list[0][1]).begins_with("A:") else "Your officials could not turn this into a measure. Try naming what should change."
		return out
	out["sure"] = float(out["readings"][0]["sure"]) >= SURE
	return out


## What the page shows for weighed readings: one, a choice of a few, or that nothing in the game does this.
static func _settle(out: Dictionary, found: Dictionary) -> Dictionary:
	var list: Array = found["list"]
	if not found["none"] and (list[0]["reading"] as Dictionary).is_empty(): return out.merged({"note": "Name the country you mean."}, true)
	var near := list.filter(func(o: Dictionary) -> bool: return not (o["reading"] as Dictionary).is_empty() and float(o["score"]) > (float(found["bar"]) - 1.5 if found["none"] else float(list[0]["score"]) - 4.0)).slice(0, 3)
	if near.is_empty(): return out.merged({"note": "No decision in this game does that."}, true)
	for o: Dictionary in near: o["reading"]["sure"] = 1.0 / (1.0 + exp(float(found.get("bar", 0.0)) - float(o["score"])))
	return out.merged({"readings": near.map(func(o: Dictionary) -> Dictionary: return o["reading"]), "sure": not found["none"] and float(found["lead"]) >= CLEAR, "none": found["none"]}, true)


const CRUEL := ["murder", "execute", "hang", "massacre", "torture", "exterminate", "genocide", "enslave", "assassinate", "slaughter", "behead", "lynch"]
const HARMS := ["kill", "gas", "shoot", "poison", "starve", "burn"]
const PEOPLE := ["people", "them", "protesters", "journalists", "opponents", "civilians", "prisoners", "minorities", "everyone", "children", "refugees", "immigrants", "migrants", "dissidents", "critics", "judges", "rivals", "opposition"]


static func _harmful(words: PackedStringArray) -> bool:
	return Array(words).any(func(w: String) -> bool: return w in CRUEL or w in HARMS or w in ["camps", "villages", "chemical", "cleansing", "ethnic", "exterminated", "killing", "dead", "death"])


## Violence the game does not play out, whatever the model makes of the sentence. To ban torture is a different matter.
static func _cruel(words: PackedStringArray) -> bool:
	if words.size() > 0 and words[0] in BAN: return false
	for w in words:
		if w in CRUEL or (w in HARMS and _next_in(words, w, PEOPLE)): return true
	return false


## The first reading in the other direction, if there is one.
static func _turned(app: Variant, readings: Array) -> Dictionary:
	if readings.is_empty() or not readings[0].has("p"): return {}
	var p: Dictionary = readings[0]["p"]
	var other := {}
	if p["kind"] == "lever": other = _lever(app, p["id"], -int(p["by"]))
	elif p["kind"] == "own" and app.sim.content["measures"][p["id"]].has("down" if p["way"] == "up" else "up"): other = _own(app, p.merged({"way": "down" if p["way"] == "up" else "up"}, true))
	return other if other.is_empty() else other.merged({"sure": 0.0})


## One subject turned into something the government can decide, or {} if it cannot.
static func _reading(app: Variant, subject: String, words: PackedStringArray, other: String, said: String) -> Dictionary:
	var g: Sim = app.sim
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
		return _lever(app, subject, 1 if way(words, subject, []) == "up" else -1)
	var spec: Dictionary = g.content["measures"].get(subject, {})
	var to_way := way(words, subject, spec.get("against", []))
	if not spec.has(to_way):
		return {}
	var words_said := said.left(1).to_upper() + said.substr(1, 139)
	return _own(app, {"kind": "own", "id": subject, "way": to_way, "size": size_of(words, said), "words": words_said + ("" if words_said.right(1) in [".", "!", "?"] else "."), "label": spec[to_way]["title"]})


## The likeliest decision in a few words, or {}. For the parts of a question.
static func order(app: Variant, said: String) -> Dictionary:
	var at := place(app, said)
	var words: PackedStringArray = at[1]
	if words.is_empty() or _cruel(words): return {}
	if ask.is_valid():
		var found := weighed(app, subjects(words).slice(0, 5), words, at[0], said)
		if not found.is_empty():
			if found["none"] or (found["list"][0]["reading"] as Dictionary).is_empty(): return {}
			return (found["list"][0]["reading"] as Dictionary).merged({"sure": 1.0 / (1.0 + exp(-float(found["lead"])))})
	for x: Array in subjects(words).slice(0, 3):
		if float(x[0]) < 0.14 or String(x[1]).begins_with("X:"): continue
		var r := _reading(app, x[1], words, at[0], said)
		if not r.is_empty(): return r.merged({"sure": x[0]})
	return {}


## The card for a decision that is known already.
static func known(app: Variant, p: Dictionary) -> Dictionary:
	var g: Sim = app.sim
	match String(p["kind"]):
		"lever": return _lever(app, p["id"], int(p["by"])).merged({"sure": 1.0, "area": g.content["levers"][p["id"]]["area"]})
		"own": return _own(app, p.duplicate()).merged({"sure": 1.0})
		"action": return _reading(app, "A:" + String(p["id"]), PackedStringArray(), p["target"], "").merged({"sure": 1.0, "area": "world"})
		"policy": return {"title": p["label"], "text": "", "p": p, "effects": SimMemory.effects_of(g, p), "chance": g.pass_chance(p["id"]), "area": g.content["policies"][p["id"]]["area"], "sure": 1.0}
	return {"title": p["label"], "text": "", "p": p, "effects": SimMemory.effects_of(g, p), "chance": 1.0, "area": "economy", "sure": 1.0}


static func _lever(app: Variant, id: String, by: int) -> Dictionary:
	var g: Sim = app.sim
	var l: Dictionary = g.content["levers"][id]
	var to := clampi(SimLevers.at(g, id) + by, -SimLevers.REACH, SimLevers.REACH)
	return {"title": "%s: one step %s" % [l["title"], "up" if by > 0 else "down"], "text": "From %s to %s." % [_lower(SimLevers.word(g, id, SimLevers.at(g, id))), _lower(SimLevers.word(g, id, to))], "p": {"kind": "lever", "id": id, "by": by, "label": SimLevers.label(g, id, to)}, "effects": SimLevers.effects(g, id, by), "chance": SimLevers.chance(g, id)}


static func _own(app: Variant, p: Dictionary) -> Dictionary:
	var g: Sim = app.sim
	var spec: Dictionary = g.content["measures"][p["id"]]
	p["label"] = spec[p["way"]]["title"]
	return {"title": p["label"], "text": {0.5: "A cautious version.", 1.0: "", 1.5: "A far-reaching version."}[p["size"]], "p": p, "effects": SimOwn.effects(g, p), "chance": SimOwn.chance(g, p), "area": spec["area"]}


static func _lower(t: String) -> String:
	return t.left(1).to_lower() + t.substr(1)


## Which of an event's own options a written answer comes closest to, or -1: by meaning, and by the words they share.
static func option(text: String, options: Array) -> int:
	var mine := meaning(text)
	var written := words_of(text)
	var best := -1
	var top := 0.5
	var second := 0.0
	for i in options.size():
		var theirs := words_of(options[i])
		var hit := 0.0
		var all := 0.0
		for w in written:
			if w.length() < 4: continue
			all += 1.0
			for t in theirs:
				if t == w or (t.length() > 4 and w.length() > 4 and t.left(5) == w.left(5)):
					hit += 1.0
					break
		var v := maxf(0.0, alike(mine, meaning(options[i]))) + (0.5 * hit / all if all > 0.0 else 0.0)
		if v > top:
			second = top if best >= 0 else 0.0
			top = v
			best = i
		else: second = maxf(second, v)
	return best if top - second > 0.04 else -1
