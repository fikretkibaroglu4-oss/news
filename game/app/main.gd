class_name Main
extends Control
## Window, navigation and commands. Owns the simulation and decides what each panel shows.

const RAIL_W := 212.0
const RAIL_NARROW := 64.0
const PANEL_W := 388.0
## Shown and named on the map, but nobody governs them.
const REGIONS := {"ATA": "Antarctica"}
const GAP := 8.0
const PAD := 16.0

## Tests inject synthetic countries here; the game itself never sets it.
static var injected: Dictionary = {}

var sim: Sim
var facts: CountryData
var names: Dictionary = {}
var view := "start"            ## start, search, briefing, event, policy, proposals, area, diplomacy, country, region
var view_id := ""
var map_mode := 0
var map: MapView

var back: Array = []           ## the views this one was opened from, latest last

var _rail: Page
var _rail_list: VBoxContainer
var _inspector: Page
var _insp_scroll: ScrollContainer
var _insp_body: MarginContainer
var _close: Button
var _back: Button
var _tools: Glass
var _left: Txt
var _dots := Rows.Dots.new()
var _undo: Button
var _end: Button
var _modes_box: Glass
var _zoom_box: Glass
var _modes: PopupMenu
var _legend: Glass
var _sheet: Control
var _slide: Dictionary = {}
var commands: Commands


func _ready() -> void:
	Prefs.load_file()
	Prefs.apply()
	theme = UI.build_theme()
	get_window().min_size = Vector2i(Vector2(1000, 640) * _scale())
	get_window().content_scale_factor = _scale()
	DisplayServer.set_system_theme_change_callback(_restyle)
	_restore_window()
	get_tree().auto_accept_quit = false
	if injected.is_empty():
		if not CountryData.available():
			add_child(UI.pad(UI.text("Country data is missing. Run tools/data/build.py first.", "Title2"), 64, 96))
			push_error("res://data/countries.json is missing")
			return
		facts = CountryData.load_file()
		sim = Sim.new(facts.countries, facts.content())
	else:
		sim = Sim.new(injected["data"], injected["content"])
	for id: String in sim.data:
		names[id] = sim.data[id]["name"]
	_build()
	show_view("start")


func _scale() -> float:
	return maxf(1.0, DisplayServer.screen_get_scale()) * float(Prefs.values["text_size"])


func _restore_window() -> void:
	var w: Array = Prefs.values["window"]
	if w.size() == 3 and DisplayServer.get_name() != "headless":
		if w[0]:
			get_window().mode = Window.MODE_MAXIMIZED
		else:
			get_window().size = w[1]
			get_window().position = w[2]


func _restyle() -> void:
	Prefs.apply()
	theme = UI.build_theme()
	get_window().content_scale_factor = _scale()
	get_window().min_size = Vector2i(Vector2(1000, 640) * _scale())
	if map:
		MapModes.paint(self)
		refresh()


# --- Structure -------------------------------------------------------------

