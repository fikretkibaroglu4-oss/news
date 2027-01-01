class_name MapView
extends Control
## The Earth, filling the window. Geometry is static; only colours, camera and overlays change.

signal country_pressed(id: String)
signal empty_pressed

const START := Vector2(18, 20)      ## what the Earth shows before a country is chosen

var index: Dictionary
var ids: PackedStringArray
var names: Dictionary = {}          ## id -> display name; only these are interactive
var selected := "": set = select
var home := ""
var hovered := ""
var insets := Rect2()               ## x/y = left/top chrome, size = right/bottom chrome
var wars: Array = []
var marks: Array = []               ## what the player built, won or lost: [longitude, latitude, icon, colour role]
var covers: Array[Rect2] = []       ## where panels float; no name is drawn half behind one
var link := []: set = set_link      ## two countries joined by an arc, or empty
var legend_word := func(_id: String) -> String: return ""
var about := func(_id: String) -> String: return ""   ## what pointing at a country tells

var _cam: Spring                    ## x = longitude, y = latitude, z = log2(zoom)
var _globe := Globe.new()
var _rings: Dictionary = {}
var _ring_boxes: Dictionary = {}  ## id -> the box around each ring, so a click tests only a few
var _places: Dictionary = {}      ## "cities", "rivers", "lands" -> [[name, place on the sphere, rank, country of a city], ...]
var _sea := ColorRect.new()
var _air := ColorRect.new()
var _spots: Dictionary = {}        ## id -> label position on the sphere
var _lakes := MeshInstance2D.new()
var _fill := Layer.new("fill")
var _coast := Layer.new("coast")
var _border := Layer.new("border")
var _disputed := Layer.new("disputed")
var _river := Layer.new("river")
var _file: FileAccess               ## the shapes stay on disk until they come into view
var _pieces: Dictionary = {}       ## "level square layer" -> mesh
var _drawn := ""                   ## which squares are on screen, at which level
var _outline := MeshInstance2D.new()
var _home_outline := MeshInstance2D.new()
var _palette := Image.create(256, 2, false, Image.FORMAT_RGBA8)
var _palette_tex: ImageTexture
var _fade := 1.0
var _colors: Dictionary = {}
var _meeting: Dictionary = {}       ## war marker positions, by pair
var _by_size: Array = []           ## ids, largest country first
var _grid: PackedByteArray          ## which country lies where, four values to a degree: index plus one, 0 for the sea
var _share: Dictionary = {}        ## id -> how much of the open window the country fills
var _room: Dictionary = {}         ## id -> places in the visible part of a large country where its name fits, the roomiest first
var _scanned := Vector3.INF         ## the camera at the last look over the window
var _scan_wait := 0
var _widths: Dictionary = {}
var _reach := 1.0                   ## how much of the arc is drawn
var _dragging := false
var _lift := 0.0                    ## how far a long flight has risen above its path, in steps of zoom
var _shown: Dictionary = {}        ## name -> how far it has faded in
var _was: Dictionary = {}          ## the same for the frame before
var _tick := 1.0                   ## how much a name fades in with the frame being drawn
var _drag_from := Vector2.ZERO
var _moved := 0.0
var _speed := Vector2.ZERO
var _overlay := Control.new()
var _pictures: Dictionary = {}     ## "id size dark" -> SubViewport, drawn once
var _pattern := PackedInt32Array()
var _blank := ImageTexture.create_from_image(Image.create(256, 2, false, Image.FORMAT_RGBA8))
var _tip_font: Font


## One layer of the map: the meshes of the squares in view, drawn with one material.
class Layer extends Node2D:
	var kind := ""
	var meshes: Array[ArrayMesh] = []

	func _init(layer: String) -> void: kind = layer

	func _draw() -> void:
		for m in meshes: draw_mesh(m, null)


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	clip_contents = true
	accessibility_name = "World map"
	_load()
	_cam = Spring.new(Vector3(START.x - 50.0, START.y, -1.2), 0.6)
	for n: ColorRect in [_sea, _air]:
		n.set_anchors_preset(Control.PRESET_FULL_RECT)
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sea)
	for n: Node2D in [_fill, _river, _lakes, _coast, _border, _disputed, _home_outline, _outline]:
		add_child(n)
		# The shader places the vertices, so the engine must not cull by their raw positions.
		RenderingServer.canvas_item_set_custom_rect(n.get_canvas_item(), true, Rect2(-1e5, -1e5, 2e5, 2e5))
	add_child(_air)
	_palette_tex = ImageTexture.create_from_image(_palette)
	_fill.material = _shader("res://ui/map_fill.gdshader", {"palette": _palette_tex, "ground": load("res://assets/map/ground.webp"), "relief": load("res://assets/map/relief.jpg")})
	_sea.material = _shader("res://ui/map_sea.gdshader", {"floor_map": load("res://assets/map/sea.webp")})
	_lakes.material = _shader("res://ui/map_lake.gdshader")
	_air.material = _shader("res://ui/map_air.gdshader")
	for n: Node2D in _line_nodes():
		n.material = _shader("res://ui/map_line.gdshader")
	(_disputed.material as ShaderMaterial).set_shader_parameter("dashed", 1.0)
	(_river.material as ShaderMaterial).set_shader_parameter("rivers", 1.0)
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)


func _line_nodes() -> Array:
	return [_river, _coast, _border, _disputed, _home_outline, _outline]


