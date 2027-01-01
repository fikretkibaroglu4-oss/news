class_name Cover
extends TextureRect
## A place, cut from the game's own map. Only shown where the place is news: never the player's own country beside itself.

static var map: MapView
var corner: float
var flat := false


func _init(country: String, width: float, height: float, corner_ := 10.0) -> void:
	corner = corner_
	custom_minimum_size = Vector2(width, height)
	size_flags_horizontal = SIZE_EXPAND_FILL if width > 200.0 or width == 0.0 else SIZE_SHRINK_BEGIN
	size_flags_vertical = SIZE_SHRINK_CENTER
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	mouse_filter = MOUSE_FILTER_IGNORE
	material = ShaderMaterial.new()
	(material as ShaderMaterial).shader = preload("res://ui/rounded.gdshader")
	if map:
		texture = map.picture(country, Vector2i(int(width if width > 0.0 else 176.0), int(height)) * 2)


## For a picture that tops a card.
func flat_bottom() -> Cover:
	flat = true
	return self


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		(material as ShaderMaterial).set_shader_parameter("box", size)
		(material as ShaderMaterial).set_shader_parameter("radius", Vector2(corner, 0.0 if flat else corner))