func _build() -> void:
	map = MapView.new()
	map.names = names.merged(REGIONS)
	map.set_anchors_preset(PRESET_FULL_RECT)
	map.legend_word = func(id: String) -> String: return MapModes.word(self, id)
	map.country_pressed.connect(open_country)
	map.empty_pressed.connect(func() -> void:
		map.grab_focus(true)
		if view != "start" and _slide["insp"].target.x > 0.5: run("inspector"))
	add_child(map)

	Cover.map = map
	# Natural Earth gives the places, the World Bank the current names and moved capitals.
	for id: String in map.index["capitals"]:
		if sim.data.has(id) and sim.data[id].has("capital_at") and (map.index["capitals"][id] as Array).size() == 1:
			map.index["capitals"][id] = [{"name": sim.data[id]["capital"], "x": sim.data[id]["capital_at"][0], "y": sim.data[id]["capital_at"][1]}]
	# Two columns flush with the window: where you can go, and what you are looking at.
	_inspector = Page.new("page")
	_inspector.accessibility_name = "Details"
	_insp_body = UI.pad(Control.new(), 20, 20, 8, 24)
	_insp_scroll = _scroll(_insp_body)
	_insp_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE   # the text does not jump when a page grows
	_inspector.add_child(_insp_scroll)
	var holder := Control.new()
	holder.mouse_filter = MOUSE_FILTER_IGNORE
	_inspector.add_child(holder)
	_back = _circle("chevron-left", "Back", "back")
	_close = _circle("x", "Close", "inspector")
	holder.add_child(_back)
	holder.add_child(_close)
	add_child(_inspector)
	_rail = Page.new("rail")
	_rail.accessibility_name = "Sidebar"
	_rail_list = UI.vbox(2)
	_rail.add_child(_scroll(UI.pad(_rail_list, 10, 14, 10, 14)))
	add_child(_rail)

	# The month: what is left to decide, and the one button that moves time.
	_tools = Glass.new(0, 22)
	_left = UI.text("", "Body", "secondary", false)
	_left.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_undo = _square("undo-2", "Undo Decision", "undo")
	var more := _square("ellipsis", "More", "")
	more.pressed.connect(func() -> void: commands.popup(more))
	_end = UI.button("End Month", "Prominent")
	_end.pressed.connect(func() -> void: run("end_month"))
	_tools.add_child(UI.pad(UI.hbox(UI.S1, [UI.pad(_dots, 12, 0, 4, 0), _left, UI.pad(Control.new(), 2, 0, 2, 0), _undo, more, _end]), 4, 4, 4, 4))
	add_child(_tools)

	_modes_box = Glass.new(0, 12)
	var layers := _square("map", "Map Mode", "")
	_modes = PopupMenu.new()
	_modes.transparent_bg = true
	for m: String in MapModes.NAMES:
		_modes.add_radio_check_item(m)
	_modes.id_pressed.connect(func(i: int) -> void: set_map_mode(i))
	add_child(_modes)
	layers.pressed.connect(func() -> void:
		for i in MapModes.NAMES.size():
			_modes.set_item_checked(i, i == map_mode)
		_modes.reset_size()
		_modes.popup(Rect2i(Vector2i(layers.get_screen_position()) - Vector2i(_modes.size.x + 12, 0), Vector2i.ZERO)))
	_modes_box.add_child(UI.pad(UI.vbox(0, [layers, Rows.Line.new(), _square("navigation", "Show Your Country", "home"), Rows.Line.new(), _square("globe", "Show the Whole Earth", "world")]), 2, 2, 2, 2))
	add_child(_modes_box)
	_zoom_box = Glass.new(0, 12)
	_zoom_box.add_child(UI.pad(UI.vbox(0, [_square("plus", "Zoom In", "zoom_in"), Rows.Line.new(), _square("minus", "Zoom Out", "zoom_out")]), 2, 2, 2, 2))
	add_child(_zoom_box)

	_legend = Glass.new(0, 18)
	add_child(_legend)
	_slide = {"side": Spring.new(Vector3(1.0 if Prefs.values["sidebar"] else 0.0, 0, 0), 0.32), "insp": Spring.new(Vector3(1, 0, 0), 0.34)}
	commands = Commands.new(self)
	for b: Button in find_children("*", "Button", true, false):   # every button that has a shortcut says so
		if b.has_meta("command"):
			b.tooltip_text = commands.hint(b.get_meta("command"), b.tooltip_text)
	resized.connect(func() -> void:
		set_process(true)
		_layout())


## Square icon button for a floating group.
func _square(icon: String, hint: String, command: String) -> Button:
	var b := UI.button("", "Plain", icon, hint)
	b.custom_minimum_size = Vector2(36, 36)
	if command != "":
		b.set_meta("command", command)
		b.pressed.connect(func() -> void: run(command))
	return b


## Round grey button at the top of a card.
func _circle(icon: String, hint: String, command: String) -> Button:
	var b := UI.button("", "Round", icon, hint)
	b.custom_minimum_size = Vector2(30, 30)
	b.size = Vector2(30, 30)
	b.set_meta("command", command)
	b.pressed.connect(func() -> void: run(command))
	return b


func set_map_mode(i: int) -> void:
	map_mode = i
	MapModes.paint(self)
	MapModes.fill_legend(self, _legend)
	_layout()