func _shader(path: String, textures := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	for k: String in textures:
		m.set_shader_parameter(k, textures[k])
	return m


func _load() -> void:
	index = JSON.parse_string(FileAccess.get_file_as_string("res://data/map.json"))
	_file = FileAccess.open("res://data/map.bin", FileAccess.READ)
	_grid = _bytes(index["grid"], 1)
	ids = PackedStringArray(index["countries"].keys())
	for n in ids.size():
		var c: Dictionary = index["countries"][ids[n]]
		var v := _bytes(c["v"]).to_vector2_array()
		_spots[ids[n]] = Globe.at(Vector2(c["label"][0], c["label"][1]))
		var rings: Array[PackedVector2Array] = []
		var boxes: Array[Rect2] = []
		var at := 0
		for len_ in _bytes(c["r"]).to_int32_array():
			var r := v.slice(at, at + len_)
			r.append(r[0])
			rings.append(r)
			var box := Rect2(r[0], Vector2.ZERO)
			for q in r: box = box.expand(q)
			boxes.append(box)
			at += len_
		_rings[ids[n]] = rings
		_ring_boxes[ids[n]] = boxes
	_lakes.mesh = _mesh(_bytes(index["lakes"]["v"]).to_vector2_array(), null, _bytes(index["lakes"]["i"]).to_int32_array())
	for level: Dictionary in index["levels"]:
		for sq: Dictionary in level["squares"]: sq["at"] = Vector3(sq["at"][0], sq["at"][1], sq["at"][2])
	for k: String in ["cities", "rivers", "lands"]:
		_places[k] = (index[k] as Array).map(func(x: Array) -> Array: return [x[0], Globe.at(Vector2(x[1], x[2])), int(x[3]), x[4] if x.size() > 4 else ""])


## A stretch of the map file, given as [start in bytes, how many numbers].
func _bytes(span: Array, width := 4) -> PackedByteArray:
	_file.seek(int(span[0]))
	return _file.get_buffer(int(span[1]) * width)


func _mesh(v: PackedVector2Array, uv: Variant, i: PackedInt32Array) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = i
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## The level of detail for a zoom: the coarsest whose error stays below one pixel of the real screen.
func _level(z: float) -> int:
	var px := z * (get_viewport().get_screen_transform().get_scale().x if is_inside_tree() else 1.0)
	var out := 0
	for n in (index["levels"] as Array).size():
		if px < float(index["levels"][n]["until"]): out = n
	return out


## The squares of a level that the camera can see: on this side of the Earth and not wholly beside the window.
func _in_view(level: int, g: Globe, window: Vector2) -> PackedInt32Array:
	var out := PackedInt32Array()
	var far := acos(clampf(1.0 / g.eye.length(), 0.0, 1.0))
	var way := g.eye.normalized()
	var low := -g.centre / g.focal
	var high := (window - g.centre) / g.focal
	var squares: Array = index["levels"][level]["squares"]
	for n in squares.size():
		var at: Vector3 = squares[n]["at"]
		var r := float(squares[n]["r"])
		if way.angle_to(at) > far + r: continue
		var q := at - g.eye
		var depth := q.dot(g.ahead)
		var x := q.dot(g.east)
		var y := -q.dot(g.up)
		if depth < -r or x - low.x * depth < -r * sqrt(1.0 + low.x * low.x) or x - high.x * depth > r * sqrt(1.0 + high.x * high.x): continue
		if y - low.y * depth < -r * sqrt(1.0 + low.y * low.y) or y - high.y * depth > r * sqrt(1.0 + high.y * high.y): continue
		out.append(n)
	return out


func _piece(level: int, square: int, kind: String) -> ArrayMesh:
	var k := "%d %d %s" % [level, square, kind]
	if not _pieces.has(k):
		var p: Dictionary = index["levels"][level]["squares"][square].get(kind, {})
		var v := _bytes(p["v"]).to_vector2_array() if not p.is_empty() else PackedVector2Array()
		_pieces[k] = null if v.is_empty() else _mesh(v, _bytes(p["uv"]).to_vector2_array(), _bytes(p["i"]).to_int32_array()) if p.has("i") else _quads(v, _bytes(p["uv"]).to_vector2_array())
	return _pieces[k]


func _cut(layers: Array, g: Globe, z: float, window: Vector2) -> void:
	var level := _level(z)
	var seen := _in_view(level, g, window)
	for l: Layer in layers:
		l.meshes.clear()
		for n in seen:
			var m := _piece(level, n, l.kind)
			if m: l.meshes.append(m)
		l.queue_redraw()


## How many triangles the land and its lines take in this view.
func triangles() -> int:
	var out := 0
	for l: Layer in [_fill, _river, _coast, _border, _disputed]:
		for m in l.meshes: out += m.surface_get_array_index_len(0) / 3
	return out


## Outlines of a country, made when it is picked.
func _line_mesh(lines: Array[PackedVector2Array]) -> ArrayMesh:
	var v := PackedVector2Array()
	var uv := PackedVector2Array()
	for l in lines:
		for i in l.size() - 1:
			var a := l[i]
			var b := l[i + 1]
			if a == b or (absf(a.x) > 179.99 and a.x == b.x) or (a.y < -89.99 and b.y < -89.99):
				continue   # no line where the data is merely cut, at the date line and the South Pole
			var side := (b - a).normalized()
			v.append_array([a, a, b, b])
			uv.append_array([side, side, side, side])
	return _quads(v, uv)


## Four corners for every segment become two triangles. The shader in map_line.gdshader gives them their width.
func _quads(v: PackedVector2Array, uv: PackedVector2Array) -> ArrayMesh:
	if v.is_empty():
		return null
	while _pattern.size() < v.size() / 4 * 6:   # the same six numbers for every segment, doubled until there are enough
		var half := _pattern.duplicate() if not _pattern.is_empty() else PackedInt32Array([0, 1, 2, 1, 3, 2])
		var from := _pattern.size() / 6 * 4
		for i in half.size():
			half[i] += from
		_pattern.append_array(half)
	return _mesh(v, uv, _pattern.slice(0, v.size() / 4 * 6))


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


const EDGE := Vector4(28, 72, 76, 56)   ## room kept free on the left, top, right and bottom of the open map, for the floating controls
const CLOSEST := 20.0
const ALWAYS := 0.02                ## a country that fills this much of the open window always carries its name

var _shapes: Dictionary = {}        ## id -> up to 120 points around its main territory, on the sphere


## The outline a view of a country should hold: its main territory, and large parts close to it. Far possessions do not count.
func _shape(id: String) -> Array:
	if _shapes.has(id): return _shapes[id]
	var f: Array = index["countries"][id]["frame"]
	var frame := Rect2(f[0], f[1], f[2] - f[0], f[3] - f[1]).grow(0.05)
	var biggest := 0.0
	for b: Rect2 in _ring_boxes[id]: biggest = maxf(biggest, b.get_area())
	var all := PackedVector2Array()
	for n in (_rings[id] as Array).size():
		var b: Rect2 = _ring_boxes[id][n]
		var c := b.get_center()
		var off := Vector2(maxf(0.0, maxf(frame.position.x - c.x, c.x - frame.end.x)), maxf(0.0, maxf(frame.position.y - c.y, c.y - frame.end.y)))
		if frame.encloses(b) or (b.get_area() > biggest * 0.15 and off.length() < 20.0): all.append_array(_rings[id][n])
	if all.is_empty(): all = PackedVector2Array([frame.position, frame.end, Vector2(frame.position.x, frame.end.y), Vector2(frame.end.x, frame.position.y)])
	var out := []
	var step := maxi(1, all.size() / 120)
	for n in range(0, all.size(), step): out.append(Globe.at(all[n]))
	# The far ends are always among them.
	for axis: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var far := all[0]
		for q in all:
			if q.dot(axis) > far.dot(axis): far = q
		out.append(Globe.at(far))
	_shapes[id] = out
	return out


## The part of the window where the map is in full view.
func open_room() -> Rect2:
	var at := insets.position + Vector2(EDGE.x, EDGE.y)
	return Rect2(at, (size - insets.size - Vector2(EDGE.z, EDGE.w) - at).max(Vector2(80, 80)))


## The camera that puts these points in the middle of the open map, filling `share` of it. Vector3.INF if they are on opposite sides of the
## Earth or, when `all` must be in view, if they do not fit: the map never shows empty space around the Earth, which limits how wide it gets.
func fit(points: Array, share: float, all := false) -> Vector3:
	var room := open_room()
	var sum := Vector3.ZERO
	for p: Vector3 in points: sum += p
	if sum.length() < 0.1: return Vector3.INF
	sum = sum.normalized()
	var at := Vector2(rad_to_deg(atan2(sum.y, sum.x)), rad_to_deg(asin(sum.z)))
	var z := 3.0
	var g := Globe.new()
	for n in 14:
		_aim(g, Vector3(at.x, at.y, log2(z)))
		if points.any(func(p: Vector3) -> bool: return g.facing(p) < 0.06):
			if z <= _widest() * 1.001: return Vector3.INF
			z = maxf(z * 0.7, _widest())
			continue
		var box := Rect2(g.project(points[0]), Vector2.ZERO)
		for p: Vector3 in points: box = box.expand(g.project(p))
		var from := g.place_at(box.get_center())
		var to := g.place_at(room.get_center())
		if from != Vector2.INF and to != Vector2.INF: at += Vector2(wrapf(from.x - to.x, -180, 180), from.y - to.y)
		at.y = clampf(at.y, -80, 80)
		z = clampf(z * clampf(minf(room.size.x / maxf(box.size.x, 0.5), room.size.y / maxf(box.size.y, 0.5)) * share, 0.4, 2.5), _widest(), CLOSEST)
	_aim(g, Vector3(at.x, at.y, log2(z)))
	if all and points.any(func(p: Vector3) -> bool: return g.facing(p) < 0.1 or not room.grow(24.0).has_point(g.project(p))): return Vector3.INF
	return Vector3(at.x, at.y, log2(z))


## Moves only if that changes the view for the better: not for a nudge.
func _settle(cam: Vector3) -> void:
	var near := Vector2(wrapf(cam.x - _cam.target.x, -180, 180) * cos(deg_to_rad(cam.y)), cam.y - _cam.target.y).length() * Globe.DEG * exp2(cam.z)
	if near < minf(open_room().size.x, open_room().size.y) * 0.06 and absf(cam.z - _cam.target.z) < 0.2: return
	_go(Vector2(cam.x, cam.y), exp2(cam.z))


func focus_country(id: String) -> void:
	var cam := fit(_shape(id), 0.56)
	if cam == Vector3.INF: cam = Vector3(index["countries"][id]["label"][0], index["countries"][id]["label"][1], log2(_widest() * 1.2))
	_settle(cam)


func set_link(pair: Array) -> void:
	if link == pair:
		return
	link = pair
	_reach = 1.0 if UI.reduce_motion else 0.0
	set_process(true)
	_overlay.queue_redraw()


## Turns and steps back until both countries can be seen. Too far apart for the window: shows the second, where the line arrives.
## Both countries in one view: whole if they fit, otherwise their capitals. If even those are too far apart, the other one alone.
func focus_pair(a: String, b: String) -> void:
	var seats := fit([_seat(a), _seat(b)], 0.72, true)
	if seats == Vector3.INF:
		focus_country(b)
		return
	var whole := fit(_shape(a) + _shape(b), 0.86, true)
	_settle(whole if whole != Vector3.INF and whole.z > seats.z - 1.3 else Vector3(seats.x, seats.y, minf(seats.z, log2(9.0))))


## Another part of the screen points at a country, as the mouse would.
func point_at(id: String) -> void:
	_set_hover(id)


## The widest view, turned to your country.
func show_world() -> void:
	var l: Array = index["countries"][home]["label"] if home != "" else [START.x, START.y / 0.7]
	_go(Vector2(l[0], l[1] * 0.7), _widest())


func zoom() -> float:
	return maxf(exp2(_cam.pos.z - _lift), _widest())


func zoom_by(f: float, at := Vector2.INF) -> void:
	var z := clampf(exp2(_cam.target.z) * f, _widest(), 40.0)
	var to := Vector3(_cam.target.x, _cam.target.y, log2(z))
	if at != Vector2.INF:   # the place under the pointer stays under it
		var g := Globe.new()
		_aim(g, _cam.target)
		var before := g.place_at(at)
		_aim(g, to)
		var after := g.place_at(at)
		if before != Vector2.INF and after != Vector2.INF:
			var move := Vector2(wrapf(before.x - after.x, -180, 180), before.y - after.y)
			if move.length() < 40.0:
				to += Vector3(move.x, move.y, 0)
	_cam.target = _bounded(to)
	set_process(true)


func is_moving() -> bool:
	return _cam.pos != _cam.target or _fade < 1.0 or _shown.values().any(func(a: float) -> bool: return a < 1.0)


static func exp2(x: float) -> float:
	return pow(2.0, x)


static func log2(x: float) -> float:
	return log(x) / log(2.0)


## A still picture of a country, cut from the same map. Kept for reuse; the oldest make room for new ones.
func picture(id: String, px: Vector2i) -> Texture2D:
	var k := "%s %s %s" % [id, px, UI.dark]
	if _pictures.has(k):
		return (_pictures[k] as SubViewport).get_texture()
	if _pictures.size() >= 32:
		var oldest: String = _pictures.keys()[0]
		(_pictures[oldest] as Node).queue_free()
		_pictures.erase(oldest)
	var vp := SubViewport.new()
	vp.size = px
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var f: Array = index["countries"][id]["frame"]
	var mid := Vector2(f[0] + f[2], f[1] + f[3]) * 0.5
	var extent := Vector2((f[2] - f[0]) * cos(deg_to_rad(mid.y)), f[3] - f[1]) * Globe.DEG
	var far := Globe.widest(px, Vector2(px) * 0.5)
	var g := Globe.new()
	var zoom_ := clampf(minf(px.x / maxf(extent.x, 1.0), px.y / maxf(extent.y, 1.0)) * 0.8, far, 40.0)
	g.aim(mid, zoom_, Vector2(px) * 0.5, px.y, INF)
	for n: CanvasItem in [_sea, _fill, _lakes, _coast, _border, _disputed, _outline]:
		var twin: CanvasItem = ColorRect.new() if n == _sea else Layer.new((n as Layer).kind) if n is Layer else MeshInstance2D.new()
		var m: ShaderMaterial = n.material.duplicate()
		twin.material = m
		if n == _sea:
			(twin as ColorRect).size = px
		else:
			if twin is Layer: _cut([twin], g, zoom_, px)
			else: (twin as MeshInstance2D).mesh = (n as MeshInstance2D).mesh if n != _outline else _line_mesh(_rings[id])
			RenderingServer.canvas_item_set_custom_rect(twin.get_canvas_item(), true, Rect2(-1e5, -1e5, 2e5, 2e5))
		g.send(m)
		m.set_shader_parameter("ball", 0.0)
		m.set_shader_parameter("width_px", 2.0 if n == _outline else 1.0)
		m.set_shader_parameter("hovered", -1.0)
		m.set_shader_parameter("palette", _blank)
		vp.add_child(twin)
	add_child(vp)
	_pictures[k] = vp
	return vp.get_texture()


# --- Camera ----------------------------------------------------------------

func _view_center() -> Vector2:
	return insets.position + (size - insets.position - insets.size) * 0.5


func _widest() -> float:
	return Globe.widest(size, _view_center())


func _aim(g: Globe, cam: Vector3) -> void:
	g.aim(Vector2(cam.x, cam.y), maxf(exp2(cam.z), _widest()), _view_center(), maxf(size.y, 1.0), _widest())


func _go(at: Vector2, z: float) -> void:
	# The short way round, from wherever the globe has been spun to.
	_cam.target = _bounded(Vector3(_cam.pos.x + wrapf(at.x - _cam.pos.x, -180, 180), at.y, log2(z)))
	set_process(true)


func _bounded(t: Vector3) -> Vector3:
	return Vector3(t.x, clampf(t.y, -80, 80), t.z)


## Turns the Earth so that the ground follows the pointer.
func _turn(from: Vector2, to: Vector2) -> void:
	var a := _globe.place_at(from)
	var b := _globe.place_at(to)
	var step := Vector2(wrapf(a.x - b.x, -180, 180), a.y - b.y)
	if a == Vector2.INF or b == Vector2.INF or absf(step.x) > 12.0 or absf(step.y) > 12.0:
		step = _degrees(from - to)
	_cam.jump(_bounded(_cam.pos + Vector3(step.x, step.y, 0)))
	_place()


func _degrees(px: Vector2) -> Vector2:
	return Vector2(px.x / maxf(cos(deg_to_rad(_cam.pos.y)), 0.35), -px.y) / (zoom() * Globe.DEG)


func _process(dt: float) -> void:
	var busy := _cam.step(minf(dt, 0.05))
	# A long flight rises with its speed and comes down again as it slows, so the ground never rushes past.
	var pace := Vector2(_cam.vel.x * cos(deg_to_rad(_cam.pos.y)), _cam.vel.y).length() * Globe.DEG * exp2(_cam.pos.z) / maxf(size.x, 1.0)
	_lift = 0.0 if _dragging else clampf(log2(1.0 + pace * 0.35), 0.0, 2.5)
	_tick = 1.0 if UI.reduce_motion else minf(dt, 0.05) / 0.16
	if _shown.values().any(func(a: float) -> bool: return a < 1.0): busy = true
	if _fade < 1.0:
		_fade = minf(1.0, _fade + dt / 0.25)
		(_fill.material as ShaderMaterial).set_shader_parameter("blend", smoothstep(0.0, 1.0, _fade))
		busy = true
	if _reach < 1.0:
		_reach = minf(1.0, _reach + dt / 0.6)
		busy = true
	_place()
	if not busy and not _dragging:
		set_process(false)


func _place() -> void:
	_aim(_globe, Vector3(_cam.pos.x, _cam.pos.y, _cam.pos.z - _lift))
	var z := zoom()
	var ball := 1.0 - Globe.closeness(z, _widest())
	var level := _level(z)
	var drawn := "%d %s" % [level, _in_view(level, _globe, size)]
	if drawn != _drawn:
		_drawn = drawn
		_cut([_fill, _river, _coast, _border, _disputed], _globe, z, size)
	for n: CanvasItem in [_sea, _fill, _lakes, _air] + _line_nodes():
		_globe.send(n.material)
	for n: CanvasItem in _line_nodes():
		(n.material as ShaderMaterial).set_shader_parameter("zoom", z)
	for n: CanvasItem in [_sea, _fill, _lakes]:
		(n.material as ShaderMaterial).set_shader_parameter("ball", ball)
	# Lines thin out with distance so small islands stay islands.
	var near := clampf(z / 2.0, 0.45, 1.0)
	(_coast.material as ShaderMaterial).set_shader_parameter("width_px", 1.0 * near)
	(_border.material as ShaderMaterial).set_shader_parameter("width_px", 1.1 * near)
	(_disputed.material as ShaderMaterial).set_shader_parameter("width_px", 1.1 * near)
	(_outline.material as ShaderMaterial).set_shader_parameter("width_px", 2.0 * near)
	(_home_outline.material as ShaderMaterial).set_shader_parameter("width_px", 1.3 * near)
	_overlay.queue_redraw()


## Where a place shows in the window, or Vector2.INF when it is over the horizon or too close to it to read.
func to_screen(place: Vector2) -> Vector2:
	return _spot(Globe.at(place))


func _spot(p: Vector3) -> Vector2:
	return _globe.project(p) if _globe.facing(p) > 0.24 else Vector2.INF


func _restyle() -> void:
	for spec: Array in [[_river, "river"], [_coast, "coast"], [_border, "border"], [_disputed, "border"], [_outline, "accent_text"], [_home_outline, "accent_text"]]:
		((spec[0] as Node2D).material as ShaderMaterial).set_shader_parameter("line_color", UI.c(spec[1]))
	for n: CanvasItem in [_sea, _lakes, _air]:
		for k: String in {_sea: ["deep", "shallow"], _lakes: ["shallow"], _air: ["haze"]}[n]:
			(n.material as ShaderMaterial).set_shader_parameter(k, UI.c("sea" if k == "deep" else k))
	var f: ShaderMaterial = _fill.material
	f.set_shader_parameter("dark", 1.0 if UI.dark else 0.0)
	f.set_shader_parameter("hover_tint", Color(UI.c("label"), 0.07))
	f.set_shader_parameter("blend", _fade)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_RESIZED:
			_cam.target.z = maxf(_cam.target.z, log2(_widest()))
			set_process(true)
		NOTIFICATION_THEME_CHANGED:
			_restyle()
		NOTIFICATION_MOUSE_EXIT:
			_set_hover("")
		NOTIFICATION_FOCUS_ENTER, NOTIFICATION_FOCUS_EXIT:
			_overlay.queue_redraw()


# --- Overlay: labels, small states, wars ----------------------------------

func _draw_overlay() -> void:
	var before := _shown
	_shown = {}
	_draw_names(before)
	if _shown.values().any(func(a: float) -> bool: return a < 1.0): set_process(true)


func _draw_names(before: Dictionary) -> void:
	_was = before
	var z := zoom()
	var font := UI.font(600)
	var view := Rect2(Vector2.ZERO, size).grow(40)
	var used: Array[Rect2] = covers.duplicate()
	_draw_link()
	if _by_size.is_empty():
		_by_size = names.keys()
		_by_size.sort_custom(func(a: String, b: String) -> bool: return float(index["countries"][a]["label"][2]) > float(index["countries"][b]["label"][2]))
	_scan()
	var order := _by_size.duplicate()
	var large := _share.keys().filter(func(id: String) -> bool: return float(_share[id]) >= ALWAYS and names.has(id))
	large.sort_custom(func(a: String, b: String) -> bool: return float(_share[a]) < float(_share[b]))
	for id: String in large + [home, selected]:   # these find their place first, the last of them before all others
		if names.has(id):
			order.erase(id)
			order.push_front(id)
	var within := Rect2(Vector2.ZERO, size)
	for id: String in order:
		var l: Array = index["countries"][id]["label"]
		var at := _spot(_spots[id])
		var big := float(_share.get(id, 0.0)) >= ALWAYS
		if not view.has_point(at) and not big:
			continue
		var own := id == selected or id == home
		var r := float(l[2]) * z * (1.0 if at == Vector2.INF else _globe.facing(_spots[id]))
		var dot := r < 2.6
		if own and r < 9.0:
			_overlay.draw_arc(at, 8.0, 0, TAU, 32, UI.c("accent_text"), 2.0, true)
		var fs := clampi(int(9.0 + r * 0.13), 11, 17)
		var w := _width(font, names[id], fs)
		if not (big or r * 3.0 > w or own or id == hovered or z > (3.4 if dot else 2.2)):
			continue
		# On a strongly tinted country the plain label colour stays readable, the accent would not.
		var tinted: bool = (_colors.get(id, Color.TRANSPARENT) as Color).a > 0.5
		var color := UI.c("accent_text" if own and not tinted else "map_text")
		# The usual place if it is free, otherwise the roomiest one in the part that can be seen.
		var spot := at
		if big and not (view.has_point(at) and _free(names[id], at, font, fs, used)):
			for p: Vector3 in _room.get(id, []):
				var q := _spot(p)
				if q == Vector2.INF: continue
				if _free(names[id], q, font, fs, used):
					spot = q
					break
				if fs > 12 and _free(names[id], q, font, 12, used):
					spot = q
					fs = 12
					break
		if spot == Vector2.INF or not within.grow(40).has_point(spot): continue
		if _label(names[id], spot, 22.0 if r < 9.0 and not big else 0.0, font, fs, color, used, own) and dot:
			_pin(at, _colors.get(id, Color.TRANSPARENT))
	# Capitals appear once their country has room for a second name.
	var small := UI.font(500)
	var without := {}   # countries whose capital found no room: naming a lesser city alone would mislead
	for id: String in order:
		if not index["capitals"].has(id):
			continue
		if float(index["countries"][id]["label"][2]) * z < 34.0:
			without[id] = true
			continue
		for c: Dictionary in index["capitals"][id]:
			var at := to_screen(Vector2(c["x"], c["y"]))
			var mark := Rect2(at - Vector2(5, 5), Vector2(10, 10))
			if not view.has_point(at) or used.any(func(u: Rect2) -> bool: return u.grow(-3).intersects(mark)):
				if view.has_point(at): without[id] = true   # the country's own name lies there
				continue
			var beside := Vector2(_width(small, c["name"], 11) * 0.5 + 9.0, 0.0)
			if [[at, 16.0], [at, -8.0], [at + beside, 0.0], [at - beside, 0.0]].any(func(p: Array) -> bool: return _label(c["name"], p[0], p[1], small, 11, UI.c("map_text"), used, false)):
				_pin(at, Color.TRANSPARENT)
				used.append(mark)
			else:
				without[id] = true
	var water := UI.sea_font()
	for sea: Array in index["seas"]:
		var rank := int(sea[3])
		if z < [0.0, 1.6, 2.6, 5.0, 8.0][rank]:
			continue
		var at := to_screen(Vector2(sea[1], sea[2]))
		if view.has_point(at):
			_label(sea[0], at, 0.0, water, clampi(int((13 if rank == 0 else 11) + z * 0.5), 11, 15), UI.c("sea_text"), used, false)
	# Then the great rivers, ranges and deserts, and the largest cities, each from the distance where there is room for it.
	_draw_places("lands", [1.5, 1.5, 2.4], water, 11, UI.c("land_text"), false, z, used)
	_draw_places("cities", [2.4, 3.4, 5.0, 8.0], small, 11, UI.c("map_text"), true, z, used, without)
	_draw_places("rivers", [3.0, 3.0, 4.5, 7.0], water, 11, UI.c("sea_text"), false, z, used)
	for w: Array in wars:
		_draw_war(w[0], w[1])
	for m: Array in marks:
		_badge(to_screen(Vector2(m[0], m[1])), m[2], m[3])
	if has_focus(true):
		_overlay.draw_style_box(UI.ring(2), Rect2(Vector2.ZERO, size).grow(-7))


## Looks over the window in steps and notes which country lies there, how much of the view it fills and where its name would have room.
func _scan() -> void:
	var cam := Vector3(_cam.pos.x, _cam.pos.y, zoom())
	_scan_wait -= 1
	if cam == _scanned: return
	var moved := Vector2(wrapf(cam.x - _scanned.x, -180, 180), cam.y - _scanned.y).length() * Globe.DEG * cam.z
	if _scan_wait > 0 and is_processing() and _scanned != Vector3.INF and moved < size.x * 0.1 and absf(log2(cam.z / _scanned.z)) < 0.2: return
	_scanned = cam
	_scan_wait = 8
	_share.clear()
	_room.clear()
	var step := maxf(40.0, sqrt(size.x * size.y / 900.0))
	var nx := int(size.x / step)
	var ny := int(size.y / step)
	if nx < 3 or ny < 3: return
	var owner_ := PackedInt32Array()
	owner_.resize(nx * ny)
	var open := 0
	for y in ny:
		for x in nx:
			var at := Vector2((x + 0.5) * size.x / nx, (y + 0.5) * size.y / ny)
			var hidden := false
			for c in covers:
				if c.has_point(at):
					hidden = true
					break
			if hidden:
				owner_[y * nx + x] = -1
				continue
			open += 1
			var w := _globe.place_at(at)
			if w == Vector2.INF or _globe.facing(Globe.at(w)) < 0.25: continue
			owner_[y * nx + x] = _grid[clampi(int((w.y + 90.0) * 4.0), 0, 719) * 1440 + clampi(int((w.x + 180.0) * 4.0), 0, 1439)]
	# Steps from every point to the edge of its country, sideways counted half: names are wide, not tall.
	var depth := PackedFloat32Array()
	depth.resize(nx * ny)
	for turn in 2:
		for k in nx * ny:
			var n := k if turn == 0 else nx * ny - 1 - k
			if owner_[n] <= 0: continue
			var d := 99.0 if turn == 0 else depth[n]
			var back := 1 if turn == 0 else -1
			var x := n % nx
			var y := n / nx
			d = minf(d, 0.5 if x - back < 0 or x - back >= nx or owner_[n - back] != owner_[n] else depth[n - back] + 0.5)
			d = minf(d, 1.0 if y - back < 0 or y - back >= ny or owner_[n - back * nx] != owner_[n] else depth[n - back * nx] + 1.0)
			depth[n] = d
	var cells := {}
	for n in nx * ny:
		if owner_[n] > 0:
			if not cells.has(owner_[n]): cells[owner_[n]] = []
			cells[owner_[n]].append(n)
	for o: int in cells:
		var id := ids[o - 1]
		_share[id] = float(cells[o].size()) / maxf(open, 1.0)
		if float(_share[id]) < ALWAYS: continue
		var all: Array = cells[o]
		all.sort_custom(func(a: int, b: int) -> bool: return depth[a] > depth[b] if depth[a] != depth[b] else a < b)
		_room[id] = all.slice(0, 24).map(func(n: int) -> Vector3: return Globe.at(_globe.place_at(Vector2((n % nx + 0.5) * size.x / nx, (n / nx + 0.5) * size.y / ny))))


## Whether a name centred here lies in the window and clear of the others.
func _free(text: String, at: Vector2, font: Font, fs: int, used: Array[Rect2]) -> bool:
	var w := _width(font, text, fs)
	var box := Rect2((at + Vector2(-w * 0.5, fs * 0.36)).round() - Vector2(4, fs + 1), Vector2(w + 8, fs + 7))
	return Rect2(Vector2.ZERO, size).encloses(box) and not used.any(func(u: Rect2) -> bool: return u.intersects(box))


func _draw_places(kind: String, from: Array, font: Font, fs: int, color: Color, dot: bool, z: float, used: Array[Rect2], without := {}) -> void:
	var view := Rect2(Vector2.ZERO, size)
	for it: Array in _places[kind]:   # sorted by rank
		if z < float(from[it[2]]):
			return
		var at := _spot(it[1])
		if not view.has_point(at) or without.has(it[3]):
			continue
		if not dot:
			_label(it[0], at, 0.0, font, fs, color, used, false)
			continue
		var mark := Rect2(at - Vector2(4, 4), Vector2(8, 8))
		if used.any(func(u: Rect2) -> bool: return u.grow(-3).intersects(mark)):
			continue
		if _label(it[0], at, 15.0, font, fs, color, used, false) or _label(it[0], at, -7.0, font, fs, color, used, false):
			_overlay.draw_circle(at, 2.5, UI.c("map_text"), true, -1, true)
			used.append(mark)


func _pin(at: Vector2, fill: Color) -> void:
	_overlay.draw_circle(at, 4.0, UI.c("map_text"), true, -1, true)
	_overlay.draw_circle(at, 2.8, UI.c("surface").lerp(Color(fill, 1.0), fill.a), true, -1, true)


## Measured once per font, size and text: names do not change while the map moves.
func _width(font: Font, text: String, fs: int) -> float:
	var k := [font.get_instance_id(), fs, text]
	if not _widths.has(k):
		_widths[k] = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	return _widths[k]


## Centred text with a soft halo, below the point, above it (negative) or on it (0). Skipped when it would cover another name.
func _label(text: String, at: Vector2, below: float, font: Font, fs: int, color: Color, used: Array[Rect2], always: bool) -> bool:
	var w := _width(font, text, fs)
	var pos := (at + Vector2(-w * 0.5, below if below != 0.0 else fs * 0.36)).round()
	var box := Rect2(pos - Vector2(4, fs + 1), Vector2(w + 8, fs + 7))
	if not always and not Rect2(Vector2.ZERO, size).encloses(box):
		return false   # no half names at the edge of the window
	if not always and used.any(func(u: Rect2) -> bool: return u.intersects(box)):
		return false
	used.append(box)
	# Names come in softly instead of popping up while the map moves.
	var a := 1.0 if always or _was.is_empty() else minf(1.0, float(_was.get(text, 0.0)) + _tick)
	_shown[text] = maxf(a, float(_shown.get(text, 0.0)))
	_overlay.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(UI.c("map_halo"), UI.c("map_halo").a * a * (0.45 if color == UI.c("sea_text") else 1.0)))
	_overlay.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(color, color.a * a))
	return true


