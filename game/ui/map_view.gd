class_name MapView
extends Control
## Full-window world map. Geometry is static; only colours, camera and overlays change.

signal country_pressed(id: String)
signal empty_pressed

var index: Dictionary
var ids: PackedStringArray
var names: Dictionary = {}          ## id -> display name; only these are interactive
var selected := "": set = select
var home := ""
var hovered := ""
var insets := Rect2()               ## x/y = left/top chrome, size = right/bottom chrome
var wars: Array = []
var legend_word := func(_id: String) -> String: return ""

var _cam: Spring                    ## x, y = map centre; z = log2(zoom)
var _tri_v: Dictionary = {}
var _tri_i: Dictionary = {}
var _rings: Dictionary = {}
var _layer := Node2D.new()
var _sea := MeshInstance2D.new()
var _lakes := MeshInstance2D.new()
var _fill := MeshInstance2D.new()
var _coast := MeshInstance2D.new()
var _border := MeshInstance2D.new()
var _outline := MeshInstance2D.new()
var _home_outline := MeshInstance2D.new()
var _palette := Image.create(256, 2, false, Image.FORMAT_RGBA8)
var _palette_tex: ImageTexture
var _fade := 1.0
var _colors: Dictionary = {}
var _meeting: Dictionary = {}       ## war marker positions, by pair
var _by_size: Array = []           ## ids, largest country first
var _widths: Dictionary = {}
var _dragging := false
var _drag_from := Vector2.ZERO
var _moved := 0.0
var _overlay := Control.new()
var _tip_font: Font


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	clip_contents = true
	accessibility_name = "World map"
	_load()
	_cam = Spring.new(Vector3(0, -40, log(0.42) / log(2.0)), 0.5)
	add_child(_layer)
	for n: MeshInstance2D in [_sea, _fill, _lakes, _coast, _border, _home_outline, _outline]:
		_layer.add_child(n)
	_palette_tex = ImageTexture.create_from_image(_palette)
	_fill.material = _shader("res://ui/map_fill.gdshader")
	(_fill.material as ShaderMaterial).set_shader_parameter("palette", _palette_tex)
	(_fill.material as ShaderMaterial).set_shader_parameter("land", load("res://assets/map/land.webp"))
	var water := QuadMesh.new()   # far larger than the world, so the sea never ends
	water.size = Vector2(40000, 40000)
	_sea.mesh = water
	_sea.material = _shader("res://ui/map_sea.gdshader")
	(_sea.material as ShaderMaterial).set_shader_parameter("floor_map", load("res://assets/map/sea.webp"))
	_lakes.material = _sea.material
	for n: MeshInstance2D in [_coast, _border, _outline, _home_outline]:
		n.material = _shader("res://ui/map_line.gdshader")
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)


