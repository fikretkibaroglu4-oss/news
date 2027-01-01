class_name Prefs
extends RefCounted
## Settings the person chose. "auto" follows the operating system.

const PATH := "user://settings.cfg"
static var values := {"appearance": "auto", "text_size": 1.0, "motion": "auto", "transparency": "auto", "contrast": "auto", "sound": "on", "online": "off", "mind": "on", "currency": "USD", "best": [], "sidebar": true, "inspector": true, "window": []}


static func load_file() -> void:
	var f := ConfigFile.new()
	if f.load(PATH) == OK:
		for k: String in values:
			values[k] = f.get_value("ui", k, values[k])


static func put(k: String, v: Variant) -> void:
	values[k] = v
	var f := ConfigFile.new()
	for n: String in values:
		f.set_value("ui", n, values[n])
	f.save(PATH)


static func apply() -> void:
	SimText.cash = func(dollars: float) -> String: return Fmt.per_person(dollars)
	Fmt.currency = values["currency"] if Fmt.currencies["currencies"].has(values["currency"]) else "USD"
	UI.dark = DisplayServer.is_dark_mode() if values["appearance"] == "auto" and DisplayServer.is_dark_mode_supported() else values["appearance"] == "dark"
	UI.reduce_motion = values["motion"] == "on" or (values["motion"] == "auto" and DisplayServer.accessibility_should_reduce_animation() == 1)
	UI.reduce_transparency = values["transparency"] == "on" or (values["transparency"] == "auto" and DisplayServer.accessibility_should_reduce_transparency() == 1)
	UI.contrast = values["contrast"] == "on" or (values["contrast"] == "auto" and DisplayServer.accessibility_should_increase_contrast() == 1)
