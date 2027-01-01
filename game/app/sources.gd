class_name Sources
extends Node
## What the advisor may look up in the outside world, and how. Experimental, off by default.
##
## data/sources.json lists the approved sources and the topics, and for each topic which sources answer it, best first. A new source or topic
## is a new entry there: the advisor finds it by its words and its example question, without a change to any code. Only a source that answers
## in a shape not met before needs a new reader below.
##
## The list is part of the game and cannot be extended by the player, a saved game or an answer. Requests are put together from it and from a
## country code. What the player writes never leaves this computer. Only reading is possible. Answers are checked before use, kept for the
## session, and never written into the simulation or a saved game: they are the real world, and the game is not.
## If no source answers, or none has the figure, that is what the player is told. A figure is never made up or taken from elsewhere.

const LIST := "res://data/sources.json"
const CODES := "res://data/codes.json"
const LIMIT := 400000        ## bytes of one answer
const WAIT := 10.0           ## seconds for one try
const TRIES := 2             ## the services are sometimes slow the first time
const PATIENCE := 30.0       ## seconds for one question, whatever number of sources it takes
const REST := 180.0          ## seconds without a request to a source that failed twice in a row
const IN_GAME := {"growth": "growth", "inflation": "inflation", "unemployment": "unemployment", "debt": "debt", "balance": "balance", "military": "milex"}   ## topics the game keeps a figure of its own for
const MONTHS := ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]

signal arrived(key: String)

var stand_in := Callable()      ## tests answer in the place of the network: url -> [result, code, text]
var proxy := []                 ## [host, port], for tests behind a proxy
var trust: TLSOptions = null    ## other certificates, for the same tests
var asked := []                 ## the sources asked since the start, in order
var clock := Callable(Time, "get_ticks_msec")
var _kept := {}                 ## "topic country": {state: found, none or failed, source, here, world}
var _under_way := {}
var _health := {}               ## source: {fails, rest, worked}
static var _list := {}
static var _codes := {}
static var _decisions := {}     ## decision: topic
static var _meant := {}         ## topic: what its example question means


static func allowed() -> bool:
	return Prefs.values["online"] == "on"


static func _load() -> void:
	if not _list.is_empty(): return
	_list = JSON.parse_string(FileAccess.get_file_as_string(LIST))
	_codes = JSON.parse_string(FileAccess.get_file_as_string(CODES))
	for t: String in _list["topics"]:
		for d: String in _list["topics"][t].get("decisions", []): _decisions[d] = t


static func sources() -> Dictionary:
	_load()
	return _list["sources"]


static func topics() -> Dictionary:
	_load()
	return _list["topics"]


# --- Which topic, and who answers it ------------------------------------------------

## The topic a question is about, or "": shared words, and how close it is in meaning to the topic's example question.
static func topic_in(text: String, words: PackedStringArray) -> String:
	_load()
	var mine := Reader.meaning(text)
	var best := ""
	var top := 0.0
	for t: String in topics():
		if not _meant.has(t): _meant[t] = Reader.meaning(_list["topics"][t]["about"])
		var shared := 0
		for w in words:
			if w in _list["topics"][t]["words"]: shared += 1
		if shared == 0: continue   # meaning alone is too loose for a claim about the real world
		var v := minf(shared, 3) * 0.5 + Reader.alike(mine, _meant[t])
		if v > top:
			top = v
			best = t
	return best


## Which published figure says something about a decision or a figure of the game.
static func topic_of(id: String) -> String:
	_load()
	return _decisions.get(id, {"integrity": "corruption", "freedom": "included", "milex": "military"}.get(id, id if topics().has(id) else ""))


## Who is asked about a topic in a country, in the order of the list. A source that has never answered a real lookup of this game (`tested` is
## empty) stays in the list, switched off: it is not asked until tests/live.gd has shown that it works.
static func who(topic: String, id: String) -> Array:
	return (topics()[topic]["from"] as Array).filter(func(f: Array) -> bool: return sources()[f[0]]["tested"] != "" and address(topic, f, id) != "")