func _shader(path: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	return m


func _load() -> void:
	index = JSON.parse_string(FileAccess.get_file_as_string("res://data/map.json"))
	var bin := FileAccess.get_file_as_bytes("res://data/map.bin")
	var all_v := PackedVector2Array()
	var all_uv := PackedVector2Array()
	var all_i := PackedInt32Array()
	var ring_lines: Array[PackedVector2Array] = []
	ids = PackedStringArray(index["countries"].keys())
	for n in ids.size():
		var c: Dictionary = index["countries"][ids[n]]
		var v := _points(bin, c["v"])
		var tri := bin.slice(int(c["i"][0]), int(c["i"][0]) + int(c["i"][1]) * 4).to_int32_array()
		var base := all_v.size()
		all_v.append_array(v)
		var own := PackedVector2Array()
		own.resize(v.size())
		own.fill(Vector2(n, 0))
		all_uv.append_array(own)
		for t in tri:
			all_i.append(t + base)
		_tri_v[ids[n]] = v
		_tri_i[ids[n]] = tri
		var rings: Array[PackedVector2Array] = []
		var at := 0
		for len_ in bin.slice(int(c["r"][0]), int(c["r"][0]) + int(c["r"][1]) * 4).to_int32_array():
			var r := v.slice(at, at + len_)
			r.append(r[0])
			rings.append(r)
			at += len_
		_rings[ids[n]] = rings
		ring_lines.append_array(rings)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = all_v
	arr[Mesh.ARRAY_TEX_UV] = all_uv
	arr[Mesh.ARRAY_INDEX] = all_i
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_fill.mesh = m
	_coast.mesh = _line_mesh(ring_lines)
	arr[Mesh.ARRAY_VERTEX] = _points(bin, index["lakes"]["v"])
	arr[Mesh.ARRAY_TEX_UV] = null
	arr[Mesh.ARRAY_INDEX] = bin.slice(int(index["lakes"]["i"][0]), int(index["lakes"]["i"][0]) + int(index["lakes"]["i"][1]) * 4).to_int32_array()
	var lake_mesh := ArrayMesh.new()
	lake_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_lakes.mesh = lake_mesh
	var lines: Array[PackedVector2Array] = []
	var bf := _points(bin, index["borders"]["v"])
	var p := 0
	for len_ in bin.slice(int(index["borders"]["l"][0]), int(index["borders"]["l"][0]) + int(index["borders"]["l"][1]) * 4).to_int32_array():
		lines.append(bf.slice(p, p + len_))
		p += len_
	_border.mesh = _line_mesh(lines)


func _points(bin: PackedByteArray, span: Array) -> PackedVector2Array:
	return bin.slice(int(span[0]), int(span[0]) + int(span[1]) * 4).to_vector2_array()


func _line_mesh(lines: Array[PackedVector2Array]) -> ArrayMesh:
	var most := 0
	for l in lines:
		most += maxi(0, l.size() - 1)
	var v := PackedVector2Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	v.resize(most * 4)
	uv.resize(most * 4)
	col.resize(most * 4)
	idx.resize(most * 6)
	var k := 0
	var n := 0
	for l in lines:
		for i in l.size() - 1:
			var a := l[i]
			var b := l[i + 1]
			if a.is_equal_approx(b):
				continue
			var side := (b - a).orthogonal().normalized()
			v[k] = a; v[k + 1] = a; v[k + 2] = b; v[k + 3] = b
			uv[k] = side; uv[k + 1] = side; uv[k + 2] = side; uv[k + 3] = side
			col[k] = Color(0, 1, 0); col[k + 1] = Color(1, 1, 0); col[k + 2] = Color(0, 0, 0); col[k + 3] = Color(1, 0, 0)
			idx[n] = k; idx[n + 1] = k + 1; idx[n + 2] = k + 2; idx[n + 3] = k + 1; idx[n + 4] = k + 3; idx[n + 5] = k + 2
			k += 4
			n += 6
	v.resize(k)
	uv.resize(k)
	col.resize(k)
	idx.resize(n)
	if v.is_empty():
		return null
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


# --- Public ----------------------------------------------------------------

## Cross-fades to new country tints. Alpha is strength; countries left out show plain terrain.
func paint(colors: Dictionary) -> void:
	_colors = colors
	for n in ids.size():
		_palette.set_pixel(n, 0, _palette.get_pixel(n, 1))
		_palette.set_pixel(n, 1, colors.get(ids[n], Color(UI.c("land"), 0.0)))
	_palette_tex.update(_palette)
	_fade = 1.0 if UI.reduce_motion else 0.0
	_restyle()
	set_process(true)


func select(id: String) -> void:
	if selected == id:
		return
	selected = id
	_outline.mesh = _line_mesh(_rings[id]) if _rings.has(id) else null
	accessibility_description = "%s selected. %s" % [names[id], legend_word.call(id)] if names.has(id) else "Arrow keys move between countries. Return opens one."
	queue_accessibility_update()
	_overlay.queue_redraw()


func set_home(id: String) -> void:
	home = id
	_home_outline.mesh = _line_mesh(_rings[id]) if _rings.has(id) else null


func focus_country(id: String) -> void:
	var f: Array = index["countries"][id]["frame"]
	var r := Rect2(f[0], f[1], f[2] - f[0], f[3] - f[1])
	var free := size - insets.position - insets.size
	var z := minf(free.x / maxf(r.size.x, 1.0), free.y / maxf(r.size.y, 1.0)) * 0.42
	_go(r.get_center(), clampf(z, _min_zoom(), 9.0))


func show_world() -> void:
	# The land is larger than the space beside the card: the Pacific may run under it, New Zealand stays in view.
	var z := maxf(_min_zoom(), minf((size.x - insets.position.x * 0.45) / 3330.0, size.y / 1500.0))
	_go(Vector2(1560.0 - (size.x - _view_center().x - 56.0) / z, -40), z)


func zoom_by(f: float, at := Vector2.INF) -> void:
	if at == Vector2.INF:
		at = _view_center()
	var z0 := exp2(_cam.target.z)
	var z1 := clampf(z0 * f, _min_zoom() * 0.9, 40.0)
	var world := Vector2(_cam.target.x, _cam.target.y) + (at - _view_center()) / z0
	var c := world - (at - _view_center()) / z1
	_cam.target = _bounded(Vector3(c.x, c.y, log2(z1)))
	set_process(true)


func is_moving() -> bool:
	return _cam.pos != _cam.target or _fade < 1.0


static func exp2(x: float) -> float:
	return pow(2.0, x)


static func log2(x: float) -> float:
	return log(x) / log(2.0)


# --- Camera ----------------------------------------------------------------

func _view_center() -> Vector2:
	return insets.position + (size - insets.position - insets.size) * 0.5


func _min_zoom() -> float:
	return maxf(0.18, minf((size.x - insets.position.x - insets.size.x) / 3450.0, size.y / 1620.0))


func _go(at: Vector2, z: float) -> void:
	_cam.target = _bounded(Vector3(at.x, at.y, log2(z)))
	set_process(true)


func _bounded(t: Vector3) -> Vector3:
	# The world fills the window where it can: no empty sea above the Arctic or below Antarctica, apart from the toolbar's height.
	var z := exp2(t.z)
	var top := -860.0 + (_view_center().y - 70.0) / z
	var bottom := 860.0 - (size.y - _view_center().y) / z
	return Vector3(clampf(t.x, -1750, 1750), clampf(t.y, top, bottom) if top < bottom else (top + bottom) * 0.5, t.z)


func _process(dt: float) -> void:
	var busy := _cam.step(minf(dt, 0.05))
	if _fade < 1.0:
		_fade = minf(1.0, _fade + dt / 0.25)
		(_fill.material as ShaderMaterial).set_shader_parameter("blend", smoothstep(0.0, 1.0, _fade))
		busy = true
	_place()
	if not busy and not _dragging:
		set_process(false)


func _place() -> void:
	var z := exp2(_cam.pos.z)
	_layer.scale = Vector2(z, z)
	_layer.position = _view_center() - Vector2(_cam.pos.x, _cam.pos.y) * z
	for n: MeshInstance2D in [_coast, _border, _outline, _home_outline]:
		(n.material as ShaderMaterial).set_shader_parameter("zoom", z)
	# Outlines thin out with distance so small islands stay islands.
	var near := clampf(z / 1.2, 0.35, 1.0)
	(_outline.material as ShaderMaterial).set_shader_parameter("width_px", 2.4 * near)
	(_home_outline.material as ShaderMaterial).set_shader_parameter("width_px", 1.8 * near)
	_overlay.queue_redraw()


func to_screen(p: Vector2) -> Vector2:
	return _layer.position + p * _layer.scale.x


func _restyle() -> void:
	for spec: Array in [[_coast, "coast", 0.5], [_border, "border", 0.8], [_outline, "accent_text", 1.8], [_home_outline, "accent_text", 1.3]]:
		var m: ShaderMaterial = (spec[0] as MeshInstance2D).material
		m.set_shader_parameter("line_color", UI.c(spec[1]))
		m.set_shader_parameter("width_px", spec[2])
	var f: ShaderMaterial = _fill.material
	f.set_shader_parameter("dark", 1.0 if UI.dark else 0.0)
	(_sea.material as ShaderMaterial).set_shader_parameter("deep", UI.c("sea"))
	(_sea.material as ShaderMaterial).set_shader_parameter("shallow", UI.c("shallow"))
	f.set_shader_parameter("hover_tint", Color(UI.c("label"), 0.07))
	f.set_shader_parameter("blend", _fade)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_RESIZED:
			if _cam.target.z < log2(_min_zoom()):
				_cam.target.z = log2(_min_zoom())
			set_process(true)
		NOTIFICATION_THEME_CHANGED:
			_restyle()
		NOTIFICATION_MOUSE_EXIT:
			_set_hover("")
		NOTIFICATION_FOCUS_ENTER, NOTIFICATION_FOCUS_EXIT:
			_overlay.queue_redraw()


# --- Overlay: labels, small states, wars ----------------------------------

func _draw_overlay() -> void:
	var z := _layer.scale.x
	var font := UI.font(600)
	var view := Rect2(Vector2.ZERO, size).grow(40)
	var used: Array[Rect2] = []
	if _by_size.is_empty():
		_by_size = names.keys()
		_by_size.sort_custom(func(a: String, b: String) -> bool: return float(index["countries"][a]["label"][2]) > float(index["countries"][b]["label"][2]))
	var order := _by_size.duplicate()
	for id: String in [home, selected]:
		if names.has(id):
			order.erase(id)
			order.push_front(id)
	for id: String in order:
		var l: Array = index["countries"][id]["label"]
		var at := to_screen(Vector2(l[0], l[1]))
		if not view.has_point(at):
			continue
		var r := float(l[2]) * z
		var dot := r < 2.6
		if (id == home or id == selected) and r < 9.0:
			_overlay.draw_arc(at, 8.0, 0, TAU, 32, UI.c("accent_text"), 2.0, true)
		var fs := clampi(int(9.0 + r * 0.13), 11, 17)
		var w := _width(font, names[id], fs)
		if not (r * 3.0 > w or id == selected or id == home or id == hovered or z > (3.4 if dot else 2.2)):
			continue
		# On a strongly tinted country the plain label colour stays readable, the accent would not.
		var tinted: bool = (_colors.get(id, Color.TRANSPARENT) as Color).a > 0.5
		var color := UI.c("accent_text" if (id == home or id == selected) and not tinted else "map_text")
		if _label(names[id], at, 22.0 if r < 9.0 else 0.0, font, fs, color, used, id == selected or id == home) and dot:
			_pin(at, _colors.get(id, Color.TRANSPARENT))
	# Capitals appear once their country has room for a second name.
	var small := UI.font(500)
	for id: String in order:
		if not index["capitals"].has(id) or float(index["countries"][id]["label"][2]) * z < 34.0:
			continue
		for c: Dictionary in index["capitals"][id]:
			var at := to_screen(Vector2(c["x"], c["y"]))
			if view.has_point(at) and _label(c["name"], at, 16.0, small, 11, UI.c("map_text"), used, false):
				_pin(at, Color.TRANSPARENT)
	var water := UI.sea_font()
	for sea: Array in index["seas"]:
		var rank := int(sea[3])
		if z < [0.0, 0.62, 1.3, 2.2, 3.0][rank]:
			continue
		var at := to_screen(Vector2(sea[1], sea[2]))
		if view.has_point(at):
			_label(sea[0], at, 0.0, water, clampi(int((15 if rank == 0 else 11) + z * 0.8), 11, 17), UI.c("sea_text"), used, false)
	for w: Array in wars:
		_draw_war(w[0], w[1])
	if has_focus(true):
		_overlay.draw_style_box(UI.ring(2), Rect2(Vector2.ZERO, size).grow(-7))


func _pin(at: Vector2, fill: Color) -> void:
	_overlay.draw_circle(at, 4.0, UI.c("map_text"), true, -1, true)
	_overlay.draw_circle(at, 2.8, UI.c("surface").lerp(Color(fill, 1.0), fill.a), true, -1, true)


## Measured once per font, size and text: names do not change while the map moves.
func _width(font: Font, text: String, fs: int) -> float:
	var k := [font.get_instance_id(), fs, text]
	if not _widths.has(k):
		_widths[k] = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	return _widths[k]


## Centred text with a soft halo, skipped when it would cover another name.
func _label(text: String, at: Vector2, below: float, font: Font, fs: int, color: Color, used: Array[Rect2], always: bool) -> bool:
	var w := _width(font, text, fs)
	var pos := (at + Vector2(-w * 0.5, below if below > 0.0 else fs * 0.36)).round()
	var box := Rect2(pos - Vector2(4, fs + 1), Vector2(w + 8, fs + 7))
	if not always and used.any(func(u: Rect2) -> bool: return u.intersects(box)):
		return false
	used.append(box)
	_overlay.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(UI.c("map_halo"), UI.c("map_halo").a * (0.45 if color == UI.c("sea_text") else 1.0)))
	_overlay.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)
	return true


