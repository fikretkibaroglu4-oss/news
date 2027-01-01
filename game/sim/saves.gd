class_name Saves
extends RefCounted
## Versioned save files: one JSON header line, then the exact binary state (JSON text would
## round floats and make a loaded game drift). Writes go to a temp file first, then rename.

const MAGIC := "statecraft-save"
const FIRST := 5            ## Alpha 1.1. In older games the country worked by other rules, so they cannot go on.
const LARGEST := 64 << 20   ## a real game stays under one megabyte


static func write(path: String, state: Dictionary, meta: Dictionary) -> Error:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var payload := var_to_bytes(state)
	var packed := payload.compress(FileAccess.COMPRESSION_ZSTD)
	var header := {"magic": MAGIC, "version": Sim.STATE_VERSION, "meta": meta, "size": payload.size(), "sha256": _sha(packed)}
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_line(JSON.stringify(header))
	f.store_buffer(packed)
	f.close()
	return DirAccess.rename_absolute(tmp, path)


## Header only, for lists of saved games. Returns {} when unreadable.
static func peek(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var j := JSON.new()
	if j.parse(f.get_line()) != OK or not (j.data is Dictionary) or j.data.get("magic", "") != MAGIC or not j.data.has_all(["version", "meta"]) or not j.data["meta"] is Dictionary:
		return {}
	j.data["offset"] = f.get_position()
	return j.data


## Returns {state, meta} or {error}.
static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"error": "There is no saved game here."}
	var head := peek(path)
	if head.is_empty():
		return {"error": "This file is not a readable saved game."}
	var v := int(head["version"])
	if v > Sim.STATE_VERSION:
		return {"error": "This game was saved by a newer version of Statecraft."}
	if v >= 1 and v < FIRST:
		return {"error": "This game was saved by Alpha 1.0 or earlier. Countries work by new rules now, so it cannot be continued."}
	var f := FileAccess.open(path, FileAccess.READ)
	f.seek(int(head["offset"]))
	var packed := f.get_buffer(f.get_length() - int(head["offset"]))
	if _sha(packed) != str(head.get("sha256", "")):
		return {"error": "This saved game is damaged."}
	if int(head.get("size", 0)) <= 0 or int(head["size"]) > LARGEST or v < 1:
		return {"error": "This saved game is damaged."}
	var got: Variant = bytes_to_var(packed.decompress(int(head["size"]), FileAccess.COMPRESSION_ZSTD))   # plain values only, never objects or code
	if not got is Dictionary or not got.has_all(["player", "month", "b"]):
		return {"error": "This saved game is damaged."}
	var state: Dictionary = got
	while v < Sim.STATE_VERSION:
		state = _migrate(state, v)
		v += 1
	state["version"] = Sim.STATE_VERSION
	return {"state": state, "meta": head["meta"]}


static func _sha(bytes: PackedByteArray) -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(bytes)
	return h.finish().hex_encode()


## From FIRST on, a save of an earlier version is brought up to date here, one version at a time.
static func _migrate(state: Dictionary, from: int) -> Dictionary:
	match from:
		_:
			push_error("No migration from save version %d" % from)
	return state