func _scroll(child: Control) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.follow_focus = true
	child.size_flags_horizontal = SIZE_EXPAND_FILL
	s.add_child(child)
	return s


func _process(dt: float) -> void:
	if _slide.is_empty():
		return
	var a: bool = _slide["side"].step(minf(dt, 0.05))
	var b: bool = _slide["insp"].step(minf(dt, 0.05))
	_layout()
	if not a and not b:
		set_process(false)


## The Earth fills the window. The sidebar and the card column stand at the left edge, controls float at the right.
func _layout() -> void:
	if map == null:
		return
	var start := view == "start"
	var wide: float = _slide["side"].pos.x
	var i: float = _slide["insp"].pos.x
	var rail := 0.0 if start else lerpf(RAIL_NARROW, RAIL_W, wide)
	_rail.visible = not start
	_rail.position = Vector2.ZERO
	_rail.size = Vector2(rail, size.y)
	_inspector.visible = i > 0.01
	_inspector.position = Vector2(lerpf(rail - PANEL_W - 24.0, rail, i), 0)
	_inspector.size = Vector2(PANEL_W, size.y)
	_close.visible = not start
	_close.position = Vector2(PANEL_W - 50.0, 20.0)
	_back.visible = not back.is_empty() or (start and view_id != "")
	_back.position = Vector2(20, 20)
	var edge := maxf(rail, _inspector.position.x + PANEL_W) if _inspector.visible else rail
	_tools.visible = not start
	_tools.reset_size()
	_tools.position = Vector2(size.x - _tools.size.x - PAD, PAD)
	_modes_box.reset_size()
	_modes_box.visible = not start
	_modes_box.position = Vector2(size.x - _modes_box.size.x - PAD, PAD + _tools.size.y + PAD)
	_zoom_box.reset_size()
	_zoom_box.position = Vector2(size.x - _zoom_box.size.x - PAD, size.y - _zoom_box.size.y - PAD)
	_legend.visible = not start and map_mode > 0
	_legend.reset_size()
	_legend.position = Vector2((edge + size.x - _legend.size.x) * 0.5, size.y - _legend.size.y - PAD)
	map.insets = Rect2(edge, 0.0, 0.0, 0.0)
	map.set_process(true)


## Opaque column for reading and deciding. Translucency is kept for the controls over the map.
class Page extends PanelContainer:
	var role: String
	func _init(role_: String) -> void:
		role = role_
	func _notification(what: int) -> void:
		if what == NOTIFICATION_THEME_CHANGED and not has_meta("busy"):
			set_meta("busy", true)
			var b := UI.box(UI.c(role), 0, 0, 0)
			b.shadow_color = UI.c("shadow")
			b.shadow_size = 14
			b.border_width_right = 1
			b.border_color = UI.c(role).lerp(UI.c("label"), 0.12)
			add_theme_stylebox_override("panel", b)
			remove_meta("busy")


# --- Views -----------------------------------------------------------------

## Places in the sidebar are destinations; anything opened from them can be left again with Back.
const PLACES := ["start", "search", "briefing", "proposals", "area", "diplomacy"]


func show_view(v: String, id := "", returning := false) -> void:
	if v in PLACES:
		back = []
	elif not returning and view != "start" and [view, view_id] != [v, id]:
		if not (view == "country" and v == "country"):   # looking around the map is not a path to retrace
			back.append([view, view_id])
	view = v
	view_id = id
	Panels.opened_action = ""
	var start := v == "start"
	if start:
		_slide["insp"].jump(Vector3(1, 0, 0))
		map.select("")
		map.set_home("")
		map.wars = []
	elif v != "country" and v != "region":
		map.select("")
	_slide["insp"].target = Vector3(1, 0, 0)
	set_process(true)
	refresh()
	if start:
		map.show_world()   # after the layout, so the Earth sits beside the card
	_insp_scroll.scroll_vertical = 0


func go_back() -> void:
	if view == "start":
		view_id = ""
		map.select("")
		refresh()
		map.show_world()
	elif not back.is_empty():
		var to: Array = back.pop_back()
		var rest := back
		show_view(to[0], to[1], true)
		if not to[0] in PLACES:
			back = rest
			_layout()
		if to[0] == "country":
			map.select(to[1])


