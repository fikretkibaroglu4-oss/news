class_name Sheets
## Modal content: settings, sources, end of a government.


static func settings(app: Main) -> void:
	var box := UI.vbox(UI.S4)
	_choice(app, box, "Appearance", "appearance", ["auto", "light", "dark"], ["Automatic", "Light", "Dark"])
	_choice(app, box, "Text size", "text_size", [1.0, 1.15, 1.3], ["Standard", "Large", "Larger"])
	_choice(app, box, "Reduce motion", "motion", ["auto", "on"], ["Automatic", "On"])
	_choice(app, box, "Reduce transparency", "transparency", ["auto", "on"], ["Automatic", "On"])
	_choice(app, box, "Increase contrast", "contrast", ["auto", "on"], ["Automatic", "On"])
	_choice(app, box, "Currency", "currency", ["USD", "EUR", "JPY", "GBP", "CNY"], ["USD", "EUR", "JPY", "GBP", "CNY"])
	_choice(app, box, "Sound", "sound", ["on", "off"], ["On", "Off"])
	_choice(app, box, "Language model", "mind", ["on", "off"], ["On", "Off"])
	box.add_child(UI.text({"missing": "It is not part of this copy of the game. Your texts are read by simple rules instead.", "memory": "Your computer has too little free memory for it at the moment, so your texts are read by simple rules.", "failed": "It could not be started, so your texts are read by simple rules."}.get(app.mind.trouble if Mind.home() != "" else "missing", "Reads what you write, on this computer only. It uses about 0.7 GB of memory while you write and gives it back afterwards. Turn it off on a slow computer."), "Callout", "secondary"))
	_choice(app, box, "Online mode (experimental)", "online", ["off", "on"], ["Off", "On"])
	box.add_child(UI.text("When on, your advisor may look up published figures at a fixed list of official sources and sets them beside its answers as context. It only reads, and sends a topic and a country code, never what you write. Nothing it finds enters your game. Everything works without it.", "Callout", "secondary"))
	if Sources.allowed():
		var ways := {"works": "Answered today", "down": "Did not answer", "tested": "Tested", "untested": "Off, not tested yet"}
		box.add_child(Rows.card(Rows.Disclosure.new("Approved Sources", "sources", func() -> Control:
			var list := UI.vbox(UI.S2)
			for s: String in Sources.sources():
				var x: Dictionary = Sources.sources()[s]
				list.add_child(Rows.fact("%s, %s" % [x["name"], x["set"]], ways[app.sources.standing(s)]))
			list.add_child(UI.text("The advisor picks the source that fits the question. Sources that have not been tested stay switched off in this version.", "Callout", "secondary"))
			return list)))
	box.add_child(UI.text("Statecraft %s" % ProjectSettings.get_setting("application/config/version"), "Callout", "secondary"))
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
	box.add_child(UI.vbox(0, [UI.text(Fmt.currencies["title"], "Headline"), UI.text("%s. Retrieved %s. Amounts are converted from US dollars at this one rate, so they do not follow the market." % [Fmt.currencies["url"], Fmt.currencies["retrieved"]], "Callout", "secondary")]))
	box.add_child(UI.vbox(0, [UI.text("Living conditions", "Headline"), UI.text("United Nations, Global SDG Database, and World Bank, World Development Indicators. Retrieved 2027-01-01. Starting figures only. Where nobody publishes one, the game says so.", "Callout", "secondary")]))
	box.add_child(UI.vbox(0, [UI.text("Map", "Headline"), UI.text("Natural Earth 5.1.1, public domain, drawn for this game. Borders follow UN-recognised status where territory is disputed and imply no endorsement.", "Callout", "secondary")]))
	box.add_child(UI.vbox(0, [UI.text("Typeface, icons and flags", "Headline"), UI.text("Inter, SIL Open Font License 1.1. Lucide, ISC License. Flags: flag-icons, MIT License. Engine: Godot, MIT License.", "Callout", "secondary")]))
	box.add_child(UI.text("Everything after 1 January 2026 is simulated. It predicts nothing.", "Body", "secondary"))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = 320
	scroll.add_child(box)
	app.sheet("Sources and Licences", "", [["Full Licence Texts", "Bordered", func() -> void: licences(app)], ["Done", "Prominent", app.close_sheet]], scroll, 480)


## The engine and the parts it is built from ask for their licences to be shown with the game.
static func licences(app: Main) -> void:
	var text := "GODOT ENGINE\n\n" + Engine.get_license_text()
	for part: Dictionary in Engine.get_copyright_info():
		text += "\n\n" + String(part["name"])
		for p: Dictionary in part["parts"]:
			text += "\n© %s\nLicence: %s" % ["\n© ".join(p["copyright"]), p["license"]]
	var all := Engine.get_license_info()
	for k: String in all: text += "\n\n%s\n\n%s" % [k.to_upper(), all[k]]
	for f: Array in [["Inter", "fonts/Inter-LICENSE.txt"], ["Lucide", "Lucide-LICENSE.txt"], ["flag-icons", "flag-icons-LICENSE.txt"]]:
		text += "\n\n%s\n\n%s" % [String(f[0]).to_upper(), FileAccess.get_file_as_string("res://assets/" + f[1])]
	var view := RichTextLabel.new()
	view.custom_minimum_size = Vector2(0, 360)
	view.focus_mode = Control.FOCUS_ALL
	view.accessibility_name = "Licence texts"
	view.add_theme_color_override("default_color", UI.c("secondary"))
	view.add_theme_font_size_override("normal_font_size", 12)
	view.add_theme_stylebox_override("focus", UI.ring(6))
	view.add_text(text)
	app.sheet("Licence Texts", "", [["Done", "Prominent", app.close_sheet]], view, 560)


