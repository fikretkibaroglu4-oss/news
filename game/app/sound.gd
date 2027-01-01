class_name Sound
extends Node
## Four short recordings: a pen for a decision, a page for a new month, a closing book for the end of a government, a drum for war.
## Quiet by design, and off in Settings.

const LEVEL := {"decide": -8.0, "month": -12.0, "over": -10.0, "war": -10.0}   ## decibels

var _clips := {}
var _player := AudioStreamPlayer.new()


func _ready() -> void:
	add_child(_player)
	for k: String in LEVEL: _clips[k] = load("res://assets/sounds/%s.wav" % k)


func play(name_: String) -> void:
	if Prefs.values["sound"] != "on" or DisplayServer.get_name() == "headless":
		return
	_player.stream = _clips[name_]
	_player.volume_db = LEVEL[name_]
	_player.play()