## The address for a topic, one of its sources and a country, or "" if that source does not cover the country. Nothing else becomes part of it.
static func address(topic: String, from: Array, id: String) -> String:
	_load()
	if not topics().has(topic) or not from in topics()[topic]["from"] or not _codes.has(id): return ""
	var s: Dictionary = sources()[from[0]]
	if s.has("only") and not id in s["only"]: return ""
	var codes: Array = _codes[id]
	var area := id
	match String(s["area"]):
		"number": area = codes[1]
		"chamber": area = codes[0] if int(codes[2]) == 1 else ""
		"european": area = {"GRC": "EL"}.get(id, codes[0])
	if area == "": return ""
	if s.has("join") and s.has("world"): area += String(s["join"]) + String(s["world"])
	var now := Time.get_date_dict_from_system()
	var url: String = (s["url"] as String).replace("{code}", from[1]).replace("{area}", area).replace("{two}", codes[0]).replace("{year}", str(now["year"])).replace("{last}", str(int(now["year"]) - 1)).replace("'", "%27")
	return url if url.begins_with(s["host"]) and not "{" in url and not " " in url else ""


# --- Asking ---------------------------------------------------------------------------

func _now() -> float:
	return float(clock.call()) / 1000.0


## What is known already: {state, source, here, world}, or {} if nobody has asked yet.
func known(topic: String, id: String) -> Dictionary:
	return _kept.get("%s %s" % [topic, id], {})


func resting(source: String) -> bool:
	return _now() < float(_health.get(source, {}).get("rest", -1.0))


## How a source stands, for Settings: "works", "down", "tested" or "untested" (switched off).
func standing(source: String) -> String:
	var h: Dictionary = _health.get(source, {})
	if int(h.get("fails", 0)) > 0 or resting(source): return "down"
	if h.get("worked", false): return "works"
	return "tested" if sources()[source]["tested"] != "" else "untested"


## Looks one topic up, source after source until one has it. `arrived` follows, whatever comes of it.
func ask(topic: String, id: String) -> void:
	var key := "%s %s" % [topic, id]
	if not allowed() or not topics().has(topic) or _under_way.has(key) or known(topic, id).get("state", "") in ["found", "none"]: return
	var list := who(topic, id)
	if not list.is_empty() and list.all(func(f: Array) -> bool: return resting(f[0])):
		_kept[key] = {"state": "failed"}
		return
	_under_way[key] = true
	var started := _now()
	var out := {"state": "none"}
	for f: Array in list:
		if resting(f[0]): continue
		var url := address(topic, f, id)
		var reached := false
		for n in TRIES:
			if _now() - started > PATIENCE: break
			asked.append(f[0])
			var a: Array = await _fetch(url, sources()[f[0]])
			if not allowed():   # switched off in the meantime: nothing that arrives is used
				_under_way.erase(key)
				return
			if int(a[0]) != HTTPRequest.RESULT_SUCCESS or int(a[1]) >= 500 or int(a[1]) in [403, 429]: continue
			reached = true
			var got := read(a[2], topic, f, id) if int(a[1]) == 200 else {}
			if not got.is_empty(): out = got.merged({"state": "found", "source": f[0], "note": f[2].get("note", "") if f.size() > 2 else ""})
			break
		var h: Dictionary = _health.get_or_add(f[0], {"fails": 0, "rest": -1.0, "worked": false})
		h["fails"] = 0 if reached else int(h["fails"]) + 1
		if int(h["fails"]) >= 2: h["rest"] = _now() + REST
		if out["state"] == "found":
			h["worked"] = true
			break
		if not reached: out["state"] = "failed"
		if _now() - started > PATIENCE: break
	_under_way.erase(key)
	_kept[key] = out
	arrived.emit(key)


func _fetch(url: String, source: Dictionary) -> Array:
	if not url.begins_with("https://") or not url.begins_with(source["host"]): return [HTTPRequest.RESULT_CANT_CONNECT, 0, ""]
	if stand_in.is_valid():
		await get_tree().process_frame
		return stand_in.call(url)
	var r := HTTPRequest.new()
	r.timeout = WAIT
	r.body_size_limit = LIMIT
	r.max_redirects = 0
	if trust != null: r.set_tls_options(trust)
	if proxy.size() == 2: r.set_https_proxy(proxy[0], proxy[1])
	add_child(r)
	var out := [HTTPRequest.RESULT_CANT_CONNECT, 0, ""]
	if r.request(url, ["Accept: " + String(source["accept"])], HTTPClient.METHOD_GET) == OK:
		var a: Array = await r.request_completed
		out = [a[0], a[1], (a[3] as PackedByteArray).get_string_from_utf8()]
	r.queue_free()
	return out


