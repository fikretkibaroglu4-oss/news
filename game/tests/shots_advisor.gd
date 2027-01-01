extends "res://tests/shots.gd"
## The advisor's answers, a standing instruction, and online mode with and without an answer. Run with tools/shots.sh OUTDIR advisor.
## The figures of the online card are read from a recorded answer, so the page looks the same without a connection.

const TABLE := "DATAFLOW,FREQ,SERIES,REF_AREA,SEX,AGE,TIME_PERIOD,OBS_VALUE\nX,A,SG_GEN_PARL,276,F,_T,2026,32.54\nX,A,SG_GEN_PARL,1,F,_T,2026,27.4\n"


func _go() -> void:
	root.size = Vector2i(1440, 900)
	GameFiles.autosave_path = "user://saves/test_shots.statecraft"
	var m: Main = load("res://app/main.tscn").instantiate()
	root.add_child(m)
	Prefs.values["appearance"] = "light"
	m._restyle()
	m.start_game("DEU", 4)
	m.decide(Reader.read(m, "Raise income tax")[0]["readings"][0]["p"])
	for i in 7:
		m.sim.end_month()
		m.sim.s["over"] = {}
	m.show_view("draft")
	for t: Array in [["a01_how", "How do I lower unemployment without hurting the budget?"], ["a02_why", "why?"], ["a03_judge", "Should we raise the minimum wage?"], ["a04_compare", "Should I spend on roads or on schools?"], ["a05_memory", "Did raising income tax work?"], ["a06_cause", "Why is approval falling?"], ["a07_if", "If unemployment goes above 8 percent, start a jobs programme"]]:
		await _ask(m, t[1])
		await shot(t[0])
	Prefs.values["online"] = "on"
	m.sources.stand_in = func(_url: String) -> Array: return [0, 200, TABLE]
	await _ask(m, "How many women really sit in the German parliament?")
	await shot("a08_online")
	m.sources.stand_in = func(_url: String) -> Array: return [HTTPRequest.RESULT_TIMEOUT, 0, ""]
	await _ask(m, "How many doctors does Japan really have?")
	await shot("a09_unreached")
	Sheets.settings(m)
	await shot("a10_settings")
	Prefs.values["online"] = "off"


func _ask(m: Main, text: String) -> void:
	m.show_view("draft")
	var page := m._insp_body.get_child(0) as Draft
	page.field.text = text
	await page.read()
	for i in 12: await process_frame
