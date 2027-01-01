class_name StartPanel
extends VBoxContainer
## First screen: pick a country, press one button, govern.

var app: Main
var list := UI.vbox(0)
var find := LineEdit.new()


func _init(main: Main) -> void:
	app = main
	size_flags_horizontal = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", UI.S4)
	add_child(UI.vbox(UI.S1, [UI.text("Choose a country", "LargeTitle"), UI.text("Click the map or search.", "Reading", "secondary")]))
	var chosen := app.view_id
	if Main.REGIONS.has(chosen):
		add_child(UI.text("%s is a region. Nobody governs it." % Main.REGIONS[chosen], "Body", "secondary"))
	elif chosen != "":
		var d: Dictionary = app.sim.data[chosen]
		var go := UI.button("Govern %s" % d["name"], "Prominent")
		go.custom_minimum_size.y = 40
		go.pressed.connect(func() -> void: app.start_game(chosen))
		add_child(Rows.card(UI.vbox(UI.S2, [UI.text(d["name"], "Title2"), Rows.fact("Capital", d["capital"] if String(d["capital"]) != String(d["name"]) else "Not recorded"), Rows.fact("People", Fmt.people(d["start"]["pop"])), Rows.fact("Economy", Fmt.money(d["start"]["gdp"])), go])))
		go.ready.connect(func() -> void: go.grab_focus())
	elif FileAccess.file_exists(GameFiles.autosave_path):
		var head := Saves.peek(GameFiles.autosave_path)
		if not head.is_empty():
			var b := UI.button("Continue %s, %s" % [head["meta"]["country"], head["meta"]["date"]], "Prominent")
			b.custom_minimum_size.y = 40
			b.pressed.connect(func() -> void: GameFiles.resume(app, GameFiles.autosave_path))
			add_child(b)
			b.ready.connect(func() -> void: b.grab_focus())
	find.placeholder_text = "Search 196 countries"
	find.accessibility_name = "Search countries"
	find.custom_minimum_size.y = UI.CONTROL_H
	find.clear_button_enabled = true
	find.text_changed.connect(func(_t: String) -> void: fill())
	find.text_submitted.connect(func(t: String) -> void:
		var m := app.matches(t, 1)
		if not m.is_empty(): app.open_country(m[0]))
	add_child(find)
	list.visible = false
	add_child(list)
	var all := UI.button("Browse All Countries", "Link", "chevron-right")
	all.size_flags_horizontal = SIZE_SHRINK_BEGIN
	all.pressed.connect(func() -> void:
		all.visible = false
		fill(true))
	add_child(all)


func fill(everything := false) -> void:
	list.visible = everything or find.text.strip_edges() != ""
	for k in list.get_children():
		list.remove_child(k)
		k.queue_free()
	for id: String in app.matches(find.text, 196 if everything else 6):
		var cell := Rows.Cell.new(UI.hbox(UI.S2, [UI.text(app.names[id], "Body"), UI.text(app.sim.data[id]["region"], "Callout", "secondary", false)]), "Row", 8, 7)
		cell.toggle_mode = true
		cell.button_pressed = id == app.view_id
		cell.accessibility_name = "%s, %s" % [app.names[id], app.sim.data[id]["region"]]
		cell.pressed.connect(func() -> void: app.open_country(id))
		list.add_child(cell)
	if list.get_child_count() == 0:
		list.add_child(UI.text("No country matches “%s”." % find.text, "Body", "secondary"))
