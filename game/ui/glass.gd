class_name Glass
extends MarginContainer
## Translucent floating layer. Only chrome that floats above the map uses it.

var radius := UI.RADIUS
var tone := "glass"   ## "glass" for controls, "sheet" for what is read: nearly solid


func _init(margin := 0, r := UI.RADIUS, tone_ := "glass") -> void:
	tone = tone_
	radius = r
	for side: String in ["left", "top", "right", "bottom"]:
		add_theme_constant_override("margin_" + side, margin)
	material = ShaderMaterial.new()
	(material as ShaderMaterial).shader = preload("res://ui/glass.gdshader")
	mouse_filter = Control.MOUSE_FILTER_STOP


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED or what == NOTIFICATION_RESIZED:
		var m: ShaderMaterial = material
		m.set_shader_parameter("panel_size", size)
		m.set_shader_parameter("radius", radius)
		m.set_shader_parameter("tint", Color(UI.c(tone), 1.0) if UI.reduce_transparency else UI.c(tone))
		m.set_shader_parameter("edge", UI.c("edge"))
		m.set_shader_parameter("shadow", UI.c("shadow"))
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2(-32, -32), size + Vector2(64, 64)), Color.WHITE)
