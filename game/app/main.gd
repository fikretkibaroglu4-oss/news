class_name Main
extends Control
## Window, navigation and commands. Owns the simulation and decides what each panel shows.

const AUTOSAVE := "user://saves/autosave.statecraft"
const SIDEBAR_W := 208.0
const PANEL_W := 372.0
## Shown and named on the map, but nobody governs them.
const REGIONS := {"ATA": "Antarctica"}
const GAP := 8.0
const PAD := 16.0
const PILL := 44.0
const MAP_MODES := ["Map", "Relations", "Growth", "Stability"]

## Tests inject synthetic countries here; the game itself never sets it.
static var injected: Dictionary = {}

var sim: Sim
var facts: CountryData
var names: Dictionary = {}
var view := "start"            ## start, briefing, event, policy, area, diplomacy, country
var view_id := ""
var map_mode := 0
var map: MapView

var _sidebar: Glass
var _side_list: VBoxContainer
var _inspector: Page
var _insp_scroll: ScrollContainer
var _insp_body: MarginContainer
var _title_bar: Glass
var _pad: Glass
var _modes: PopupMenu
var _title: Txt
var _stats: HBoxContainer
var _tools: Glass
var _search: LineEdit
var _results: Glass
var _result_list: VBoxContainer
var _end: Button
var _close: Button
var _dots := Rows.Dots.new()
var _find: Button
var _legend: Glass
var _more: PopupMenu
var _sheet: Control
var _slide: Dictionary = {}
var _mac := OS.get_name() == "macOS"
var _commands: Dictionary = {}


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
		paint_map()
		refresh()


# --- Structure -------------------------------------------------------------