# --- Reading and checking --------------------------------------------------------------

## {here: {v or fact, date}, world: {v, date} or {}} from an answer, or {} if it holds anything but sane figures for this topic and country.
static func read(text: String, topic: String, from: Array, id: String) -> Dictionary:
	_load()
	var s: Dictionary = sources()[from[0]]
	var home: String = {"number": _codes[id][1], "european": {"GRC": "EL"}.get(id, _codes[id][0]), "none": ""}.get(s["area"], id)
	var rows := []   # [[area, date, value], ...]
	match String(s["reads"]):
		"table": rows = _table(text, s["columns"], from[2] if from.size() > 2 else {})
		"rows": rows = _rows(text, s["path"], s["columns"])
		"years": rows = _years(text, from[1], [home, s.get("world", "")])
		"record": return _record(text, topic, from[1], id)
		"count":
			var d: Variant = _json(text)
			if d is Dictionary and d.get("count") is float: rows = [["", str(int(Time.get_date_dict_from_system()["year"])), d["count"]]]
	var out := {}
	for who_of: Array in [["here", home], ["world", s.get("world", "-")]]:
		var best := {}
		for r: Array in rows:
			if r[0] != who_of[1]: continue
			var one := _sane(r[2], r[1], topic)
			if not one.is_empty() and (best.is_empty() or one["at"] > best["at"]): best = one
		out[who_of[0]] = best
	return out if not (out["here"] as Dictionary).is_empty() else {}


## Comma-separated values with a line of names on top. Broken down in many ways, as official tables are: a column either holds the wanted group, or the total.
static func _table(text: String, columns: Array, pick: Dictionary) -> Array:
	var lines := text.strip_edges().split("\n")
	if lines.size() < 2 or lines.size() > 5000: return []
	var names := _cells(lines[0])
	var at: Array = columns.map(func(c: String) -> int: return names.find(c))
	if -1 in at: return []
	var groups := []
	for i in names.size():
		if names[i] in GROUPS: groups.append(i)
	var out := []
	for l in lines.slice(1):
		var c := _cells(l)
		if c.size() != names.size(): continue
		var fits := true
		for i: int in groups:
			if c[i] != String(pick.get(names[i], "_T")) and pick.get(names[i], "") != "*": fits = false
		if fits: out.append([c[at[0]], c[at[1]], c[at[2]]])
	return out


const GROUPS := ["SEX", "AGE", "URBANISATION", "INCOME_WEALTH_QUANTILE", "EDUCATION_LEV", "OCCUPATION", "CUST_BREAKDOWN", "COMPOSITE_BREAKDOWN", "DISABILITY_STATUS", "ACTIVITY", "PRODUCT"]


static func _cells(line: String) -> PackedStringArray:
	var out := PackedStringArray()
	var cell := ""
	var quoted := false
	for ch in line.strip_edges():
		if ch == "\"": quoted = not quoted
		elif ch == "," and not quoted:
			out.append(cell)
			cell = ""
		else: cell += ch
	out.append(cell)
	return out


static func _json(text: String) -> Variant:
	var j := JSON.new()
	return j.data if j.parse(text) == OK else null


## A list of records somewhere inside an answer. An empty name for the country means that the source knows only one.
static func _rows(text: String, path: Array, columns: Array) -> Array:
	var d: Variant = _json(text)
	for step: Variant in path:
		if d is Array and step is float and int(step) < (d as Array).size(): d = d[int(step)]
		elif d is Dictionary and step is String: d = d.get(step)
		else: return []
	var out := []
	if d is Array:
		for x: Variant in (d as Array).slice(0, 2000):
			if x is Dictionary: out.append(["" if columns[0] == "" else str(x.get(columns[0], "-")), x.get(columns[1]), x.get(columns[2])])
	return out


