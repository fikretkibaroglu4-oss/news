class_name Txt
extends Label
## Label whose colour is a semantic role, so it follows light, dark and contrast changes.

var role := "label":
	set(v):
		role = v
		_tint()


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED or what == NOTIFICATION_ENTER_TREE:
		_tint()


func _tint() -> void:
	self_modulate = Color.WHITE
	label_settings = null
	var want := UI.c(role)
	if not has_theme_color_override("font_color") or get_theme_color("font_color") != want:
		add_theme_color_override("font_color", want)
