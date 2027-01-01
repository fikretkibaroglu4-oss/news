class_name Flag
extends TextureRect
## A country's flag, always beside its name, so it is never the only sign of which country is meant.

const SHEET := preload("res://assets/flags.png")
static var _at: Dictionary = {}     ## id -> its place on the sheet
static var _cell := Vector2(120, 90)


func _init(id: String, height := 20.0) -> void:
	if _at.is_empty():
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/flags.json"))
		for i in (d["ids"] as Array).size():
			_at[d["ids"][i]] = Rect2(Vector2(i % int(d["columns"]), i / int(d["columns"])) * _cell, _cell)
	custom_minimum_size = Vector2(height * 4.0 / 3.0, height).round()
	size_flags_horizontal = SIZE_SHRINK_BEGIN
	size_flags_vertical = SIZE_SHRINK_CENTER
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = MOUSE_FILTER_IGNORE
	if _at.has(id):
		var a := AtlasTexture.new()
		a.atlas = SHEET
		a.region = _at[id]
		a.filter_clip = true
		texture = a
	var m := ShaderMaterial.new()
	m.shader = preload("res://ui/rounded.gdshader")
	m.set_shader_parameter("box", custom_minimum_size)
	m.set_shader_parameter("radius", Vector2.ONE * (3.0 if height < 30.0 else 5.0))
	m.set_shader_parameter("line", 0.22)
	material = m
