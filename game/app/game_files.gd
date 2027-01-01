class_name GameFiles
extends RefCounted
## Autosave, Save As and Open, with plain words when something goes wrong.

static var autosave_path := "user://saves/autosave.statecraft"   ## tests point this elsewhere


static func resume(app: Main, path: String) -> void:
	var got := Saves.read(path)
	if got.has("error"):
		app.sheet("This game can’t be opened", got["error"], [["OK", "Prominent", app.close_sheet]])
		return
	app.sim.restore(got["state"])
	app.map.focus_country(app.sim.s["player"])
	app.show_view("briefing")
	if not app.sim.s["over"].is_empty():
		Sheets.over(app)


static func _meta(app: Main) -> Dictionary:
	return {"country": app.names[app.sim.s["player"]], "date": app.sim.date_text(), "saved": Time.get_datetime_string_from_system()}


static func autosave(app: Main) -> void:
	var err := Saves.write(autosave_path, app.sim.snapshot(), _meta(app))
	if err != OK:
		app.sheet("The game could not be saved", "%s. Check that there is free disk space." % error_string(err), [["OK", "Prominent", app.close_sheet]])


static func choose(app: Main, saving: bool) -> void:
	var done := func(ok: bool, paths: PackedStringArray, _f: int) -> void:
		if not ok or paths.is_empty():
			return
		if saving:
			var p := paths[0] if paths[0].ends_with(".statecraft") else paths[0] + ".statecraft"
			var err := Saves.write(p, app.sim.snapshot(), _meta(app))
			if err != OK:
				app.sheet("The game could not be saved", error_string(err), [["OK", "Prominent", app.close_sheet]])
		else:
			resume(app, paths[0])
	var file := "%s %s.statecraft" % [app.names[app.sim.s["player"]], app.sim.date_text()] if saving else ""
	var mode := DisplayServer.FILE_DIALOG_MODE_SAVE_FILE if saving else DisplayServer.FILE_DIALOG_MODE_OPEN_FILE
	var err := DisplayServer.file_dialog_show("Save Game" if saving else "Open Game", OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS), file, false, mode, ["*.statecraft;Statecraft Game"], done)
	if err != OK:
		app.sheet("No file chooser available", "This system offers no file chooser. Your game is saved automatically each month.", [["OK", "Prominent", app.close_sheet]])
