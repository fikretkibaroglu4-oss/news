class_name Content
extends RefCounted
## Loads authored content. Country facts are loaded separately by CountryData.


static func read_json(path: String) -> Variant:
	var j := JSON.new()
	var err := j.parse(FileAccess.get_file_as_string(path))
	assert(err == OK, "%s: line %d: %s" % [path, j.get_error_line(), j.get_error_message()])
	return j.data


static func load_all() -> Dictionary:
	var events: Dictionary = read_json("res://data/content/events_home.json")
	events.merge(read_json("res://data/content/events_world.json"))
	events.merge(read_json("res://data/content/events_calendar.json"))
	return {"events": events, "policies": read_json("res://data/content/policies.json"), "actions": read_json("res://data/content/actions.json"), "levers": read_json("res://data/content/levers.json"), "blocs": {}, "wars": []}
