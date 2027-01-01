class_name Rows
## Composite controls built from the same tokens.


## A button that contains laid-out content and grows with it.
class Cell extends Button:
	var box: MarginContainer
	var hug: bool   ## width follows the content instead of the parent
	func _init(content: Control, kind: String, h: int, v: int, hug_ := false) -> void:
		hug = hug_
		theme_type_variation = kind
		box = UI.pad(content, h, v, h, v)
		box.set_anchors_preset(Control.PRESET_FULL_RECT)
		_ignore(box)
		add_child(box)
		box.minimum_size_changed.connect(_fit)
		_fit()
	func _fit() -> void:
		var m := box.get_combined_minimum_size()
		custom_minimum_size = Vector2(m.x if hug else 0.0, maxf(UI.CONTROL_H, m.y))
	func _ignore(n: Node) -> void:
		if n is Control:
			(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		for k in n.get_children():
			_ignore(k)


class Spark extends Control:
	var points: PackedFloat32Array
	func _init(values: Array, size_ := Vector2(72, 24)) -> void:
		for v: Variant in values:
			points.append(float(v))
		custom_minimum_size = size_
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		if points.size() < 2:
			return
		var lo := points[0]
		var hi := points[0]
		for v in points:
			lo = minf(lo, v)
			hi = maxf(hi, v)
		var span := maxf(hi - lo, 0.4)
		var mid := (hi + lo) * 0.5
		var line := PackedVector2Array()
		for i in points.size():
			line.append(Vector2(2 + (size.x - 6) * i / (points.size() - 1), size.y * 0.5 - (points[i] - mid) / span * (size.y - 6)))
		draw_polyline(line, UI.c("secondary"), 1.5, true)
		draw_circle(line[-1], 2.5, UI.c("accent_text"), true, -1, true)


class Meter extends Control:
	var value: float
	func _init(v: float) -> void:
		value = v
		custom_minimum_size = Vector2(0, 6)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		draw_style_box(UI.box(UI.c("fill_press"), 3), Rect2(Vector2.ZERO, size))
		draw_style_box(UI.box(UI.c("accent"), 3), Rect2(Vector2.ZERO, Vector2(maxf(6, size.x * clampf(value, 0, 1)), size.y)))


## Two to five mutually exclusive choices.
class Segmented extends PanelContainer:
	signal picked(index: int)
	func _init(titles: Array, current: int, label: String) -> void:
		accessibility_name = label
		var group := ButtonGroup.new()
		var row := UI.hbox(2)
		for i in titles.size():
			var b := UI.button(titles[i], "Segment")
			b.toggle_mode = true
			b.button_group = group
			b.button_pressed = i == current
			b.custom_minimum_size = Vector2(0, 26)
			b.pressed.connect(func() -> void: picked.emit(i))
			row.add_child(b)
		add_child(row)
	func _notification(what: int) -> void:
		if what == NOTIFICATION_THEME_CHANGED and not has_meta("busy"):
			set_meta("busy", true)
			add_theme_stylebox_override("panel", UI.box(UI.c("fill"), 16, 3, 3))
			remove_meta("busy")


## Change with sign, arrow and colour; never colour alone.
static func delta(v: float, unit: String, good_up: int, digits := 1) -> HBoxContainer:
	var flat := absf(v) < 0.05
	var role := "secondary" if flat or good_up == 0 else ("good" if (v > 0) == (good_up > 0) else "bad")
	var box := UI.hbox(2, [UI.glyph("minus" if flat else ("arrow-up-right" if v > 0 else "arrow-down-right"), 12, role),
		UI.text("No change" if flat else Fmt.signed(v, digits) + unit, "Caption", role, false)])
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return box


static func section(title: String, accent := false) -> Control:
	return UI.pad(UI.text(title, "Title2", "accent_text" if accent else "label"), 0, UI.S2, 0, 0)


## Label on the left, value on the right.
static func fact(name_: String, value: String, note := "") -> Control:
	var right := UI.text(value, "Body", "label")
	right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.size_flags_stretch_ratio = 1.4
	var row := UI.hbox(UI.S3, [UI.text(name_, "Body", "secondary"), right])
	if note == "":
		return row
	return UI.vbox(2, [row, UI.text(note, "Caption", "secondary")])


static func card(child: Control) -> PanelContainer:
	var p := Card.new()
	p.add_child(child)
	return p


class Card extends PanelContainer:
	var tight := false
	func _notification(what: int) -> void:
		if what == NOTIFICATION_THEME_CHANGED and not has_meta("busy"):
			set_meta("busy", true)
			add_theme_stylebox_override("panel", UI.box(UI.c("surface"), 14, 4 if tight else 16, 4 if tight else 12))
			remove_meta("busy")


## Hairline between things of equal rank.
class Line extends Control:
	var upright: bool
	func _init(upright_ := false) -> void:
		upright = upright_
		custom_minimum_size = Vector2(1, 0) if upright else Vector2(0, 1)
		mouse_filter = MOUSE_FILTER_IGNORE
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), UI.c("separator"))