func _draw_war(a: String, b: String) -> void:
	var mid := to_screen(_meeting_point(a, b))
	_overlay.draw_circle(mid, 9, UI.c("opaque"), true, -1, true)
	_overlay.draw_arc(mid, 9, 0, TAU, 32, UI.c("edge"), 1.0, true)
	_overlay.draw_texture_rect(UI.icon("shield", 11), Rect2(mid - Vector2(5.5, 5.5), Vector2(11, 11)), false, UI.c("secondary"))


## The middle of the shared border, or halfway between the two names where there is none.
func _meeting_point(a: String, b: String) -> Vector2:
	var k := a + b
	if not _meeting.has(k):
		var mine := {}
		for ring: PackedVector2Array in _rings[a]:
			for p in ring:
				mine[p] = true
		var shared := PackedVector2Array()
		var sum := Vector2.ZERO
		for ring: PackedVector2Array in _rings[b]:
			for p in ring:
				if mine.has(p):
					shared.append(p)
					sum += p
		var la: Array = index["countries"][a]["label"]
		var lb: Array = index["countries"][b]["label"]
		var best := (Vector2(la[0], la[1]) + Vector2(lb[0], lb[1])) * 0.5
		if not shared.is_empty():
			var mean := sum / shared.size()
			best = shared[0]
			for p in shared:
				if p.distance_squared_to(mean) < best.distance_squared_to(mean):
					best = p
		_meeting[k] = best
	return _meeting[k]


