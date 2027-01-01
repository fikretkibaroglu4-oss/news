class_name SearchPanel
extends VBoxContainer
## Search field with results as you type; neighbours and recent places before that.

static var recent: Array = []   ## ids opened from search, latest first

var app: Main
var find := LineEdit.new()
var results := UI.vbox(UI.S3)


func _init(main: Main) -> void:
	app = main
	size_flags_horizontal = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", UI.S4)
	add_child(Panels.header("Search", ""))
	style(find, "Countries and capitals")
	find.text_changed.connect(func(_t: String) -> void: fill())
	find.text_submitted.connect(func(t: String) -> void:
		var m := app.matches(t, 1)
		if t.strip_edges() != "" and not m.is_empty(): _open(m[0]))
	add_child(find)
	add_child(results)
	fill()
	find.ready.connect(func() -> void: find.grab_focus())


static func style(f: LineEdit, hint: String) -> void:
	f.placeholder_text = hint
	f.accessibility_name = hint
	f.custom_minimum_size.y = UI.CONTROL_H
	f.clear_button_enabled = true


func fill() -> void:
	for k in results.get_children():
		results.remove_child(k)
		k.queue_free()
	if find.text.strip_edges() != "":
		var hits := app.matches(find.text, 8)
		if hits.is_empty():
			results.add_child(UI.text("No country matches “%s”." % find.text, "Body", "secondary"))
		else:
			results.add_child(Panels.places(app, hits))
		return
	if not recent.is_empty():
		results.add_child(Rows.section("Recent"))
		results.add_child(Panels.places(app, recent.slice(0, 4)))
	var near: Array = app.sim.data[app.sim.s["player"]]["neighbors"]
	if not near.is_empty():
		results.add_child(Rows.section("Neighbours"))
		results.add_child(Panels.places(app, near.slice(0, 8)))


func _open(id: String) -> void:
	app.open_country(id)


static func note(id: String) -> void:
	recent.erase(id)
	recent.push_front(id)
