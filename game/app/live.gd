class_name Live
extends Node
## Experimental and off by default: the latest published figures for the player's country, from the World Bank. Only when the player asks.
## The request holds a country code and an indicator, nothing else. What comes back is shown and kept in the saved game. It never changes the simulation.

const HOST := "https://api.worldbank.org"
const WANTED := {"growth": "NY.GDP.MKTP.KD.ZG", "inflation": "FP.CPI.TOTL.ZG", "unemployment": "SL.UEM.TOTL.ZS"}
const LIMIT := 65536

signal done(text: String)

var proxy := []                 ## [host, port], for tests behind a proxy
var trust: TLSOptions = null    ## other certificates, for the same tests
var busy := false


static func allowed() -> bool:
	return Prefs.values["online"] == "on"


func fetch(sim: Sim) -> void:
	if busy or not allowed(): return
	busy = true
	var id: String = sim.s["player"]
	var got := {}
	for m: String in WANTED:
		var row := await _one(id, WANTED[m])
		if not row.is_empty(): got[m] = row
	busy = false
	if got.is_empty():
		done.emit("No figures could be read. The game goes on with its own.")
		return
	if sim.s["player"] == id: sim.s["live"] = {"id": id, "figures": got, "read": Time.get_date_string_from_system(true)}
	done.emit("")


func _one(id: String, indicator: String) -> Dictionary:
	var r := HTTPRequest.new()
	r.timeout = 8.0
	r.body_size_limit = LIMIT
	r.max_redirects = 0
	if trust != null: r.set_tls_options(trust)
	if proxy.size() == 2: r.set_https_proxy(proxy[0], proxy[1])
	add_child(r)
	var out := {}
	if r.request("%s/v2/country/%s/indicator/%s?format=json&mrnev=1" % [HOST, id, indicator]) == OK:
		var a: Array = await r.request_completed
		if a[0] == HTTPRequest.RESULT_SUCCESS and a[1] == 200: out = read((a[3] as PackedByteArray).get_string_from_utf8(), id)
	r.queue_free()
	return out


## {v, date} from an answer, or {} if it is anything but one sane figure for this country.
static func read(text: String, id: String) -> Dictionary:
	var j := JSON.new()
	if j.parse(text) != OK or not (j.data is Array) or (j.data as Array).size() < 2 or not (j.data[1] is Array) or (j.data[1] as Array).is_empty(): return {}
	var row: Variant = j.data[1][0]
	if not (row is Dictionary) or row.get("countryiso3code", "") != id or not (row.get("value") is float) or not (row.get("date") is String): return {}
	var v := float(row["value"])
	var date: String = row["date"]
	return {"v": v, "date": date} if is_finite(v) and absf(v) < 10000.0 and date.length() == 4 and date.is_valid_int() else {}
