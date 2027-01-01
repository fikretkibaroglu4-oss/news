class_name MapModes
extends RefCounted
## What the map shows: plain terrain, or countries tinted by relations, ties, growth or stability.

const NAMES := ["Map", "Relations", "Growth", "Stability", "Ties"]


## The closest tie, or the worst, between you and a country: [words, place on the colour scale].
static func tie(g: Sim, id: String) -> Array:
	var pid: String = g.s["player"]
	if id in g.at_war(pid): return ["At war with you", -1.0]
	var by := g.sanctions_by(pid, id)
	if by != "": return ["Under your sanctions" if by == pid else "Has sanctions against you", -0.5]
	if g.allied(pid, id): return ["Bound to defend you", 1.0]
	if g.has_link("trade", pid, id) or SimMinds._same_market(g, pid, id): return ["Trade agreement", 0.45]
	return ["", 0.0]


## What pointing at a country tells: how you stand, its size, and what it is going through.
static func about(app: Main, id: String) -> String:
	if Main.REGIONS.has(id) or app.view == "start" or app.sim.s.is_empty(): return word(app, id)
	var g := app.sim
	var c: Dictionary = g.s["c"][id]
	var first := word(app, id)
	var bond: String = "" if id == g.s["player"] else tie(g, id)[0]
	if bond != "" and bond != first: first += ", " + bond.to_lower()
	var lines := [first, "%s people, economy of %s" % [Fmt.people(float(c["pop"])), Fmt.money(float(c["gdp"]))]]
	var foes := g.at_war(id).filter(func(f: String) -> bool: return f != g.s["player"])
	if not foes.is_empty(): lines.append("At war with %s" % ", ".join(foes.map(func(f: String) -> String: return g.country_name(f))))
	if float(c["growth"]) < 0.0: lines.append("Economy shrinking")
	elif float(c["stability"]) < 20.0: lines.append("Close to collapse")
	return "\n".join(lines)


static func _value(app: Main, id: String) -> float:
	match app.shown_mode():
		1: return app.sim.rel(app.sim.s["player"], id) / 70.0
		2: return float(app.sim.s["c"][id]["growth"]) / 6.0
		4: return tie(app.sim, id)[1]
	return (float(app.sim.s["c"][id]["stability"]) - 50.0) / 45.0


static func word(app: Main, id: String) -> String:
	if Main.REGIONS.has(id):
		return "Not playable"
	if app.view == "start" or app.sim.s.is_empty():
		return ""
	match app.shown_mode():
		0, 1: return "Your country" if id == app.sim.s["player"] else app.sim.relation_word(app.sim.rel(app.sim.s["player"], id))
		4: return "Your country" if id == app.sim.s["player"] else str(tie(app.sim, id)[0]) if tie(app.sim, id)[0] != "" else "No special tie"
		2: return "Growth " + Fmt.metric("growth", app.sim.s["c"][id]["growth"])
	return "Stability " + Fmt.metric("stability", app.sim.s["c"][id]["stability"])


static func paint(app: Main) -> void:
	var out := {}
	for id: String in app.names:
		if app.view == "start":
			break
		if app.shown_mode() == 0 or (id == app.sim.s["player"] and app.shown_mode() in [1, 4]):
			if id == app.sim.s["player"]:
				out[id] = Color(UI.c("accent"), 0.16 if app.shown_mode() == 0 else 0.7)
			continue
		var v := clampf(_value(app, id), -1.0, 1.0)
		out[id] = Color(UI.c("mid").lerp(UI.c("high") if v > 0 else UI.c("low"), pow(absf(v), 0.8)), 0.66)
	app.map.paint(out)
	if app.view != "start":
		app.map.set_home(app.sim.s["player"])
		app.map.wars = (app.sim.s["wars"] as Array).map(func(w: Dictionary) -> Array: return [w["a"], w["b"]])
		# What the player has started, built, won and lost has a place on the map: [longitude, latitude, icon, colour role].
		var g := app.sim
		var marks := []
		for b: Dictionary in g.s["built"]: marks.append([b["site"][1], b["site"][2], SimProjects.spec(g, b["id"])["icon"], "good"])
		for p: Dictionary in g.s["projects"]: marks.append([p["site"][1], p["site"][2], "hammer", "accent_text"])
		for h: Dictionary in g.s["held"]: marks.append([h["site"][1], h["site"][2], "flag", "good" if h["by"] == g.s["player"] else "bad"])
		for w: Dictionary in g.s["wars"]:
			if not g.s["player"] in [w["a"], w["b"]]: continue
			var gone := SimWar.fallen(g, w)
			for c: Array in gone["cities"]: marks.append([c[1], c[2], "flag", "good" if gone["by"] == g.s["player"] else "bad"])
		app.map.marks = marks
	else:
		app.map.marks = []


static func fill_legend(app: Main, box: Container) -> void:
	for k in box.get_children():
		box.remove_child(k)
		k.queue_free()
	if app.view == "start" or app.shown_mode() == 0:
		return
	var ends: Array = [["Hostile", "Allied"], ["Shrinking", "Booming"], ["Fragile", "Firm"], ["War", "Alliance"]][app.shown_mode() - 1]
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
