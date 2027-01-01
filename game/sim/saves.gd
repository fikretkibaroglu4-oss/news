class_name Saves
extends RefCounted
## Versioned save files. Writes are atomic: temp file first, then rename.

const MAGIC := "statecraft-save"


static func write(path: String, state: Dictionary, meta: Dictionary) -> Error:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify({"magic": MAGIC, "version": Sim.STATE_VERSION, "meta": meta, "state": state}, "", true, true))
	f.close()
	return DirAccess.rename_absolute(tmp, path)


## Returns {state, meta} or {error}.
static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"error": "There is no saved game here."}
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(path)) != OK or not (j.data is Dictionary) or j.data.get("magic", "") != MAGIC:
		return {"error": "This file is not a readable saved game."}
	var v := int(j.data["version"])
	if v > Sim.STATE_VERSION:
		return {"error": "This game was saved by a newer version of Statecraft."}
	var state: Dictionary = j.data["state"]
	while v < Sim.STATE_VERSION:
		state = _migrate(state, v)
		v += 1
	state["version"] = Sim.STATE_VERSION
	return {"state": state, "meta": j.data["meta"]}


static func _migrate(state: Dictionary, from: int) -> Dictionary:
	match from:
		_:
			push_error("No migration from save version %d" % from)
	return state