func _build() -> void:
	map = MapView.new()
	map.names = names.merged(REGIONS)
	map.set_anchors_preset(PRESET_FULL_RECT)
	map.legend_word = _map_word
	map.country_pressed.connect(open_country)
	map.empty_pressed.connect(func() -> void:
		map.grab_focus(true)
		if view != "start" and _slide["insp"].target.x > 0.5: run("inspector"))
	add_child(map)

	Cover.map = map
	_sidebar = Glass.new(0, 22)
	_sidebar.accessibility_name = "Sidebar"
	_side_list = UI.vbox(2)
	var side_scroll := _scroll(UI.pad(_side_list, 10, 12, 10, 12))
	_sidebar.add_child(side_scroll)
	add_child(_sidebar)

	_inspector = Page.new()
	_inspector.accessibility_name = "Inspector"
	_insp_body = UI.pad(Control.new(), 20, 16, 20, 20)
	_insp_scroll = _scroll(_insp_body)
	_inspector.add_child(_insp_scroll)
	var holder := Control.new()
	holder.mouse_filter = MOUSE_FILTER_IGNORE
	_inspector.add_child(holder)
	_close = UI.button("", "Plain", "x", "Close")
	_close.size = Vector2(32, 32)
	_close.pressed.connect(func() -> void: run("inspector"))
	holder.add_child(_close)
	_insp_body.minimum_size_changed.connect(func() -> void: set_process(true))
	add_child(_inspector)

	# Floating controls, in groups: where you are, what you can do, how you move the map.
	_title_bar = Glass.new(0, PILL * 0.5)
	_title = UI.text("", "Headline", "label", false)
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_stats = UI.hbox(UI.S1)
	var toggle := _round("panel-left", "Show or Hide Sidebar", "sidebar")
	var page := _round("newspaper", "Briefing", "")
	page.pressed.connect(func() -> void:
		if view == "briefing": run("inspector")
		else: show_view("briefing"))
	_title_bar.add_child(UI.pad(UI.hbox(UI.S1, [toggle, page, UI.pad(_title, 6, 0, 2, 0), _stats]), 4, 4, 8, 4))
	add_child(_title_bar)

	_tools = Glass.new(0, PILL * 0.5)
	_search = LineEdit.new()
	_search.placeholder_text = "Search countries"
	_search.accessibility_name = "Search countries"
	_search.custom_minimum_size = Vector2(200, 36)
	_search.clear_button_enabled = true
	_search.right_icon = null
	_search.text_changed.connect(func(_t: String) -> void: _refresh_results())
	_search.text_submitted.connect(func(_t: String) -> void: _open_first_result())
	_search.focus_exited.connect(func() -> void: get_tree().create_timer(0.15).timeout.connect(_close_results_if_idle))
	_search.gui_input.connect(_search_key)
	_search.visible = false
	_find = _round("search", "Find Country", "find")
	var more := _round("ellipsis", "More", "")
	more.pressed.connect(func() -> void: _popup_more(more))
	_end = UI.button("End Month", "Prominent")
	_end.custom_minimum_size.y = 36
	_end.pressed.connect(func() -> void: run("end_month"))
	_tools.add_child(UI.pad(UI.hbox(UI.S1, [_search, _find, more, UI.pad(_dots, 4, 0, 6, 0), _end]), 4, 4, 4, 4))
	add_child(_tools)

	_pad = Glass.new(0, PILL * 0.5)
	var layers := _round("layers", "Map Mode", "")
	_modes = PopupMenu.new()
	_modes.transparent_bg = true
	for m: String in MAP_MODES:
		_modes.add_radio_check_item(m)
	_modes.id_pressed.connect(func(i: int) -> void: set_map_mode(i))
	add_child(_modes)
	layers.pressed.connect(func() -> void:
		for i in MAP_MODES.size():
			_modes.set_item_checked(i, i == map_mode)
		_modes.reset_size()
		var at := layers.get_screen_position() * 1.0
		_modes.popup(Rect2i(Vector2i(at) - Vector2i(_modes.size.x + 12, 0), Vector2i.ZERO)))
	_pad.add_child(UI.pad(UI.vbox(2, [layers, _round("navigation", "Show Your Country", "home"), _round("globe", "Show Whole World", "world"), _round("plus", "Zoom In", "zoom_in"), _round("minus", "Zoom Out", "zoom_out")]), 4, 4, 4, 4))
	add_child(_pad)

	_results = Glass.new(0, 16)
	_result_list = UI.vbox(0)
	_results.add_child(UI.pad(_result_list, 6, 6, 6, 6))
	_results.visible = false
	add_child(_results)

	_legend = Glass.new(0, 18)
	add_child(_legend)
	_slide = {"side": Spring.new(Vector3(1.0 if Prefs.values["sidebar"] else 0.0, 0, 0), 0.32), "insp": Spring.new(Vector3(1, 0, 0), 0.34)}
	_make_commands()
	resized.connect(func() -> void:
		set_process(true)
		_layout())


## Icon button for a floating group.
func _round(icon: String, hint: String, command: String) -> Button:
	var b := UI.button("", "Plain", icon, hint)
	b.custom_minimum_size = Vector2(36, 36)
	if command != "":
		b.pressed.connect(func() -> void: run(command))
	return b


func set_map_mode(i: int) -> void:
	map_mode = i
	paint_map()
	_fill_legend()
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


