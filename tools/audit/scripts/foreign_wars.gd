extends SceneTree
# wars, sanctions and remedies of the others in ten years: old against new
func _init() -> void:
	var d := CountryData.load_file()
	var a := OS.get_cmdline_user_args()
	var g := Sim.new(d.countries, d.content())
	g.new_game("NZL", int(a[0]))
	var wars := []
	var seen := {}
	var sanc := 0
	var links: Dictionary = (g.s["links"] as Dictionary).duplicate()
	var pol := {}
	for t in 120:
		g.end_month()
		if not g.s["over"].is_empty(): g.continue_as_successor()
		for w: Dictionary in g.s["wars"]:
			var k := Sim.key(w["a"], w["b"])
			if not seen.has(k):
				seen[k] = 1
				wars.append("%s>%s@%d%s" % [w["a"], w["b"], t, "(old)" if w.get("old", false) else ""])
		for k: String in g.s["links"]:
			if k.begins_with("sanction") and not links.has(k):
				links[k] = 1
				sanc += 1
		for id: String in SimMemory.mind(g)["gov"]:
			var x: Array = SimMemory.mind(g)["gov"][id]
			if int(x[1]) == t: pol[x[0]] = int(pol.get(x[0], 0)) + 1
	print("seed ", a[0], " wars ", wars, " new sanctions ", sanc, " policies ", pol)
	quit()