func refresh() -> void:
	MapModes.paint(self)
	_fill_rail()
	_fill_toolbar()
	MapModes.fill_legend(self, _legend)
	var c: Control
	match view:
		"start": c = StartPanel.new(self)
		"search": c = SearchPanel.new(self)
		"briefing": c = Panels.briefing(self)
		"event":
			var e := sim.desk_item(view_id)
			c = Panels.briefing(self) if e.is_empty() else Panels.event(self, e)
		"policy": c = Panels.policy(self, view_id)
		"proposals": c = Panels.proposals(self)
		"area": c = Panels.area(self, view_id)
		"diplomacy": c = Panels.diplomacy(self)
		"region": c = Panels.region(REGIONS[view_id])
		"country": c = Panels.country(self, view_id)
	# Leave a row for Back and Close above anything that was opened from somewhere.
	_insp_body.add_theme_constant_override("margin_top", 62 if not back.is_empty() or (view == "start" and view_id != "") else 20)
	for k in _insp_body.get_children():
		_insp_body.remove_child(k)
		k.queue_free()
	_insp_body.add_child(c)
	get_window().title = "Statecraft" if view == "start" else "%s, %s" % [names[sim.s["player"]], sim.date_text()]
	_layout()


func open_country(id: String) -> void:
	if REGIONS.has(id):
		map.select(id)
		if view == "start":
			view_id = id
			refresh()
		else:
			show_view("region", id)
		return
	if view == "start":
		map.select(id)
		map.focus_country(id)
		view_id = id
		refresh()
		return
	if view == "search":
		SearchPanel.note(id)
	map.select(id)
	_reveal(id)
	show_view("country", id)


## Flies only when the country is off screen or too small to see.
func _reveal(id: String) -> void:
	var l: Array = map.index["countries"][id]["label"]
	var at := map.to_screen(Vector2(l[0], l[1]))
	var free := Rect2(map.insets.position, size - map.insets.position - map.insets.size).grow(-40)
	if not free.has_point(at) or float(l[2]) * map.zoom() < 4.0:
		map.focus_country(id)


func _fill_rail() -> void:
	for k in _rail_list.get_children():
		_rail_list.remove_child(k)
		k.queue_free()
	if view == "start":
		return
	var open_desk := (sim.s["desk"] as Array).filter(func(e: Dictionary) -> bool: return decision_index("event", e["uid"]) < 0).size()
	var wide: bool = _slide["side"].target.x > 0.5
	var toggle := _circle("panel-left", "Narrow or Widen the Sidebar", "sidebar")
	toggle.tooltip_text = commands.hint("sidebar", toggle.tooltip_text)
	if wide:
		var title := UI.vbox(0, [UI.text(names[sim.s["player"]], "Title2"), UI.text(sim.date_text(), "Body", "secondary")])
		toggle.size_flags_vertical = SIZE_SHRINK_BEGIN
		_rail_list.add_child(UI.pad(UI.hbox(UI.S1, [title, toggle]), 10, 24 if commands.mac else 4, 2, 12))
	else:
		toggle.size_flags_horizontal = SIZE_SHRINK_CENTER
		_rail_list.add_child(UI.pad(toggle, 0, 24 if commands.mac else 4, 0, 18))
	_rail_list.add_child(_nav("Search", "search", "search"))
	_rail_list.add_child(_nav("Briefing", "newspaper", "briefing", "", str(open_desk) if open_desk > 0 else "", ["event"]))
	_rail_list.add_child(_nav("Proposals", "file-text", "proposals", "", "", ["policy"]))
	_rail_list.add_child(_nav("Diplomacy", "handshake", "diplomacy", "", "", ["country", "region"]))
	_rail_list.add_child(UI.pad(Rows.Line.new(), 10, 8, 10, 8))
	var me := sim.me()
	_rail_list.add_child(_nav("Economy", "trending-up", "area", "economy", Fmt.signed(me["growth"]) + "%"))
	_rail_list.add_child(_nav("Politics", "landmark", "area", "politics", Fmt.metric("approval", me["approval"])))
	_rail_list.add_child(_nav("Security", "shield", "area", "security", str(roundi(me["stability"]))))