## {values: {code: {country: {year: value}}}}, with years ahead that are left out.
static func _years(text: String, code: String, areas: Array) -> Array:
	var d: Variant = _json(text)
	for step: String in ["values", code]:
		if not d is Dictionary: return []
		d = d.get(step)
	var out := []
	if not d is Dictionary: return out
	var now := int(Time.get_date_dict_from_system()["year"])
	for a: String in areas:
		if d.get(a) is Dictionary:
			for y: Variant in d[a]:
				if str(y).is_valid_int() and int(str(y)) < now: out.append([a, str(y), d[a][y]])
	return out


## One entry of Parline: a figure, or a fact that has a sentence of its own in the list. Words from the answer itself are never shown.
static func _record(text: String, topic: String, code: String, id: String) -> Dictionary:
	var d: Variant = _json(text)
	var expected := code.get_slice("?", 0).get_slice("/", 1).replace("{area}", _codes[id][0]).replace("{two}", _codes[id][0])
	var field := code.get_slice("fields=", 1)
	if not (d is Dictionary) or not (d.get("data") is Dictionary) or str(d["data"].get("id", "")) != expected or not (d["data"].get("attributes") is Dictionary): return {}
	var entry: Variant = d["data"]["attributes"].get(field)
	if entry is Array:
		var late: Variant = null
		for x: Variant in entry:
			if x is Dictionary and x.get("value") != null and (late == null or str(x.get("date_from", "")) >= str(late.get("date_from", ""))): late = x
		entry = late
	if not (entry is Dictionary): return {}
	var v: Variant = entry.get("value")
	var facts: Dictionary = topics()[topic].get("facts", {})
	if facts.is_empty():
		var one := _sane(v, str(entry.get("date_from", "")).left(4), topic)
		return {} if one.is_empty() else {"here": one, "world": {}}
	var which := ""
	var when := ""
	if v is bool: which = "true" if v else "false"
	elif v is Dictionary and v.get("term") is String: which = v["term"]
	elif v is Dictionary and v.get("from") is String:
		when = _date(str(v["from"]).left(10))
		if when != "": which = "date"
	return {"here": {"fact": which, "date": when}, "world": {}} if facts.has(which) else {}


## "2024", "November 2026", or "" if it is no date of the recent past.
static func _date(t: String) -> String:
	if RegEx.create_from_string("^\\d{4}(-\\d\\d(-\\d\\d)?|-Q\\d)?$").search(t) == null: return ""
	var year := t.left(4)
	if not year.is_valid_int() or int(year) < 1960 or int(year) > int(Time.get_date_dict_from_system()["year"]) + 1: return ""
	if t.length() == 4: return year
	var month := t.substr(5, 2)
	return "%s %s" % [MONTHS[int(month) - 1], year] if t[4] == "-" and month.is_valid_int() and int(month) >= 1 and int(month) <= 12 else year


static func _sane(v: Variant, date: Variant, topic: String) -> Dictionary:
	if v is String and (v as String).is_valid_float() and (v as String) != "": v = float(v)
	if date is float: date = str(int(date))
	if not (v is float) or not is_finite(v) or not (date is String): return {}
	var when := _date(date)
	var span: Array = topics()[topic]["range"]
	return {} if when == "" or v < float(span[0]) or v > float(span[1]) else {"v": v, "date": when, "at": date}


# --- Use in an answer -------------------------------------------------------------------

static func title(topic: String) -> String:
	return topics()[topic]["title"]


static func worded(topic: String, v: float) -> String:
	var unit: String = topics()[topic]["unit"]
	match unit:
		" dollars": return "$%.1f trillion" % (v / 1e12) if v >= 1e12 else "$" + SimText.number(v, 0)
		" people", " years": return (SimText.number(v, 0) if unit == " people" or v == roundf(v) else Fmt.num(v)) + unit
		" percent", " percent of GDP": return Fmt.num(v) + unit.replace(" percent", "%")
	return (SimText.number(v, 0) if v >= 100.0 or (v == roundf(v) and v >= 10.0) else Fmt.num(v)) + unit