## The end of a government: what became of the country, the promises, the decisions and the friendships.
static func over(app: Main) -> void:
	var g := app.sim
	var o: Dictionary = g.s["over"]
	var pid: String = g.s["player"]
	var history: Array = g.s["history"]
	var first: Dictionary = history[maxi(0, history.size() - 1 - int(o["months"]))]
	var now := g.me()
	var box := UI.vbox(UI.S4)
	var met := (g.s["goals"] as Array).filter(func(x: Dictionary) -> bool: return x["state"] == "met").size()
	box.add_child(Offices.record(app))
	var place := best(app)
	if place > 0:
		box.add_child(UI.text("Your best government so far, in any country." if place == 1 else "Number %d of your %d governments." % [place, Prefs.values["best"].size()], "Callout", "secondary"))
	var past: Array = g.s["past"]
	if past.size() > 1:
		box.add_child(Rows.section("Governments of This Game"))
		box.add_child(Rows.list(past.map(func(p: Dictionary) -> Control: return UI.hbox(UI.S3, [UI.text("%s, %d months" % [SimLegacy.rank(int(p["points"])), int(p["months"])], "Body"), UI.text("%d points" % int(p["points"]), "Callout", "secondary", false)]))))
	var changes := UI.vbox(UI.S2)
	for m: String in ["approval", "growth", "inflation", "unemployment", "debt", "balance", "stability"]:
		var d := float(now[m]) - float(first[m])
		changes.add_child(UI.hbox(UI.S3, [UI.text(Fmt.NAMES[m], "Body", "secondary"), Panels._right("%s, from %s" % [Fmt.metric(m, now[m]), Fmt.metric(m, first[m])]), Rows.delta(d, "", Fmt.GOOD[m])]))
	box.add_child(Rows.card(changes))
	if history.size() > 2:
		for m: String in ["approval", "growth"]:
			box.add_child(Rows.card(UI.vbox(UI.S2, [UI.text(Fmt.NAMES[m], "Headline"), Panels.trend(app, m, 110.0)])))
	if not (g.s["goals"] as Array).is_empty():
		box.add_child(Rows.section("Promises: %d of %d kept" % [met, g.s["goals"].size()]))
		box.add_child(Rows.list((g.s["goals"] as Array).map(func(x: Dictionary) -> Control: return UI.hbox(UI.S2, [UI.glyph("circle-check" if x["state"] == "met" else "minus", 16, "good" if x["state"] == "met" else "secondary"), UI.text(Panels._goal_text(g, x), "Body"), UI.text("Kept" if x["state"] == "met" else "Not kept", "Callout", "secondary", false)]))))
	var ties := []
	for id: String in g.data:
		var moved := float(g.s["rel"].get(g.key(pid, id), 0.0)) if id != pid else 0.0
		if absf(moved) >= 3.0: ties.append([absf(moved), id, moved])
	ties.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] if a[0] != b[0] else a[1] < b[1])
	if not ties.is_empty():
		box.add_child(Rows.section("Relations That Changed Most"))
		box.add_child(Rows.list(ties.slice(0, 5).map(func(t: Array) -> Control: return UI.hbox(UI.S3, [Flag.new(t[1], 18.0), UI.text(app.names[t[1]], "Body"), UI.text(g.relation_word(g.rel(pid, t[1])), "Callout", "secondary", false), Rows.delta(t[2], "", 1, 0)]))))
	var done := []
	for entry: Dictionary in (g.s["log"] as Array).slice(-int(o["months"])):
		for what: String in entry["chosen"]: done.append([int(entry["month"]), what])
	if not done.is_empty():
		box.add_child(Rows.section("What You Decided"))
		box.add_child(Rows.list(done.slice(-12).map(func(x: Array) -> Control: return UI.hbox(UI.S3, [UI.text(x[1], "Body"), UI.text(g.date_text(x[0] - int(g.s["month"])), "Callout", "secondary", false)]))))
		if done.size() > 12: box.add_child(UI.text("The last 12 of %d decisions." % done.size(), "Caption", "secondary"))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = clampf(app.size.y - 320.0, 240.0, 460.0)
	scroll.add_child(box)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	app.sheet(o["title"], "%s You governed for %d months." % [o["text"], int(o["months"])], [["Choose Another Country", "Bordered", func() -> void:
		app.close_sheet()
		app.show_view("start")], ["Continue as Successor", "Prominent", func() -> void:
		app.close_sheet()
		g.continue_as_successor()
		GameFiles.autosave(app)
		app.show_view("overview")]], scroll, 520)


## Notes this government among the best ever led on this computer. Its place, or 0 if it made no list.
static func best(app: Main) -> int:
	var g := app.sim
	var me := [SimLegacy.total(g), app.names[g.s["player"]], int(g.s["over"]["months"]), g.date_text(), int(g.s["seed"]) if g.s.has("seed") else 0]
	var list: Array = (Prefs.values["best"] as Array).duplicate()
	if not me in list: list.append(me)   # opening the sheet again counts once
	list.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) > int(b[0]))
	list = list.slice(0, 20)
	Prefs.put("best", list)
	return list.find(me) + 1