func _nav(title: String, icon: String, v: String, id := "", note := "", also: Array = []) -> Button:
	var here := (view == v and (view_id == id or id == "")) or view in also
	var wide: bool = _slide["side"].target.x > 0.5
	var mark := UI.glyph(icon, 18, "accent_text")
	var row := UI.hbox(UI.S3, [mark])
	if wide:
		row.add_child(UI.text(title, "Nav", "label"))
		if note != "":
			row.add_child(UI.text(note, "Body", "secondary", false))
	else:
		row.alignment = BoxContainer.ALIGNMENT_CENTER
	var b := Rows.Cell.new(row, "Nav", 10, 8)
	b.toggle_mode = true
	b.button_pressed = here
	var says: String = {"briefing": "%s waiting" % note, "economy": "growth %s" % note, "politics": "approval %s" % note, "security": "stability %s of 100" % note}.get(id if id != "" else v, "") if note != "" else ""
	b.accessibility_name = title + (", " + says if says != "" else "")
	b.tooltip_text = commands.hint(id if id != "" else {"search": "find"}.get(v, v), title) if not wide else (says.left(1).to_upper() + says.substr(1))
	b.set_meta("nav", v + ":" + id)
	b.pressed.connect(func() -> void:
		show_view(v, id)
		if v != "search": _refocus(v + ":" + id))
	return b


## The sidebar is rebuilt on each change; keyboard focus must survive that.
func _refocus(tag: String) -> void:
	for k in _rail_list.get_children():
		if k.get_meta("nav", "") == tag:
			(k as Control).grab_focus()


func _fill_toolbar() -> void:
	if view == "start":
		return
	var over: bool = not sim.s["over"].is_empty()
	var used: int = sim.s["chosen"].size()
	_end.text = "Continue" if over else "End Month"
	_left.text = "All decided" if used == 3 else "%d decision%s left" % [3 - used, "" if used == 2 else "s"]
	_left.visible = not over
	_dots.get_parent().visible = not over
	_undo.visible = not over and used > 0
	_end.accessibility_description = _left.text
	_dots.used = used
	_dots.queue_redraw()


# --- Decisions -------------------------------------------------------------

func decision_index(kind: String, id: String, target := "") -> int:
	for i: int in sim.s["chosen"].size():
		var p: Dictionary = sim.s["chosen"][i]
		if p["kind"] == kind and p["id"] == id and p.get("target", "") == target:
			return i
	return -1


func decide(p: Dictionary) -> void:
	var why := sim.choose(p)
	if why != "":
		say(why)
	else:
		say("Decided: %s. %d left this month." % [p["label"], sim.decisions_left()])
	_keep_scroll()


func undecide(i: int) -> void:
	say("Withdrawn: %s." % sim.s["chosen"][i]["label"])
	sim.unchoose(i)
	_keep_scroll()


func decide_event(e: Dictionary, option: int, title: String) -> void:
	var at := decision_index("event", e["uid"])
	var same := at >= 0 and int(sim.s["chosen"][at]["option"]) == option
	if at >= 0:
		sim.unchoose(at)
	if same:
		say("Withdrawn: %s." % title)
		_keep_scroll()
	else:
		decide({"kind": "event", "id": e["uid"], "option": option, "label": title})


func _keep_scroll() -> void:
	var y := _insp_scroll.scroll_vertical
	refresh()
	await get_tree().process_frame
	_insp_scroll.scroll_vertical = y


func confirm_grave(p: Dictionary) -> void:
	sheet(p["label"], "This cannot be taken back once the month ends. Neighbours and allies of your target will turn against you.", [["Cancel", "Bordered", close_sheet], ["Go to War", "Bordered", func() -> void:
		close_sheet()
		decide(p)]])


## Spoken by screen readers; quiet for everyone else.
func say(t: String) -> void:
	_end.accessibility_live = AccessibilityServer.LIVE_POLITE
	_left.accessibility_live = AccessibilityServer.LIVE_POLITE
	_left.accessibility_description = t