## The map fills the window and everything else floats on it: title and tools on top, a card on the left no taller
## than its content, map controls at the bottom right.
func _layout() -> void:
	if map == null:
		return
	var start := view == "start"
	var s: float = 0.0 if start else _slide["side"].pos.x
	var i: float = _slide["insp"].pos.x
	_sidebar.visible = s > 0.01
	_sidebar.position = Vector2(lerpf(-SIDEBAR_W - 40.0, PAD, s), PAD)
	_sidebar.size = Vector2(SIDEBAR_W, 0)
	_sidebar.size.y = _side_list.get_combined_minimum_size().y + 24.0
	var left := PAD + (SIDEBAR_W + PAD) * s
	# Keep clear of the Mac window buttons.
	var buttons := 76.0 if _mac and left < 76.0 and get_window().mode != Window.MODE_FULLSCREEN else 0.0
	_title_bar.visible = not start
	_title_bar.reset_size()
	_title_bar.position = Vector2(left + buttons, PAD)
	_tools.reset_size()
	_tools.position = Vector2(size.x - _tools.size.x - PAD, PAD)
	_pad.reset_size()
	_pad.position = Vector2(size.x - _pad.size.x - PAD, size.y - _pad.size.y - PAD)
	var top := PAD if start else PAD + PILL + 10.0
	_inspector.visible = i > 0.01
	_inspector.position = Vector2(lerpf(-PANEL_W - 40.0, left, i), top)
	_inspector.size = Vector2(PANEL_W, minf(_insp_body.get_combined_minimum_size().y, size.y - top - PAD))
	_close.visible = not start
	_close.position = Vector2(PANEL_W - 44.0, 12.0)
	_results.size = Vector2(300, 0)
	_results.position = Vector2(_tools.position.x, PAD + PILL + GAP)
	_legend.visible = not start and map_mode > 0
	_legend.reset_size()
	var edge := maxf(0.0, _inspector.position.x + PANEL_W) if _inspector.visible else 0.0
	_legend.position = Vector2((edge + size.x - _legend.size.x) * 0.5, size.y - _legend.size.y - PAD)
	map.insets = Rect2(edge, 0.0, 0.0, 0.0)
	map.set_process(true)
	if _sheet:
		_sheet.size = size


## Opaque card for reading and deciding. Translucency is kept for the chrome over the map.
class Page extends PanelContainer:
	func _notification(what: int) -> void:
		if what == NOTIFICATION_THEME_CHANGED and not has_meta("busy"):
			set_meta("busy", true)
			var b := UI.box(UI.c("page"), 18, 0, 0)
			b.shadow_color = UI.c("shadow")
			b.shadow_size = 18
			b.shadow_offset = Vector2(0, 6)
			b.set_border_width_all(1)
			b.border_color = UI.c("separator")
			add_theme_stylebox_override("panel", b)
			remove_meta("busy")


# --- Views -----------------------------------------------------------------

func show_view(v: String, id := "") -> void:
	view = v
	view_id = id
	var start := v == "start"
	_title_bar.visible = not start
	_tools.visible = not start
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
		map.show_world()   # after the layout, so the world fits beside the card
	_insp_scroll.scroll_vertical = 0


func refresh() -> void:
	paint_map()
	_fill_sidebar()
	_fill_toolbar()
	_fill_legend()
	var c: Control
	match view:
		"start": c = StartPanel.new(self)
		"briefing": c = Panels.briefing(self)
		"event":
			var e := sim._desk_item(view_id)
			c = Panels.briefing(self) if e.is_empty() else Panels.event(self, e)
		"policy": c = Panels.policy(self, view_id)
		"proposals": c = Panels.proposals(self)
		"area": c = Panels.area(self, view_id)
		"diplomacy": c = Panels.diplomacy(self)
		"region": c = Panels.region(REGIONS[view_id])
		"country": c = Panels.country(self, view_id)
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
	map.select(id)
	_reveal(id)
	show_view("country", id)


## Flies only when the country is off screen or too small to see.
func _reveal(id: String) -> void:
	var l: Array = map.index["countries"][id]["label"]
	var at := map.to_screen(Vector2(l[0], l[1]))
	var free := Rect2(map.insets.position, size - map.insets.position - map.insets.size).grow(-40)
	if not free.has_point(at) or float(l[2]) * map._layer.scale.x < 4.0:
		map.focus_country(id)


