class_name ModalCard
extends Control
## Message over a dimmed window, with optional content and buttons: [[title, kind, action], ...].

var main_button: Button


func _init(title: String, message: String, buttons: Array, body: Control, width: float) -> void:
	accessibility_name = title
	set_anchors_preset(PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = UI.c("dim")
	dim.set_anchors_preset(PRESET_FULL_RECT)
	add_child(dim)
	var mid := CenterContainer.new()
	mid.set_anchors_preset(PRESET_FULL_RECT)
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(copy)
	var card := Glass.new(0, 22)
	card.custom_minimum_size.x = width
	var content := UI.vbox(UI.S3, [UI.text(title, "Title2")])
	if message != "":
		content.add_child(UI.text(message, "Body", "secondary"))
	if body:
		content.add_child(body)
	var row := UI.hbox(UI.S2)
	row.alignment = BoxContainer.ALIGNMENT_END
	for spec: Array in buttons:
		var b := UI.button(spec[0], spec[1])
		b.pressed.connect(spec[2])
		row.add_child(b)
		if main_button == null or spec[1] == "Prominent":
			main_button = b
	content.add_child(UI.pad(row, 0, UI.S2, 0, 0))
	card.add_child(UI.pad(content, 24, 24, 24, 20))
	mid.add_child(card)
	add_child(mid)


func _ready() -> void:
	main_button.grab_focus()
	if not UI.reduce_motion:
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.14)