func _shortcut_input(e: InputEvent) -> void:
	if not (e is InputEventKey) or not e.pressed or e.echo or commands == null:
		return
	var k := e as InputEventKey
	if k.keycode == KEY_ESCAPE:
		if _sheet: close_sheet()
		elif view == "start" and view_id != "" or not back.is_empty(): go_back()
		elif view != "start" and _slide["insp"].target.x > 0.5: run("inspector")
		get_viewport().set_input_as_handled()
		return
	var id := commands.for_key(k)
	if id != "":
		get_viewport().set_input_as_handled()
		run(id)


func run(id: String) -> void:
	if not commands.can(id):
		return
	match id:
		"end_month": end_month()
		"undo": undecide(sim.s["chosen"].size() - 1)
		"new": sheet("Start a new game?", "Your current game stays in the autosave until the new one begins.", [["Cancel", "Bordered", close_sheet], ["New Game", "Prominent", func() -> void:
			close_sheet()
			show_view("start")]])
		"open": GameFiles.choose(self, false)
		"save": GameFiles.choose(self, true)
		"find":
			if view == "start": (_insp_body.get_child(0) as StartPanel).focus_search()
			else: show_view("search")
		"back": go_back()
		"briefing", "proposals", "diplomacy": show_view(id)
		"economy", "politics", "security": show_view("area", id)
		"sidebar":
			_slide["side"].target.x = 0.0 if _slide["side"].target.x > 0.5 else 1.0
			Prefs.put("sidebar", _slide["side"].target.x > 0.5)
			_fill_rail()
			set_process(true)
		"inspector":
			_slide["insp"].target.x = 0.0 if _slide["insp"].target.x > 0.5 else 1.0
			set_process(true)
		"zoom_in": map.zoom_by(1.6)
		"zoom_out": map.zoom_by(1 / 1.6)
		"world": map.show_world()
		"home": map.focus_country(sim.s["player"])
		"fullscreen": get_window().mode = Window.MODE_WINDOWED if get_window().mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
		"settings": Sheets.settings(self)
		"about": Sheets.about(self)
		"quit": _quit()


func start_game(id: String, seed_value := -1) -> void:
	sim.new_game(id, seed_value if seed_value >= 0 else randi())
	map_mode = 0
	GameFiles.autosave(self)
	map.focus_country(id)
	show_view("briefing")


func end_month() -> void:
	if not sim.s["over"].is_empty():
		Sheets.over(self)
		return
	sim.end_month()
	GameFiles.autosave(self)
	show_view("briefing")
	say("%s. Briefing ready." % sim.date_text())
	if not sim.s["over"].is_empty():
		Sheets.over(self)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_quit()


func _quit() -> void:
	var w := get_window()
	Prefs.put("window", [w.mode == Window.MODE_MAXIMIZED, w.size, w.position])
	if map and view != "start" and not sim.s.is_empty():
		GameFiles.autosave(self)
	get_tree().quit()


# --- Search ----------------------------------------------------------------

func matches(q: String, limit: int) -> Array:
	return CountrySearch.matches(names, sim.data, q, limit)


# --- Sheets ----------------------------------------------------------------

func sheet(title: String, message: String, buttons: Array, body: Control = null, width := 400.0) -> void:
	close_sheet()
	_background_focus(false)
	_sheet = ModalCard.new(title, message, buttons, body, width)
	add_child(_sheet)


func has_sheet() -> bool:
	return _sheet != null


## While a sheet is open, the keyboard stays inside it.
func _background_focus(on: bool) -> void:
	for n: Control in [map, _rail, _inspector, _tools, _modes_box, _zoom_box, _legend]:
		n.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED if on else Control.FOCUS_BEHAVIOR_DISABLED


func close_sheet() -> void:
	if _sheet == null:
		return
	_sheet.queue_free()
	_sheet = null
	_background_focus(true)
	map.grab_focus(true)


# --- Facts -----------------------------------------------------------------

func fact_rows(id: String) -> Array:
	if facts == null:
		return []
	return facts.rows(id)
