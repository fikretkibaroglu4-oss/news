class_name MapModes
extends RefCounted
## What the map shows: plain terrain, or countries tinted by relations, growth or stability.

const NAMES := ["Map", "Relations", "Growth", "Stability"]


static func _value(app: Main, id: String) -> float:
	match app.shown_mode():
		1: return app.sim.rel(app.sim.s["player"], id) / 70.0
		2: return (float(app.sim.s["c"][id]["growth"]) - 2.0) / 5.0
	return (float(app.sim.s["c"][id]["stability"]) - 50.0) / 45.0


static func word(app: Main, id: String) -> String:
	if Main.REGIONS.has(id):
		return "Not playable"
	if app.view == "start" or app.sim.s.is_empty():
		return ""
	match app.shown_mode():
		0, 1: return "Your country" if id == app.sim.s["player"] else app.sim.relation_word(app.sim.rel(app.sim.s["player"], id))
		2: return "Growth " + Fmt.metric("growth", app.sim.s["c"][id]["growth"])
	return "Stability " + Fmt.metric("stability", app.sim.s["c"][id]["stability"])


static func paint(app: Main) -> void:
	var out := {}
	for id: String in app.names:
		if app.view == "start":
			break
		if app.shown_mode() == 0 or (id == app.sim.s["player"] and app.shown_mode() == 1):
			if id == app.sim.s["player"]:
				out[id] = Color(UI.c("accent"), 0.16 if app.shown_mode() == 0 else 0.7)
			continue
		var v := clampf(_value(app, id), -1.0, 1.0)
		out[id] = Color(UI.c("mid").lerp(UI.c("high") if v > 0 else UI.c("low"), pow(absf(v), 0.8)), 0.66)
	app.map.paint(out)
	if app.view != "start":
		app.map.set_home(app.sim.s["player"])
		app.map.wars = (app.sim.s["wars"] as Array).map(func(w: Dictionary) -> Array: return [w["a"], w["b"]])


static func fill_legend(app: Main, box: Container) -> void:
	for k in box.get_children():
		box.remove_child(k)
		k.queue_free()
	if app.view == "start" or app.shown_mode() == 0:
		return
	var ends: Array = [["Hostile", "Allied"], ["Shrinking", "Booming"], ["Fragile", "Firm"]][app.shown_mode() - 1]
	box.add_child(UI.pad(UI.hbox(UI.S2, [UI.text(NAMES[app.shown_mode()], "Headline", "label", false), UI.text(ends[0], "Callout", "secondary", false), Ramp.new(), UI.text(ends[1], "Callout", "secondary", false)]), 14, 8, 14, 8))


class Ramp extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(88, 8)
		size_flags_vertical = SIZE_SHRINK_CENTER
		mouse_filter = MOUSE_FILTER_IGNORE
	func _draw() -> void:
		for i in 7:
			var v := (i - 3) / 3.0
			draw_rect(Rect2(i * size.x / 7.0, 0, size.x / 7.0 - 1, size.y), UI.c("mid").lerp(UI.c("high") if v > 0 else UI.c("low"), pow(absf(v), 0.8)))
