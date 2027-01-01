class_name Cover
extends Control
## Picture for a story, drawn from the game's own map: topic gradient, country outline, icon.

static var map: MapView
var topic: String
var id: String
var corner: float


func _init(topic_: String, country: String, height: float, corner_ := 14.0) -> void:
	topic = topic_
	id = country
	corner = corner_
	custom_minimum_size = Vector2(height if corner_ < 14.0 else 0.0, height)
	size_flags_horizontal = SIZE_EXPAND_FILL if corner_ >= 14.0 else SIZE_SHRINK_BEGIN
	size_flags_vertical = SIZE_SHRINK_BEGIN
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	clip_children = CLIP_CHILDREN_ONLY
	var art := Control.new()
	art.set_anchors_preset(PRESET_FULL_RECT)
	art.mouse_filter = MOUSE_FILTER_IGNORE
	art.draw.connect(_paint.bind(art))
	add_child(art)


## The rounded mask; only its shape is used.
func _draw() -> void:
	draw_style_box(UI.box(Color.WHITE, corner), Rect2(Vector2.ZERO, size))


func _paint(art: Control) -> void:
	var t: Array = UI.TOPICS[topic]
	var a: Color = t[0]
	var b: Color = t[1]
	art.draw_polygon([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)], [a, a.lerp(b, 0.45), b, a.lerp(b, 0.55)])
	if map and map._tri_v.has(id):
		var f: Array = map.index["countries"][id]["frame"]
		var w := Vector2(f[2] - f[0], f[3] - f[1])
		var z := minf(size.x * 0.72 / maxf(w.x, 0.01), size.y * 1.5 / maxf(w.y, 0.01))
		var mid := Vector2(f[0] + f[2], f[1] + f[3]) * 0.5
		var at := Vector2(size.x * (0.62 if size.x > size.y * 1.3 else 0.5), size.y * 0.5)
		var xf := Transform2D(0, Vector2(z, z), 0, at - mid * z)
		RenderingServer.canvas_item_add_triangle_array(art.get_canvas_item(), map._tri_i[id], xf * (map._tri_v[id] as PackedVector2Array), PackedColorArray([Color(1, 1, 1, 0.20)]))
	var s := clampf(size.y * 0.24, 18, 34)
	var p := Vector2(14, size.y - s - 12) if size.x > size.y * 1.3 else (size - Vector2(s, s)) * 0.5
	art.draw_texture_rect(UI.icon(t[2], int(s)), Rect2(p, Vector2(s, s)), false, Color.WHITE)