func _fill_sidebar() -> void:
	for k in _side_list.get_children():
		_side_list.remove_child(k)
		k.queue_free()
	if view == "start":
		return
	var open_desk := (sim.s["desk"] as Array).filter(func(e: Dictionary) -> bool: return decision_index("event", e["uid"]) < 0).size()
	_side_list.add_child(_nav("Briefing", "newspaper", "briefing", "", open_desk, ["event"]))
	_side_list.add_child(_nav("Proposals", "scroll-text", "proposals", "", 0, ["policy"]))
	var gap := Control.new()
	gap.custom_minimum_size.y = UI.S4
	_side_list.add_child(gap)
	for a: String in Panels.AREAS:
		_side_list.add_child(_nav(Panels.AREAS[a][0], Panels.AREAS[a][1], "area", a))
	_side_list.add_child(_nav("Diplomacy", "handshake", "diplomacy", "", 0, ["country"]))


func _nav(title: String, icon: String, v: String, id: String, count := 0, also: Array = []) -> Button:
	var here := (view == v and (view_id == id or id == "")) or view in also
	var row := UI.hbox(UI.S2, [UI.glyph(icon, 16, "accent_text"), UI.text(title, "Body")])
	if count > 0:
		row.add_child(UI.text(str(count), "Headline", "secondary", false))
	var b := Rows.Cell.new(row, "Row", 8, 7)
	b.toggle_mode = true
	b.button_pressed = here
	b.accessibility_name = title + (", %d waiting" % count if count > 0 else "")
	b.set_meta("nav", v + ":" + id)
	b.pressed.connect(func() -> void:
		show_view(v, id)
		_refocus(v + ":" + id))
	return b


## The sidebar is rebuilt on each change; keyboard focus must survive that.
func _refocus(tag: String) -> void:
	for k in _side_list.get_children():
		if k.get_meta("nav", "") == tag:
			(k as Control).grab_focus()


func _fill_toolbar() -> void:
	if view == "start":
		return
	_title.text = names[sim.s["player"]]
	for k in _stats.get_children():
		_stats.remove_child(k)
		k.queue_free()
	for spec: Array in [["approval", "politics"]]:
		var m: String = spec[0]
		var row := UI.hbox(UI.S1, [UI.text(Fmt.NAMES[m], "Callout", "secondary", false), UI.text(Fmt.metric(m, sim.me()[m]).replace(" of 100", ""), "Headline", "label", false)])
		if int(sim.s["month"]) > 0:
			var d := float(sim.s["report"]["after"][m]) - float(sim.s["report"]["before"][m])
			if absf(d) >= 0.05:
				row.add_child(_arrow(d, Fmt.GOOD[m]))
		var b := Rows.Cell.new(row, "Plain", 8, 6, true)
		b.accessibility_name = "%s %s" % [Fmt.NAMES[m], Fmt.metric(m, sim.me()[m])]
		b.pressed.connect(func() -> void: show_view("area", spec[1]))
		_stats.add_child(b)
	var used: int = sim.s["chosen"].size()
	_end.text = "End Month" if sim.s["over"].is_empty() else "Continue"
	_end.tooltip_text = "%d of 3 decisions made" % used
	_end.accessibility_description = _end.tooltip_text
	_dots.used = used
	_dots.visible = sim.s["over"].is_empty()
	_dots.queue_redraw()


func _arrow(d: float, good: int) -> Glyph:
	return UI.glyph("arrow-up-right" if d > 0 else "arrow-down-right", 12, "secondary" if good == 0 else ("good" if (d > 0) == (good > 0) else "bad"))


# --- Map colours -----------------------------------------------------------

func _map_value(id: String) -> float:
	match map_mode:
		1: return sim.rel(sim.s["player"], id) / 70.0
		2: return (float(sim.s["c"][id]["growth"]) - 2.0) / 5.0
	return (float(sim.s["c"][id]["stability"]) - 50.0) / 45.0


func _map_word(id: String) -> String:
	if REGIONS.has(id):
		return "Not playable"
	if view == "start" or sim.s.is_empty():
		return ""
	match map_mode:
		0, 1: return "Your country" if id == sim.s["player"] else sim.relation_word(sim.rel(sim.s["player"], id))
		2: return "Growth " + Fmt.metric("growth", sim.s["c"][id]["growth"])
	return "Stability " + Fmt.metric("stability", sim.s["c"][id]["stability"])


