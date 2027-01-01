class_name CountryData
extends RefCounted
## Real country facts with provenance, produced by tools/data. Every fact is
## {v, source, date, status}, status being "verified", "estimated" or "missing".

const PATH := "res://data/countries.json"

var countries: Dictionary
var sources: Dictionary
var retrieved := ""


static func available() -> bool:
	return FileAccess.file_exists(PATH)


static func load_file() -> CountryData:
	var d := CountryData.new()
	var raw: Dictionary = Content.read_json(PATH)
	d.countries = raw["countries"]
	d.sources = raw["sources"]
	d.retrieved = raw["retrieved"]
	return d


func fact(id: String, k: String) -> Dictionary:
	return countries[id].get("facts", {}).get(k, {"v": null, "status": "missing"})


func source_text(f: Dictionary) -> String:
	if f.get("status", "missing") == "missing":
		return "Missing: no published value found"
	var src: Dictionary = sources.get(f.get("source", ""), {})
	return "%s, %s, %s" % [src.get("short", "Unknown source"), f.get("date", "undated"), f["status"]]


## Engine content plus the world setup that comes from data: organisations and ongoing wars.
func content() -> Dictionary:
	var c := Content.load_all()
	var world: Dictionary = Content.read_json("res://data/world.json")
	c["blocs"] = world["blocs"]
	c["wars"] = world["wars"]
	return c


## [label, formatted value, provenance line] for the country inspector.
func rows(id: String) -> Array:
	var out := []
	for spec: Array in [["Head of state", "head_of_state"], ["Head of government", "head_of_government"], ["Capital", "capital"], ["Population", "population"], ["GDP", "gdp"], ["Growth", "growth"],
			["Inflation", "inflation"], ["Unemployment", "unemployment"], ["Public debt", "debt"], ["Budget balance", "balance"], ["Defence spending", "milex"]]:
		var f := fact(id, spec[1])
		var v: Variant = f.get("v")
		var t := "Missing"
		if v != null:
			match spec[1]:
				"population": t = Fmt.people(float(v))
				"gdp": t = Fmt.money(float(v))
				"head_of_state", "head_of_government", "capital": t = String(v)
				_: t = Fmt.metric(spec[1], float(v))
		out.append([spec[0], t, source_text(f)])
	return out
