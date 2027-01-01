class_name Glyph
extends TextureRect
## Decorative icon tinted by a semantic role. Meaning is always repeated in text.

var role := "secondary"


func setup(name_: String, size_: int, role_: String) -> void:
	texture = UI.icon(name_, size_)
	custom_minimum_size = Vector2(size_, size_)
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	role = role_
	self_modulate = UI.c(role)


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		self_modulate = UI.c(role)