func paint_map() -> void:
	var out := {}
	for id: String in names:
		if view == "start":
			break
		if map_mode == 0 or (id == sim.s["player"] and map_mode == 1):
			if id == sim.s["player"]:
				out[id] = Color(UI.c("accent"), 0.2 if map_mode == 0 else 0.7)
			continue
		var v := clampf(_map_value(id), -1.0, 1.0)
		out[id] = Color(UI.c("mid").lerp(UI.c("high") if v > 0 else UI.c("low"), pow(absf(v), 0.8)), 0.8)
	map.paint(out)
	if view != "start":
		map.set_home(sim.s["player"])
		map.wars = (sim.s["wars"] as Array).map(func(w: Dictionary) -> Array: return [w["a"], w["b"]])


func _fill_legend() -> void:
	for k in _legend.get_children():
		_legend.remove_child(k)
		k.queue_free()
	if view == "start" or map_mode == 0:
		return
	var ends: Array = [["Hostile", "Allied"], ["Shrinking", "Booming"], ["Fragile", "Firm"]][map_mode - 1]
	_legend.add_child(UI.pad(UI.hbox(UI.S2, [UI.text(MAP_MODES[map_mode], "Headline", "label", false), UI.text(ends[0], "Callout", "secondary", false), Ramp.new(), UI.text(ends[1], "Callout", "secondary", false)]), 14, 8, 14, 8))


class Ramp extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(88, 8)
		size_flags_vertical = SIZE_SHRINK_CENTER
		mouse_filter = MOUSE_FILTER_IGNORE
	func _draw() -> void:
		for i in 7:
			var v := (i - 3) / 3.0
			draw_rect(Rect2(i * size.x / 7.0, 0, size.x / 7.0 - 1, size.y), UI.c("mid").lerp(UI.c("high") if v > 0 else UI.c("low"), pow(absf(v), 0.8)))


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
	_title.accessibility_live = AccessibilityServer.LIVE_POLITE
	_title.accessibility_description = t


# --- Commands --------------------------------------------------------------

func _make_commands() -> void:
	# id: [title, key, needs a game]
	var alt_toggle: int = KEY_S | KEY_MASK_CTRL | KEY_MASK_META if _mac else KEY_B | KEY_MASK_CTRL
	_commands = {
		"new": ["New Game…", KEY_N | KEY_MASK_CMD_OR_CTRL, true], "open": ["Open…", KEY_O | KEY_MASK_CMD_OR_CTRL, false], "save": ["Save As…", KEY_S | KEY_MASK_CMD_OR_CTRL | KEY_MASK_SHIFT, true],
		"undo": ["Undo Decision", KEY_Z | KEY_MASK_CMD_OR_CTRL, true], "end_month": ["End Month", KEY_ENTER | KEY_MASK_CMD_OR_CTRL, true], "find": ["Find Country…", KEY_F | KEY_MASK_CMD_OR_CTRL, true],
		"briefing": ["Briefing", KEY_1 | KEY_MASK_CMD_OR_CTRL, true], "economy": ["Economy", KEY_2 | KEY_MASK_CMD_OR_CTRL, true], "politics": ["Politics", KEY_3 | KEY_MASK_CMD_OR_CTRL, true],
		"security": ["Security", KEY_4 | KEY_MASK_CMD_OR_CTRL, true], "diplomacy": ["Diplomacy", KEY_5 | KEY_MASK_CMD_OR_CTRL, true],
		"sidebar": ["Show or Hide Sidebar", alt_toggle, true], "inspector": ["Show or Hide Inspector", KEY_I | KEY_MASK_CMD_OR_CTRL | KEY_MASK_ALT, true],
		"zoom_in": ["Zoom In", KEY_EQUAL | KEY_MASK_CMD_OR_CTRL, false], "zoom_out": ["Zoom Out", KEY_MINUS | KEY_MASK_CMD_OR_CTRL, false], "world": ["Show Whole World", KEY_0 | KEY_MASK_CMD_OR_CTRL, false],
		"home": ["Show Your Country", KEY_H | KEY_MASK_CMD_OR_CTRL | KEY_MASK_SHIFT, true],
		"fullscreen": ["Full Screen", KEY_F | KEY_MASK_CTRL | KEY_MASK_META if _mac else KEY_F11, false], "settings": ["Settings…", KEY_COMMA | KEY_MASK_CMD_OR_CTRL, false],
		"about": ["Sources and Licences", 0, false], "quit": ["Quit Statecraft" if _mac else "Exit", KEY_Q | KEY_MASK_CMD_OR_CTRL, false],
	}
	var layout := {"Game": ["new", "open", "save", "", "end_month", "undo", "", "settings", "about", "", "quit"], "View": ["sidebar", "inspector", "", "zoom_in", "zoom_out", "world", "home", "", "fullscreen"], "Go": ["find", "", "briefing", "economy", "politics", "security", "diplomacy"]}
	if NativeMenu.has_feature(NativeMenu.FEATURE_GLOBAL_MENU):
		var bar := MenuBar.new()
		for title: String in layout:
			bar.add_child(_menu(title, layout[title]))
		add_child(bar)
	_more = _menu("More", layout["Go"].slice(2) + [""] + layout["Game"] + [""] + layout["View"])
	add_child(_more)


