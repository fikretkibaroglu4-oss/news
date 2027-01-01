extends "res://tests/probe2.gd"
func ties(_a: Array) -> void:
	var g := game("NZL", 4, false)
	var was: Dictionary = (g.s["rel"] as Dictionary).duplicate()
	var ids: Array = g.data.keys()
	var start := {}
	for i in ids.size():
		for j in range(i + 1, ids.size()): start[Sim.key(ids[i], ids[j])] = g.rel(ids[i], ids[j])
	var wars := 0
	for t in 120: month(g)
	var big := 0
	var mine := 0
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			if absf(g.rel(ids[i], ids[j]) - float(start[Sim.key(ids[i], ids[j])])) > 5.0:
				if "NZL" in [ids[i], ids[j]]: mine += 1
				else: big += 1
	print("TIES %d of %d pairs of other countries changed by more than 5 points in ten years; with the player %d of 195" % [big, start.size() - 195, mine])
	print("TIES arms spending, blocs, trade shares and population growth are read from data: ", g.data["DEU"]["pop_growth"], g.data["DEU"]["blocs"])