## The facts that matter, side by side between two lines: small label, strong value, and the last change.
static func strip(items: Array) -> Control:
	var row := UI.hbox(UI.S3)
	for it: Array in items:
		if row.get_child_count() > 0:
			row.add_child(Line.new(true))
		var value := UI.hbox(3, [UI.text(it[1], "Title3", "label", false)])
		if it.size() > 2 and absf(float(it[2])) >= 0.05:
			var up := float(it[2]) > 0.0
			value.add_child(UI.glyph("arrow-up" if up else "arrow-down", 12, "secondary" if int(it[3]) == 0 else ("good" if up == (int(it[3]) > 0) else "bad")))
		var cell := UI.vbox(1, [UI.text(it[0], "Caption", "secondary", false), value])
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(cell)
	return UI.vbox(UI.S3, [Line.new(), row, Line.new()])


## Rows in one white card, divided by hairlines.
static func list(rows: Array) -> Control:
	var box := UI.vbox(UI.S2 + 1)
	for i in rows.size():
		if i > 0:
			box.add_child(Line.new())
		box.add_child(rows[i])
	return card(box)


## Rows that can be pressed, in one white card with lines between them.
static func group(rows: Array) -> Control:
	var box := UI.vbox(0)
	for i in rows.size():
		if i > 0:
			box.add_child(UI.pad(Line.new(), 12, 0, 12, 0))
		box.add_child(rows[i])
	var p := Card.new()
	p.tight = true
	p.add_child(box)
	return p


## Square action: icon above its name. Solid blue once chosen.
class Tile extends Button:
	var decided := false   ## shows a small tick in the corner
	func _init(title: String, icon_: String, on := false, grave := false) -> void:
		theme_type_variation = "Tile"
		custom_minimum_size = Vector2(0, 56)
		size_flags_horizontal = SIZE_EXPAND_FILL
		toggle_mode = true
		button_pressed = on
		accessibility_name = title
		var role := "on_accent" if on else ("bad" if grave else "accent_text")
		var words := UI.text(title, "Caption", role, false)
		words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		words.clip_text = true
		words.size_flags_horizontal = SIZE_EXPAND_FILL
		var box := UI.pad(UI.vbox(3, [UI.glyph(icon_, 18, role), words]), 2, 9, 2, 7)
		box.set_anchors_preset(PRESET_FULL_RECT)
		box.mouse_filter = MOUSE_FILTER_IGNORE
		for k in box.get_children():
			(k as Control).mouse_filter = MOUSE_FILTER_IGNORE
		words.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(box)
	func _draw() -> void:
		if decided:
			var role := "on_accent" if button_pressed else "accent_text"
			draw_texture_rect(UI.icon("circle-check", 14), Rect2(size.x - 19, 5, 14, 14), false, UI.c(role))


## What a choice is expected to do: name and arrow, coloured by whether that is welcome.
static func chips(items: Array) -> Control:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 10)
	flow.add_theme_constant_override("v_separation", 2)
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for it: Array in items:
		var up := float(it[1]) > 0.0
		var role := "secondary" if int(it[2]) == 0 else ("good" if up == (int(it[2]) > 0) else "bad")
		var arrows := UI.hbox(0)
		for i: int in it[3]:
			arrows.add_child(UI.glyph("arrow-up" if up else "arrow-down", 11, role))
		flow.add_child(UI.hbox(2, [UI.text(it[0], "Caption", role, false), arrows]))
	return flow


## Title that opens and closes its content. Closed unless the person opened it before.
class Disclosure extends VBoxContainer:
	static var opened: Dictionary = {}
	var _body: Control
	var _build: Callable
	var _button: Button
	var _key: String
	func _init(title: String, key: String, build: Callable) -> void:
		_key = key
		_build = build
		size_flags_horizontal = SIZE_EXPAND_FILL
		add_theme_constant_override("separation", UI.S2)
		_button = UI.button(title, "Link", "chevron-right")
		_button.size_flags_horizontal = SIZE_SHRINK_BEGIN
		_button.toggle_mode = true
		_button.button_pressed = opened.get(key, false)
		_button.toggled.connect(func(on: bool) -> void:
			opened[_key] = on
			_apply())
		add_child(_button)
		_apply()
	func _apply() -> void:
		var on: bool = opened.get(_key, false)
		_button.icon = UI.icon("chevron-down" if on else "chevron-right")
		_button.accessibility_description = "Expanded" if on else "Collapsed"
		if on and _body == null:
			_body = _build.call()
			add_child(_body)
		if _body:
			_body.visible = on


## Three dots, one filled for each decision made this month.
class Dots extends Control:
	var used := 0
	func _init() -> void:
		custom_minimum_size = Vector2(34, 8)
		size_flags_vertical = SIZE_SHRINK_CENTER
		mouse_filter = MOUSE_FILTER_IGNORE
	func _draw() -> void:
		for i in 3:
			var at := Vector2(4 + i * 13, size.y * 0.5)
			if i < used:
				draw_circle(at, 4, UI.c("accent_text"), true, -1, true)
			else:
				draw_arc(at, 3.4, 0, TAU, 24, UI.c("tertiary"), 1.3, true)