func _menu(title: String, items: Array) -> PopupMenu:
	var m := PopupMenu.new()
	m.name = title
	m.transparent_bg = true
	for id: String in items:
		if id == "":
			m.add_separator()
		else:
			m.add_item(_commands[id][0], _commands.keys().find(id), _commands[id][1])
	m.id_pressed.connect(func(i: int) -> void: run(_commands.keys()[i]))
	return m


func _popup_more(from: Control) -> void:
	for i in _more.item_count:
		if not _more.is_item_separator(i):
			_more.set_item_disabled(i, not _can(_commands.keys()[_more.get_item_id(i)]))
	var at := from.get_screen_position() + Vector2(from.size.x, from.size.y + 10) * get_window().content_scale_factor
	_more.reset_size()
	_more.popup(Rect2i(Vector2i(at) - Vector2i(_more.size.x, 0), Vector2i.ZERO))


func _can(id: String) -> bool:
	if _sheet and id not in ["quit", "fullscreen"]:
		return false
	if view == "start" and _commands[id][2]:
		return false
	return not (id == "undo" and sim.s["chosen"].is_empty())


func _shortcut_input(e: InputEvent) -> void:
	if not (e is InputEventKey) or not e.pressed or e.echo or _commands.is_empty():
		return
	var k := e as InputEventKey
	if k.keycode == KEY_ESCAPE:
		if _sheet: close_sheet()
		elif _search.visible: _end_search()
		elif view != "start" and _slide["insp"].target.x > 0.5: run("inspector")
		get_viewport().set_input_as_handled()
		return
	var code := k.get_keycode_with_modifiers()
	for id: String in _commands:
		var want: int = _commands[id][1]
		if want & KEY_MASK_CMD_OR_CTRL:
			want = (want & ~KEY_MASK_CMD_OR_CTRL) | (KEY_MASK_META if _mac else KEY_MASK_CTRL)
		if want != 0 and code == want and _can(id):
			get_viewport().set_input_as_handled()
			run(id)
			return