# --- Input -----------------------------------------------------------------

func country_at(p: Vector2) -> String:
	var z := _layer.scale.x
	var best := ""
	var best_d := 11.0
	for id: String in names:   # small states first: a generous target around their dot
		var l: Array = index["countries"][id]["label"]
		if float(l[2]) * z < 6.0 and (z > 0.9 or id == selected or id == home):
			var d := to_screen(Vector2(l[0], l[1])).distance_to(p)
			if d < best_d:
				best_d = d
				best = id
	if best != "":
		return best
	var w := (p - _layer.position) / z
	for id: String in names:
		var b: Array = index["countries"][id]["bbox"]
		if w.x < b[0] or w.y < b[1] or w.x > b[2] or w.y > b[3]:
			continue
		var v: PackedVector2Array = _tri_v[id]
		var t: PackedInt32Array = _tri_i[id]
		for i in range(0, t.size(), 3):
			if Geometry2D.point_is_inside_triangle(w, v[t[i]], v[t[i + 1]], v[t[i + 2]]):
				return id
	return ""


func _set_hover(id: String) -> void:
	if hovered == id:
		return
	hovered = id
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if id != "" else Control.CURSOR_ARROW
	(_fill.material as ShaderMaterial).set_shader_parameter("hovered", float(ids.find(id)))
	_overlay.queue_redraw()