## Where a country's line begins: its capital, or the middle of the country.
func _seat(id: String) -> Vector3:
	var c: Array = index["capitals"].get(id, [])
	return _spots[id] if c.is_empty() else Globe.at(Vector2(c[0]["x"], c[0]["y"]))


## A line over the ground from one capital to the other, higher the farther they lie apart.
func _draw_link() -> void:
	if link.is_empty():
		return
	var a := _seat(link[0])
	var b := _seat(link[1])
	var apart := a.angle_to(b)
	if apart * Globe.R * zoom() < 60.0 or apart > 3.0:
		return
	var line := PackedVector2Array()
	var steps := 48
	for i in int(steps * _reach) + 1:
		var t := float(i) / steps
		var p := a.slerp(b, t) * (1.0 + 0.16 * apart * 4.0 * t * (1.0 - t))
		if _globe.sees(p):
			line.append(_globe.project(p))
		elif line.size() > 1:
			break
		else:
			line.clear()
	if line.size() < 2:
		return
	_overlay.draw_polyline(line, Color(UI.c("surface"), 0.75), 5.0, true)
	_overlay.draw_polyline(line, UI.c("accent"), 2.5, true)
	for p: Vector3 in [a, b]:
		if _globe.facing(p) > 0.05 and (p == a or _reach >= 1.0):
			_overlay.draw_circle(_globe.project(p), 6.0, UI.c("surface"), true, -1, true)
			_overlay.draw_circle(_globe.project(p), 4.0, UI.c("accent"), true, -1, true)