func run(id: String) -> void:
	if not _can(id):
		return
	match id:
		"end_month": end_month()
		"undo": undecide(sim.s["chosen"].size() - 1)
		"new": sheet("Start a new game?", "Your current game stays in the autosave until the new one begins.", [["Cancel", "Bordered", close_sheet], ["New Game", "Prominent", func() -> void:
			close_sheet()
			show_view("start")]])
		"open": _file_dialog(false)
		"save": _file_dialog(true)
		"find":
			_search.visible = true
			_find.visible = false
			_layout()
			_search.grab_focus()
		"briefing", "diplomacy": show_view(id)
		"economy", "politics", "security": show_view("area", id)
		"sidebar":
			_slide["side"].target.x = 0.0 if _slide["side"].target.x > 0.5 else 1.0
			Prefs.put("sidebar", _slide["side"].target.x > 0.5)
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
	_autosave()
	map.focus_country(id)
	show_view("briefing")


func end_month() -> void:
	if not sim.s["over"].is_empty():
		Sheets.over(self)
		return
	sim.end_month()
	_autosave()
	show_view("briefing")
	say("%s. Briefing ready." % sim.date_text())
	if not sim.s["over"].is_empty():
		Sheets.over(self)


func resume(path: String) -> void:
	var got := Saves.read(path)
	if got.has("error"):
		sheet("This game can’t be opened", got["error"], [["OK", "Prominent", close_sheet]])
		return
	sim.restore(got["state"])
	map.focus_country(sim.s["player"])
	show_view("briefing")
	if not sim.s["over"].is_empty():
		Sheets.over(self)


func _meta() -> Dictionary:
	return {"country": names[sim.s["player"]], "date": sim.date_text(), "saved": Time.get_datetime_string_from_system()}


func _autosave() -> void:
	var err := Saves.write(AUTOSAVE, sim.snapshot(), _meta())
	if err != OK:
		sheet("The game could not be saved", "%s. Check that there is free disk space." % error_string(err), [["OK", "Prominent", close_sheet]])


func _file_dialog(saving: bool) -> void:
	var done := func(ok: bool, paths: PackedStringArray, _f: int) -> void:
		if not ok or paths.is_empty():
			return
		if saving:
			var p := paths[0] if paths[0].ends_with(".statecraft") else paths[0] + ".statecraft"
			var err := Saves.write(p, sim.snapshot(), _meta())
			if err != OK:
				sheet("The game could not be saved", error_string(err), [["OK", "Prominent", close_sheet]])
		else:
			resume(paths[0])
	var file := "%s %s.statecraft" % [names[sim.s["player"]], sim.date_text()] if saving else ""
	var mode := DisplayServer.FILE_DIALOG_MODE_SAVE_FILE if saving else DisplayServer.FILE_DIALOG_MODE_OPEN_FILE
	var err := DisplayServer.file_dialog_show("Save Game" if saving else "Open Game", OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS), file, false, mode, ["*.statecraft;Statecraft Game"], done)
	if err != OK:
		sheet("No file chooser available", "This system offers no file chooser. Your game is saved automatically each month.", [["OK", "Prominent", close_sheet]])


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_quit()


func _quit() -> void:
	var w := get_window()
	Prefs.put("window", [w.mode == Window.MODE_MAXIMIZED, w.size, w.position])
	if map and view != "start" and not sim.s.is_empty():
		_autosave()
	get_tree().quit()


# --- Search ----------------------------------------------------------------

func matches(q: String, limit: int) -> Array:
	var t := _plain(q.strip_edges())
	var hits := []
	for id: String in names:
		var n := _plain(names[id])
		var extra := _plain("%s %s %s" % [sim.data[id]["capital"], sim.data[id].get("official", ""), id])
		var score := 0 if n.begins_with(t) else (1 if (" " + n).contains(" " + t) else (2 if n.contains(t) else (3 if extra.contains(t) else -1)))
		if score >= 0:
			hits.append([score, names[id], id])
	hits.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1].naturalnocasecmp_to(b[1]) < 0))
	return hits.slice(0, limit).map(func(h: Array) -> String: return h[2])


