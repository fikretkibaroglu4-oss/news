class_name Commands
extends RefCounted
## Every command with its title, shortcut and menu place. Main.run() carries them out.

var app: Main
var table: Dictionary = {}     ## id: [title, key, needs a game]
var more: PopupMenu
var mac := OS.get_name() == "macOS"


func _init(main: Main) -> void:
	app = main
	# id: [title, key, needs a game]
	var alt_toggle: int = KEY_S | KEY_MASK_CTRL | KEY_MASK_META if mac else KEY_B | KEY_MASK_CTRL
	table = {
		"new": ["New Game…", KEY_N | KEY_MASK_CMD_OR_CTRL, true], "open": ["Open…", KEY_O | KEY_MASK_CMD_OR_CTRL, false], "save": ["Save As…", KEY_S | KEY_MASK_CMD_OR_CTRL | KEY_MASK_SHIFT, true],
		"undo": ["Undo Decision", KEY_Z | KEY_MASK_CMD_OR_CTRL, true], "end_month": ["End Month", KEY_ENTER | KEY_MASK_CMD_OR_CTRL, true], "find": ["Search…", KEY_F | KEY_MASK_CMD_OR_CTRL, false],
		"back": ["Back", KEY_BRACKETLEFT | KEY_MASK_CMD_OR_CTRL, false], "goals": ["Goals…", KEY_G | KEY_MASK_CMD_OR_CTRL, true],
		"overview": ["Overview", KEY_1 | KEY_MASK_CMD_OR_CTRL, true], "economy": ["Economy", KEY_2 | KEY_MASK_CMD_OR_CTRL, true], "society": ["Society", KEY_3 | KEY_MASK_CMD_OR_CTRL, true], "politics": ["Politics", KEY_4 | KEY_MASK_CMD_OR_CTRL, true],
		"security": ["Security", KEY_5 | KEY_MASK_CMD_OR_CTRL, true], "diplomacy": ["Diplomacy", KEY_6 | KEY_MASK_CMD_OR_CTRL, true],
		"insights": ["Insights", KEY_E | KEY_MASK_CMD_OR_CTRL, true], "draft": ["New Decision…", KEY_D | KEY_MASK_CMD_OR_CTRL, true], "cabinet": ["Cabinet", KEY_7 | KEY_MASK_CMD_OR_CTRL, true], "projects": ["Projects", KEY_8 | KEY_MASK_CMD_OR_CTRL, true], "war": ["War", KEY_9 | KEY_MASK_CMD_OR_CTRL, true], "rival": ["Your Opponent", KEY_R | KEY_MASK_CMD_OR_CTRL, true],
		"sidebar": ["Narrow or Widen the Sidebar", alt_toggle, true], "inspector": ["Show or Hide Details", KEY_I | KEY_MASK_CMD_OR_CTRL | KEY_MASK_ALT, true],
		"zoom_in": ["Zoom In", KEY_EQUAL | KEY_MASK_CMD_OR_CTRL, false], "zoom_out": ["Zoom Out", KEY_MINUS | KEY_MASK_CMD_OR_CTRL, false], "world": ["Show Whole World", KEY_0 | KEY_MASK_CMD_OR_CTRL, false],
		"home": ["Show Your Country", KEY_H | KEY_MASK_CMD_OR_CTRL | KEY_MASK_SHIFT, true],
		"fullscreen": ["Full Screen", KEY_F | KEY_MASK_CTRL | KEY_MASK_META if mac else KEY_F11, false], "settings": ["Settings…", KEY_COMMA | KEY_MASK_CMD_OR_CTRL, false],
		"about": ["Sources and Licences", 0, false], "quit": ["Quit Statecraft" if mac else "Exit", KEY_Q | KEY_MASK_CMD_OR_CTRL, false],
	}
	var layout := {"Game": ["new", "open", "save", "", "end_month", "undo", "", "settings", "about", "", "quit"], "View": ["sidebar", "inspector", "", "zoom_in", "zoom_out", "world", "home", "", "fullscreen"], "Go": ["back", "find", "", "overview", "goals", "rival", "insights", "", "draft", "cabinet", "projects", "war", "", "economy", "society", "politics", "security", "diplomacy"]}
	if NativeMenu.has_feature(NativeMenu.FEATURE_GLOBAL_MENU):
		var bar := MenuBar.new()
		for title: String in layout:
			bar.add_child(_menu(title, layout[title]))
		app.add_child(bar)
	more = _menu("More", layout["Go"].slice(2) + [""] + layout["Game"] + [""] + layout["View"])
	app.add_child(more)


func _menu(title: String, items: Array) -> PopupMenu:
	var m := PopupMenu.new()
	m.name = title
	m.transparent_bg = true
	for id: String in items:
		if id == "":
			m.add_separator()
		else:
			m.add_item(table[id][0], table.keys().find(id), table[id][1])
	m.id_pressed.connect(func(i: int) -> void: app.run(table.keys()[i]))
	return m


func popup(from: Control) -> void:
	for i in more.item_count:
		if not more.is_item_separator(i):
			more.set_item_disabled(i, not can(table.keys()[more.get_item_id(i)]))
	var at := from.get_screen_position() + Vector2(from.size.x, from.size.y + 10) * app.get_window().content_scale_factor
	more.reset_size()
	more.popup(Rect2i(Vector2i(at) - Vector2i(more.size.x, 0), Vector2i.ZERO))


## A tooltip that also teaches the shortcut.
func hint(id: String, title: String) -> String:
	if not table.has(id) or int(table[id][1]) == 0:
		return title
	var e := InputEventKey.new()
	var key: int = table[id][1]
	e.keycode = (key & KEY_CODE_MASK) as Key
	e.command_or_control_autoremap = key & KEY_MASK_CMD_OR_CTRL != 0
	e.shift_pressed = key & KEY_MASK_SHIFT != 0
	e.alt_pressed = key & KEY_MASK_ALT != 0
	return "%s  %s" % [title, e.as_text_keycode()]


func can(id: String) -> bool:
	if id == "back" and app.back.is_empty() and (app.view != "start" or app.view_id == ""):
		return false
	if app.has_sheet() and id not in ["quit", "fullscreen"]:
		return false
	if app.view == "start" and table[id][2]:
		return false
	if id == "war" and app.sim.at_war(app.sim.s["player"]).is_empty():
		return false
	return not (id == "undo" and app.sim.s["chosen"].is_empty())


## The command a key press stands for, or "" when there is none or it is not available now.
func for_key(k: InputEventKey) -> String:
	var code := k.get_keycode_with_modifiers()
	for id: String in table:
		var want: int = table[id][1]
		if want & KEY_MASK_CMD_OR_CTRL:
			want = (want & ~KEY_MASK_CMD_OR_CTRL) | (KEY_MASK_META if mac else KEY_MASK_CTRL)
		if want != 0 and code == want and can(id):
			return id
	return ""