## What the published figures say, in sentences: the country, the world, and what that means for a decision to do more or less of it.
## Where they meet the game's own numbers, the sentence says which is which.
static func sentences(g: Sim, topic: String, id: String, got: Dictionary, way := "") -> Array:
	var spec: Dictionary = topics()[topic]
	var here: Dictionary = got["here"]
	var world: Dictionary = got.get("world", {})
	var land := g.country_name(id)
	if here.has("fact"): return [String(spec["facts"][here["fact"]]).format({"country": SimText.tidy(land), "date": here["date"]})]
	var out := ["%s in %s: %s (%s)." % [spec["title"], land, worded(topic, here["v"]), here["date"]]]
	if got.get("note", "") != "": out.append(got["note"])
	if not world.is_empty() and not spec["unit"] in [" people", " dollars"]:
		var gap := float(here["v"]) - float(world["v"])
		var near := absf(gap) < maxf(absf(float(world["v"])) * 0.08, 0.1)
		var good := int(spec["better"])
		out.append("The world average is %s (%s)." % [worded(topic, world["v"]), world["date"]])
		if way != "" and good == 0:
			if way == "up": out.append("That is close to the average, so the real country gives no reason to go further or to stop." if near else ("It is already above the average, so there is less to gain from more." if gap > 0.0 else "It is below the average, so there would be room for more."))
			else: out.append("It is above the average, so there would be room for less." if gap > 0.0 and not near else "It is not above the average, so less would take it further from what others do.")
		elif way != "": out.append("The real country is where most others are." if near else ("The real country does better than most here, so the matter is less pressing there." if gap * good > 0.0 else "The real country does worse than most here, so the matter is a real one."))
	if IN_GAME.has(topic) and g.s["c"].has(id):
		out.append("In your game it stands at %s. The game started from real figures and has gone its own way since January 2026." % Fmt.metric(IN_GAME[topic], g.s["c"][id][IN_GAME[topic]]))
	return out


## Where a figure comes from, in one line.
static func credit(topic: String, source: String) -> String:
	var s: Dictionary = sources()[source]
	var by: String = topics()[topic].get("by", "")
	return "%s, %s%s. %s." % [s["name"], s["set"], "" if by == "" or by == s["name"] else ". Figures collected by: " + by, s["terms"]]


## The part of an answer that comes from outside. It fills itself when the figures arrive, and says so plainly if they do not.
class Card extends VBoxContainer:
	var _app: Main
	var _topic: String
	var _id: String
	var _way: String
	var _said := UI.text("", "Body")
	var _credit := UI.text("", "Caption", "secondary")

	func _init(app: Main, topic: String, id: String, way := "") -> void:
		_app = app
		_topic = topic
		_id = id
		_way = way
		add_theme_constant_override("separation", int(UI.S2))
		add_child(UI.hbox(UI.S2, [UI.glyph("globe", 16, "secondary"), UI.text("In the Real World, Not in Your Game", "Headline")]))
		add_child(_said)
		add_child(_credit)

	func _ready() -> void:
		_app.sources.arrived.connect(_on_arrived)
		_app.sources.ask(_topic, _id)
		show_what_is_known()

	func _on_arrived(_key: String) -> void:
		show_what_is_known()

	func show_what_is_known() -> void:
		var got: Dictionary = _app.sources.known(_topic, _id)
		var land := _app.sim.country_name(_id)
		var subject: String = Sources.title(_topic).left(1).to_lower() + Sources.title(_topic).substr(1)
		_credit.text = ""
		match String(got.get("state", "")):
			"found":
				_said.text = SimText.tidy(" ".join(Sources.sentences(_app.sim, _topic, _id, got, _way)))
				_credit.text = "%s For context only: it changes nothing in your game." % Sources.credit(_topic, got["source"])
			"none": _said.text = SimText.tidy("The approved sources have no usable figure for %s: %s." % [land, subject])
			"failed": _said.text = SimText.tidy("No approved source could be reached, so there is no published figure to show for %s: %s. Everything else here comes from your game." % [land, subject])
			_:
				var list := Sources.who(_topic, _id)
				_said.text = "The approved sources do not cover this country." if list.is_empty() else "Asking: %s." % Sources.sources()[list[0][0]]["name"]