func _get_tooltip(at: Vector2) -> String:
	var id := country_at(at)
	return "" if id == "" else ("%s\n%s" % [names[id], legend_word.call(id)]).strip_edges()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		var b := e as InputEventMouseButton
		if b.button_index == MOUSE_BUTTON_LEFT or b.button_index == MOUSE_BUTTON_MIDDLE:
			if b.pressed:
				_dragging = true
				_moved = 0.0
				_cam.target = _cam.pos   # grabbing the map stops any flight at once
				_cam.vel = Vector3.ZERO
			else:
				_dragging = false
				if _moved < 5.0 and b.button_index == MOUSE_BUTTON_LEFT:
					var id := country_at(b.position)
					if id != "":
						country_pressed.emit(id)
					else:
						empty_pressed.emit()
		elif b.pressed and b.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var k := b.factor if b.factor > 0.0 else 1.0
			zoom_by(pow(1.25, k if b.button_index == MOUSE_BUTTON_WHEEL_UP else -k), b.position)
		accept_event()
	elif e is InputEventMouseMotion:
		var m := e as InputEventMouseMotion
		if _dragging:
			_moved += m.relative.length()
			_cam.jump(_bounded(_cam.pos - Vector3(m.relative.x, m.relative.y, 0) / _layer.scale.x))
			_place()
		else:
			_set_hover(country_at(m.position))
	elif e is InputEventMagnifyGesture:
		zoom_by((e as InputEventMagnifyGesture).factor, (e as InputEventMagnifyGesture).position)
		accept_event()
	elif e is InputEventPanGesture:
		_cam.jump(_bounded(_cam.pos + Vector3(e.delta.x, e.delta.y, 0) * 12.0 / _layer.scale.x))
		_place()
		accept_event()
	elif e is InputEventKey and e.is_pressed():
		for dir: Array in [["ui_left", Vector2.LEFT], ["ui_right", Vector2.RIGHT], ["ui_up", Vector2.UP], ["ui_down", Vector2.DOWN]]:
			if e.is_action(dir[0], true):
				_step_selection(dir[1])
				accept_event()
				return
		if e.is_action("ui_accept", true) and selected != "":
			country_pressed.emit(selected)
			accept_event()


## Arrow keys: nearest country in that direction.
func _step_selection(dir: Vector2) -> void:
	var from := selected if selected != "" else home
	if from == "":
		from = "FRA"
	var a: Array = index["countries"][from]["label"]
	var best := ""
	var score := 1e18
	for id: String in names:
		if id == from:
			continue
		var l: Array = index["countries"][id]["label"]
		var d := Vector2(l[0] - a[0], l[1] - a[1])
		var along := d.dot(dir)
		if along <= 0.0 or along < absf(d.dot(dir.orthogonal())) * 0.7:
			continue
		var s := along + absf(d.dot(dir.orthogonal())) * 2.0
		if s < score:
			score = s
			best = id
	if best != "":
		country_pressed.emit(best)