static func _plain(t: String) -> String:
	var out := t.to_lower()
	for pair: Array in [["áàâãäå", "a"], ["éèêë", "e"], ["íìîï", "i"], ["óòôõöø", "o"], ["úùûü", "u"], ["ç", "c"], ["ñ", "n"], ["ş", "s"], ["’'-.", " "]]:
		for ch: String in pair[0]:
			out = out.replace(ch, pair[1])
	return out


func _refresh_results() -> void:
	for k in _result_list.get_children():
		_result_list.remove_child(k)
		k.queue_free()
	var q := _search.text
	_results.visible = q.strip_edges() != ""
	if not _results.visible:
		return
	var hits := matches(q, 7)
	for id: String in hits:
		var b := Panels.country_row(self, id)
		b.pressed.connect(_end_search)
		_result_list.add_child(b)
	if hits.is_empty():
		_result_list.add_child(UI.pad(UI.text("No country matches “%s”." % q, "Body", "secondary"), 8, 8, 8, 8))
	_layout()


func _search_key(e: InputEvent) -> void:
	if e.is_action_pressed("ui_down") and _result_list.get_child_count() > 0:
		(_result_list.get_child(0) as Control).grab_focus()
		_search.accept_event()


func _open_first_result() -> void:
	var hits := matches(_search.text, 1)
	if not hits.is_empty():
		_end_search()
		open_country(hits[0])


func _end_search() -> void:
	_hide_search()
	map.grab_focus(true)


func _close_results_if_idle() -> void:
	var f := get_viewport().gui_get_focus_owner()
	if f == null or not (_results.is_ancestor_of(f) or f == _search):
		_hide_search()


func _hide_search() -> void:
	_search.text = ""
	_search.visible = false
	_find.visible = true
	_results.visible = false
	_layout()


# --- Sheets ----------------------------------------------------------------

## Modal card with a message, optional content and buttons: [[title, kind, action], ...].
func sheet(title: String, message: String, buttons: Array, body: Control = null, width := 400.0) -> void:
	if _sheet:
		close_sheet()
	_sheet = Control.new()
	_sheet.size = size
	_sheet.accessibility_name = title
	var dim := ColorRect.new()
	dim.color = UI.c("dim")
	dim.set_anchors_preset(PRESET_FULL_RECT)
	_sheet.add_child(dim)
	var mid := CenterContainer.new()
	mid.set_anchors_preset(PRESET_FULL_RECT)
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_sheet.add_child(copy)
	var card := Glass.new(0, 22)
	card.custom_minimum_size.x = width
	var content := UI.vbox(UI.S3, [UI.text(title, "Title2")])
	if message != "":
		content.add_child(UI.text(message, "Body", "secondary"))
	if body:
		content.add_child(body)
	var row := UI.hbox(UI.S2)
	row.alignment = BoxContainer.ALIGNMENT_END
	var main_button: Button
	for spec: Array in buttons:
		var b := UI.button(spec[0], spec[1])
		b.pressed.connect(spec[2])
		row.add_child(b)
		if main_button == null or spec[1] == "Prominent":
			main_button = b
	content.add_child(UI.pad(row, 0, UI.S2, 0, 0))
	card.add_child(UI.pad(content, 24, 24, 24, 20))
	mid.add_child(card)
	_sheet.add_child(mid)
	add_child(_sheet)
	for n: Control in [map, _sidebar, _inspector, _title_bar, _tools, _pad, _legend, _results]:
		n.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	main_button.grab_focus()
	if not UI.reduce_motion:
		_sheet.modulate.a = 0.0
		create_tween().tween_property(_sheet, "modulate:a", 1.0, 0.14)


func close_sheet() -> void:
	if _sheet == null:
		return
	_sheet.queue_free()
	_sheet = null
	for n: Control in [map, _sidebar, _inspector, _title_bar, _tools, _pad, _legend, _results]:
		n.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	map.grab_focus(true)


# --- Facts -----------------------------------------------------------------

func fact_rows(id: String) -> Array:
	if facts == null:
		return []
	return facts.rows(id)
