extends SceneTree
## Measures the reader and the advisor on tests/blind.txt, and how long a sentence takes. Not a test: the list must not be tuned for.
##   godot --headless --path . -s res://tests/blind.gd [-- -v]


func _init() -> void:
	var d := CountryData.load_file()
	var m := Main.new()
	m.sim = Sim.new(d.countries, d.content())
	for id: String in d.countries: m.names[id] = d.countries[id]["name"]
	m.sim.new_game("DEU", 4)
	var kinds := ["why", "how", "whatif", "judge", "compare", "ahead", "memory", "real", "advice", "state", "none"]
	var right := {"orders": 0, "questions": 0}
	var all := {"orders": 0, "questions": 0}
	var answered := 0
	var lines := []
	for line in FileAccess.get_file_as_string("res://tests/blind.txt").split("\n"):
		if line.begins_with("#") or not " => " in line: continue
		var said := line.get_slice(" => ", 0)
		var want := line.get_slice(" => ", 1)
		var words: PackedStringArray = Reader.place(m, said)[1]
		var what := "questions" if want in kinds else "orders"
		var got: String = Advisor.kind(said, words) if what == "questions" else String(Reader.subjects(words)[0][1])
		if what == "orders" and Advisor.kind(said, words) != "order": got = "a question"
		all[what] += 1
		right[what] += int(got == want)
		lines.append(said)
		if got != want and "-v" in OS.get_cmdline_user_args(): print("  %-70s %-14s read as %s" % [said, want, got])
	var t := Time.get_ticks_usec()
	for i in 5:
		for l: String in lines:
			Reader.subjects(Reader.words_of(l))
	print("orders %d of %d, questions %d of %d, %.2f ms a sentence, files %.1f MB" % [right["orders"], all["orders"], right["questions"], all["questions"], (Time.get_ticks_usec() - t) / 1000.0 / lines.size() / 5.0, (FileAccess.get_file_as_bytes("res://data/reader.bin").size() + FileAccess.get_file_as_bytes("res://data/reader_words.txt").size()) / 1e6])
	quit()