func _draw_war(a: String, b: String) -> void:
	_badge(to_screen(_meeting_point(a, b)), "shield", "secondary")


## A small round sign on the ground.
func _badge(mid: Vector2, icon: String, role: String) -> void:
	if mid == Vector2.INF:
		return
	_overlay.draw_circle(mid, 9, UI.c("opaque"), true, -1, true)
	_overlay.draw_arc(mid, 9, 0, TAU, 32, UI.c("edge"), 1.0, true)
	_overlay.draw_texture_rect(UI.icon(icon, 11), Rect2(mid - Vector2(5.5, 5.5), Vector2(11, 11)), false, UI.c(role))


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
	var z := zoom()
	var best := ""
	var best_d := 11.0
	for id: String in names:   # small states first: a generous target around their dot
		var l: Array = index["countries"][id]["label"]
		if float(l[2]) * z < 6.0 and (z > 0.9 or id == selected or id == home):
			var d := _spot(_spots[id]).distance_to(p)
			if d < best_d:
				best_d = d
				best = id
	if best != "":
		return best
	var w := _globe.place_at(p)
	if w == Vector2.INF:
		return ""
	var id := country_over(w)
	return id if names.has(id) else ""


## The country at a longitude and latitude, or "".
func country_over(w: Vector2) -> String:
	for id: String in ids:
		var b: Array = index["countries"][id]["bbox"]
		if w.x < b[0] or w.y < b[1] or w.x > b[2] or w.y > b[3]:
			continue
		var inside := false
		for i in (_rings[id] as Array).size():   # an odd number of rings around a point: inside. Lakes and enclaves are rings of their own.
			if (_ring_boxes[id][i] as Rect2).has_point(w) and Geometry2D.is_point_in_polygon(w, _rings[id][i]):
				inside = not inside
		if inside:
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
	return "" if id == "" else ("%s\n%s" % [names[id], about.call(id)]).strip_edges()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		var b := e as InputEventMouseButton
		if b.button_index == MOUSE_BUTTON_LEFT or b.button_index == MOUSE_BUTTON_MIDDLE:
			if b.pressed:
				_dragging = true
				_moved = 0.0
				_speed = Vector2.ZERO
				_cam.target = _cam.pos   # grabbing the map stops any flight at once
				_cam.vel = Vector3.ZERO
			else:
				_dragging = false
				if _moved >= 5.0 and not UI.reduce_motion:   # a flick keeps turning and comes to rest
					var flick := _degrees(-_speed * 0.16).limit_length(70.0)
					_cam.target = _bounded(_cam.pos + Vector3(flick.x, flick.y, 0))
					set_process(true)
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
			_speed = m.velocity
			_turn(m.position - m.relative, m.position)
		else:
			_set_hover(country_at(m.position))
	elif e is InputEventMagnifyGesture:
		zoom_by((e as InputEventMagnifyGesture).factor, (e as InputEventMagnifyGesture).position)
		accept_event()
	elif e is InputEventPanGesture:
		var step := _degrees(e.delta * 12.0)
		_cam.jump(_bounded(_cam.pos + Vector3(step.x, step.y, 0)))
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
		var d := Vector2(wrapf(l[0] - a[0], -180, 180) * cos(deg_to_rad(a[1])), a[1] - l[1])
		var along := d.dot(dir)
		if along <= 0.0 or along < absf(d.dot(dir.orthogonal())) * 0.7:
			continue
		var s := along + absf(d.dot(dir.orthogonal())) * 2.0
		if s < score:
			score = s
			best = id
	if best != "":
		country_pressed.emit(best)
