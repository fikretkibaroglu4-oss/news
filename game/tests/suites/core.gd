extends TestCase
## Saving, determinism and the shape of a month.


func test_determinism_and_saves() -> void:
	var path := "user://test_save.json"
	for k in 4:
		var a := sim("T%02d" % (k * 5), 100 + k)
		var b := sim("T%02d" % (k * 5), 100 + k)
		play(a, 18, rng(k))
		play(b, 18, rng(k))
		ok(canon(a) == canon(b), "same seed, same world")
		ok(Saves.write(path, a.snapshot(), {"name": "t"}) == OK, "save writes")
		var loaded := Saves.read(path)
		var c := Sim.new(Fixture.countries(), Fixture.content())
		c.restore(loaded["state"])
		play(a, 24, rng(50 + k))
		play(c, 24, rng(50 + k))
		ok(canon(a) == canon(c), "a loaded game continues exactly like the original")
	var other := sim("T00", 101)
	play(other, 18, rng(0))
	var first := sim("T00", 100)
	play(first, 18, rng(0))
	ok(JSON.stringify(other.snapshot()) != JSON.stringify(first.snapshot()), "different seeds differ")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("{broken")
	f.close()
	ok(Saves.read(path).has("error"), "corrupt save is refused")
	var old := first.snapshot()   # as the first version wrote it: no standing policies, goals without a starting point
	old.erase("levers")
	for g: Dictionary in old["goals"]:
		g.erase("since")
		g.erase("from")
	var moved := Sim.new(Fixture.countries(), Fixture.content())
	moved.restore(Saves._migrate(old, 1))
	ok(moved.s["levers"] == {} and SimPolitics.open_goals(moved).all(func(g: Dictionary) -> bool: return g.has("since") and g.has("from")), "an older save is brought up to date")
	play(moved, 3, rng(1))
	Saves.write(path, first.snapshot(), {})
	var bytes := FileAccess.get_file_as_bytes(path)
	bytes[bytes.size() - 9] ^= 255
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()
	ok("damaged" in String(Saves.read(path).get("error", "")), "a flipped byte is detected")
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"magic": Saves.MAGIC, "version": 999, "state": {}, "meta": {}}))
	f.close()
	ok("newer" in String(Saves.read(path).get("error", "")), "future save is refused with a reason")
	for bad: Array in [[1 << 40, {}], [-1, {}], [200, [1, 2]], [200, {"a": 1}]]:   # made by hand, with a matching checksum
		var packed := var_to_bytes(bad[1]).compress(FileAccess.COMPRESSION_ZSTD)
		f = FileAccess.open(path, FileAccess.WRITE)
		f.store_line(JSON.stringify({"magic": Saves.MAGIC, "version": 4, "meta": {}, "size": bad[0] if int(bad[0]) != 200 else var_to_bytes(bad[1]).size(), "sha256": Saves._sha(packed)}))
		f.store_buffer(packed)
		f.close()
		ok("damaged" in String(Saves.read(path).get("error", "")), "a forged save is refused: %s" % [bad])
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_line(JSON.stringify({"magic": Saves.MAGIC}))
	f.close()
	ok(Saves.read(path).has("error"), "a header without its parts is refused")
	DirAccess.remove_absolute(path)


func test_every_change_has_causes() -> void:
	for k in 6:
		var g := sim("T%02d" % (k * 4), k)
		var r := rng(k)
		for i in 40:
			play(g, 1, r)
			if g.s["report"].has("election") or not g.s["over"].is_empty():
				continue
			for m: String in ["growth", "inflation", "unemployment", "balance", "approval", "stability", "integrity", "freedom", "milex", "debt", "gdp"]:
				var total := 0.0
				for v: float in g.s["report"]["causes"].get(m, {}).values():
					total += v
				var moved: float = g.s["report"]["after"][m] - g.s["report"]["before"][m]
				ok(absf(total - moved) < 0.001 + absf(moved) * 0.02, "%s moved %.4f but causes explain %.4f" % [m, moved, total])


func test_long_runs_stay_sane() -> void:
	for k in 5:
		var g := sim("T%02d" % (k * 3 + 1), 900 + k)
		play(g, 180, rng(k))
		for id: String in g.s["c"]:
			for m: String in g.s["c"][id]:
				var v := float(g.s["c"][id][m])
				ok(is_finite(v), "%s %s finite" % [id, m])
		ok(g.s["mods"].size() < 1500, "modifiers expire (%d)" % g.s["mods"].size())


func test_three_decisions() -> void:
	var g := sim()
	for p: String in g.s["agenda"]:
		g.choose({"kind": "policy", "id": p})
	ok(g.s["agenda"].size() >= 4, "agenda offers a choice")
	ok(g.s["chosen"].size() == 3, "never more than three decisions")
	ok(g.why_not({"kind": "event", "id": g.s["desk"][0]["uid"], "option": 0}) != "", "a fourth is refused with a reason")
	g.unchoose(0)
	ok(g.choose({"kind": "event", "id": g.s["desk"][0]["uid"], "option": 0}) == "", "undoing frees a decision")
	g.end_month()
	ok(g.s["chosen"].is_empty() and int(g.s["month"]) == 1, "next month starts fresh")


func test_first_month_has_decisions() -> void:
	for id: String in Fixture.countries():
		ok(sim(id, 5).s["desk"].size() >= 1, "%s has something on the desk in January 2026" % id)


## Files written by earlier releases, kept as they were. Add one whenever STATE_VERSION goes up.
func test_old_saves_open() -> void:
	var d := CountryData.load_file()
	var content := d.content()
	for file in DirAccess.get_files_at("res://tests/saves"):
		var path := "res://tests/saves/" + file
		var r := Saves.read(path)
		ok(not r.has("error"), "%s opens" % file)
		if r.has("error"): continue
		ok(int(Saves.peek(path)["version"]) < Sim.STATE_VERSION, "%s really is an older file" % file)
		var g := Sim.new(d.countries, content)
		g.restore(r["state"])
		var from := int(g.s["month"])
		for i in 24:
			g.end_month()
			if not g.s["over"].is_empty(): g.continue_as_successor()
		ok(int(g.s["month"]) == from + 24, "%s goes on for two years" % file)
