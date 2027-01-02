class_name CoreTables
extends RefCounted
## What is read once and never changes: the start of every country with sources, links, acts.

const DIR := "res://core/data/"
static var acts: Dictionary = _read("acts.json")
static var links: Dictionary = _read("links.json")
static var conds: PackedStringArray = PackedStringArray(links["conditions"].keys())


static func _read(name: String) -> Dictionary: return _read_any(DIR + name)
static func _read_any(path: String) -> Dictionary: return JSON.parse_string(FileAccess.get_file_as_string(path))


static func start(path := DIR + "start.json") -> Dictionary:
	return _read_any(path)


static var _plus := _each("plus", 0.0)
static var _least := _each("least", 0.01)
static var _of := _each("of", 100.0)
static var _kind := _each("kind", "log")
static func _each(what: String, other: Variant) -> Array:
	return Array(conds).map(func(c: String) -> Variant: return links["conditions"][c].get(what, other))


## From the scale on which causes add up (log, log-odds, index) to what people read.
static func from_z(c: int, z: float) -> float:
	match _kind[c]:
		"log": return exp(z) - _plus[c]
		"share": return _of[c] / (1.0 + exp(-z))
	return z


static func to_z(name: String, v: float) -> float:
	var c := conds.find(name)
	match _kind[c]:
		"log": return log(maxf(_least[c], v + _plus[c]))
		"share": var q := clampf(v / float(_of[c]), 0.001, 0.999); return log(q / (1.0 - q))
	return v
