class_name Sheets
## Modal content: settings, sources, end of a government.


static func settings(app: Main) -> void:
	var box := UI.vbox(UI.S4)
	_choice(app, box, "Appearance", "appearance", ["auto", "light", "dark"], ["Automatic", "Light", "Dark"])
	_choice(app, box, "Text size", "text_size", [1.0, 1.15, 1.3], ["Standard", "Large", "Larger"])
	_choice(app, box, "Reduce motion", "motion", ["auto", "on"], ["Automatic", "On"])
	_choice(app, box, "Reduce transparency", "transparency", ["auto", "on"], ["Automatic", "On"])
	_choice(app, box, "Increase contrast", "contrast", ["auto", "on"], ["Automatic", "On"])
	app.sheet("Settings", "", [["Done", "Prominent", app.close_sheet]], box, 460)


static func _choice(app: Main, box: Control, title: String, key: String, values: Array, labels: Array) -> void:
	var seg := Rows.Segmented.new(labels, maxi(0, values.find(Prefs.values[key])), title)
	seg.picked.connect(func(i: int) -> void:
		Prefs.put(key, values[i])
		app._restyle())
	var label := UI.text(title, "Body")
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	box.add_child(UI.hbox(UI.S3, [label, seg]))


static func about(app: Main) -> void:
	var box := UI.vbox(UI.S3)
	if app.facts:
		for k: String in app.facts.sources:
			var s: Dictionary = app.facts.sources[k]
			box.add_child(UI.vbox(0, [UI.text(s["title"], "Headline"), UI.text("%s. Retrieved %s." % [s["url"], s["retrieved"]], "Callout", "secondary")]))
	box.add_child(UI.vbox(0, [UI.text("Map", "Headline"), UI.text("Natural Earth 5.1.1, public domain, drawn for this game. Borders follow UN-recognised status where territory is disputed and imply no endorsement.", "Callout", "secondary")]))
	box.add_child(UI.vbox(0, [UI.text("Typeface, icons and flags", "Headline"), UI.text("Inter, SIL Open Font License 1.1. Lucide, ISC License. Flags: flag-icons, MIT License. Engine: Godot, MIT License.", "Callout", "secondary")]))
	box.add_child(UI.text("Everything after 1 January 2026 is simulated. It predicts nothing.", "Body", "secondary"))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = 320
	scroll.add_child(box)
	app.sheet("Sources and Licences", "", [["Done", "Prominent", app.close_sheet]], scroll, 480)


static func over(app: Main) -> void:
	var g := app.sim
	var o: Dictionary = g.s["over"]
	var first: Dictionary = g.s["history"][0]
	var now := g.me()
	var box := UI.vbox(UI.S2)
	for m: String in ["growth", "inflation", "unemployment", "debt", "stability"]:
		box.add_child(Rows.fact(Fmt.NAMES[m], "%s, from %s" % [Fmt.metric(m, now[m]), Fmt.metric(m, first[m])]))
	var met := (g.s["goals"] as Array).filter(func(x: Dictionary) -> bool: return x["state"] == "met").size()
	box.add_child(Rows.fact("Goals reached", "%d of %d" % [met, g.s["goals"].size()]))
	app.sheet(o["title"], "%s You governed for %d months." % [o["text"], int(o["months"])], [["Choose Another Country", "Bordered", func() -> void:
		app.close_sheet()
		app.show_view("start")], ["Continue as Successor", "Prominent", func() -> void:
		app.close_sheet()
		g.continue_as_successor()
		GameFiles.autosave(app)
		app.show_view("overview")]], Rows.card(box), 440)
