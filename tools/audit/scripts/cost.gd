extends SceneTree
func _init() -> void:
	var s := {}
	for i in 196:
		var v := {}
		for k in 30: v["k%d" % k] = 50.0
		s["C%d" % i] = v
	var link := {}
	for k in 30: link["k%d" % k] = [0.02, {"growth": 0.1, "stability": 0.2}]
	var t0 := Time.get_ticks_usec()
	for m in 20:
		for id: String in s:
			var v: Dictionary = s[id]
			for k: String in v:
				var l: Array = link[k]
				var goal := 60.0
				for f: String in l[1]: goal += float(l[1][f]) * 2.0
				v[k] = float(v[k]) + (goal - float(v[k])) * float(l[0])
	print("COST ", (Time.get_ticks_usec() - t0) / 20000.0, " ms a month for 196 countries x 30 conditions, worked out in full")
	quit()
