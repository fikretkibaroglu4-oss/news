class_name StartPanel
extends VBoxContainer
## First screen: pick a country on the globe or here, press one button, govern.

var app: Main
var find := LineEdit.new()
var results := UI.vbox(UI.S3)


func _init(main: Main) -> void:
	app = main
	size_flags_horizontal = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", UI.S4)
	if Main.REGIONS.has(app.view_id):
		add_child(Panels.region(Main.REGIONS[app.view_id]))
	elif app.view_id != "":
		_place(app.view_id)
	else:
		_welcome()


func focus_search() -> void:
	if find.is_inside_tree():
		find.grab_focus()
	else:
		app.go_back()
		(app._insp_body.get_child(0) as StartPanel).focus_search()


func _welcome() -> void:
	add_child(UI.vbox(1, [UI.text("Choose a Country", "LargeTitle"), UI.text("Spin the globe, or search all 196.", "Reading", "secondary")]))
	SearchPanel.style(find, "Countries and capitals")
	find.text_changed.connect(func(_t: String) -> void: fill())
	find.text_submitted.connect(func(t: String) -> void:
		var m := app.matches(t, 1)
		if t.strip_edges() != "" and not m.is_empty(): app.open_country(m[0]))
	add_child(find)
	add_child(results)
	fill()


func fill() -> void:
	for k in results.get_children():
		results.remove_child(k)
		k.queue_free()
	if find.text.strip_edges() != "":
		var hits := app.matches(find.text, 8)
		results.add_child(Panels.places(app, hits) if not hits.is_empty() else UI.text("No country matches “%s”." % find.text, "Body", "secondary"))
		return
	if FileAccess.file_exists(GameFiles.autosave_path):
		var head := Saves.peek(GameFiles.autosave_path)
		if not head.is_empty():
			var b := UI.button("Continue %s, %s" % [head["meta"]["country"], head["meta"]["date"]], "Prominent")
			b.custom_minimum_size.y = 40
			b.pressed.connect(func() -> void: GameFiles.resume(app, GameFiles.autosave_path))
			results.add_child(b)
			b.ready.connect(func() -> void: b.grab_focus())
	results.add_child(Rows.section("Places to Start"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", UI.S2)
	grid.add_theme_constant_override("v_separation", UI.S2)
	for row: Array in suggestions():
		grid.add_child(_tile(row[0], row[1]))
	results.add_child(grid)
	var best: Array = Prefs.values["best"]
	if not best.is_empty():
		results.add_child(Rows.section("Your Best Governments"))
		results.add_child(Rows.list(best.slice(0, 3).map(func(b: Array) -> Control: return UI.hbox(UI.S3, [UI.vbox(1, [UI.text(SimLegacy.rank(int(b[0])), "Headline"), UI.text("%s, until %s" % [b[1], b[3]], "Callout", "secondary")]), UI.text("%d points" % int(b[0]), "Body", "secondary", false)]))))
	results.add_child(Rows.Disclosure.new("All Countries", "all", func() -> Control: return Panels.places(app, app.matches("", 196))))


## Six different starts, found in the figures rather than chosen by taste: [what stands out, id].
func suggestions() -> Array:
	var out := []
	var used := {}
	for spec: Array in [["Largest economy", "gdp", 1.0], ["Most people", "pop", 1.0], ["Fastest growth", "growth", 1.0], ["Highest public debt", "debt", 1.0],
			["Highest inflation", "inflation", 1.0], ["Most stable", "stability", 1.0]]:
		var best := ""
		for id: String in app.names:
			var s: Dictionary = app.sim.data[id]["start"]
			var f: Array = app.map.index["countries"][id]["frame"]
			if f[3] - f[1] < 2.0: continue   # too small to make a picture of
			if not used.has(id) and (spec[1] in ["pop", "gdp"] or float(s["gdp"]) > 20.0) and (best == "" or float(s[spec[1]]) * float(spec[2]) > float(app.sim.data[best]["start"][spec[1]]) * float(spec[2])):
				best = id
		if best != "":
			used[best] = true
			out.append([spec[0], best])
	return out


func _tile(reason: String, id: String) -> Button:
	var b := Rows.Cell.new(UI.vbox(0, [Cover.new(id, 0.0, 84.0, 14.0).flat_bottom(), UI.pad(UI.vbox(1, [UI.hbox(6, [Flag.new(id, 12.0), UI.text(app.names[id], "Headline")]), UI.text(reason, "Callout", "secondary")]), 12, 9, 8, 10)]), "Story", 0, 0)
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.accessibility_name = "%s, %s" % [app.names[id], reason.to_lower()]
	b.pressed.connect(func() -> void: app.open_country(id))
	return b


func _place(id: String) -> void:
	var d: Dictionary = app.sim.data[id]
	add_child(Panels.header(d["name"], d["official"] if String(d.get("official", d["name"])) != String(d["name"]) else "", UI.hbox(0, [UI.text("Country · ", "Body", "label", false), UI.text(d["region"], "Body", "accent_text", false)]), id))
	var go := UI.button("Govern %s" % app.sim.country_name(id), "Prominent")
	go.custom_minimum_size.y = 40
	go.clip_text = true
	go.pressed.connect(func() -> void: app.start_game(id))
	go.ready.connect(func() -> void: go.grab_focus())
	add_child(go)
	add_child(Rows.strip([["People", Fmt.people(d["start"]["pop"])], ["Economy", Fmt.money(d["start"]["gdp"])], ["Growth", Fmt.metric("growth", d["start"]["growth"])]]))
	if app.facts:
		add_child(Rows.section("At the Start of 2026"))
		add_child(Panels.facts(app, id))
