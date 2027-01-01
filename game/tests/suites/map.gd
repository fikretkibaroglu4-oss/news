extends TestCase
## The globe, territories and published country data.


## The camera: what is drawn at a pixel is what a click on it finds, near and far, straight and leaning.
func test_globe() -> void:
	var g := Globe.new()
	for cam: Array in [[18.0, 20.0, 0.8], [-170.0, -60.0, 0.9], [2.0, 47.0, 6.0], [179.0, -17.0, 30.0]]:
		g.aim(Vector2(cam[0], cam[1]), cam[2] * 4.0, Vector2(900, 450), 900, 3.2)
		ok(g.project(Globe.at(Vector2(cam[0], cam[1]))).distance_to(Vector2(900, 450)) < 0.01, "the target sits in the centre")
		for px: Vector2 in [Vector2(900, 450), Vector2(820, 300), Vector2(1100, 600)]:
			var there := g.place_at(px)
			ok(there != Vector2.INF and g.project(Globe.at(there)).distance_to(px) < 0.5, "pixel %s leads to a place and back" % px)
		var north := g.project(Globe.at(Vector2(cam[0], cam[1] + 1.0)))
		var right := g.project(Globe.at(Vector2(cam[0] + 1.0, cam[1])))
		ok(north.y < 450 and right.x > 900, "north is up and east is right")
		ok(g.facing(Globe.at(Vector2(cam[0] + 180.0, -cam[1]))) < 0.0, "the far side is hidden")
	# The Earth fills the window: in every window shape, with the card open, at every distance, each corner shows ground.
	for window: Vector2 in [Vector2(1000, 640), Vector2(1440, 900), Vector2(2560, 1080), Vector2(3840, 2160), Vector2(1100, 1400)]:
		for edge: float in [76.0, 632.0]:
			var mid := Vector2((edge + window.x) * 0.5, window.y * 0.5)
			var far := Globe.widest(window, mid)
			for step in 24:
				for lat: float in [-80.0, 0.0, 47.0, 80.0]:
					g.aim(Vector2(10, lat), far * pow(1.17, step), mid, window.y, far)
					ok([Vector2.ZERO, Vector2(window.x, 0), Vector2(0, window.y), window].all(func(c: Vector2) -> bool: return g.place_at(c) != Vector2.INF), "no empty space: %s, card to %d, step %d, latitude %d" % [window, edge, step, lat])


func test_map_territories() -> void:
	var m := MapView.new()
	for spec: Array in [["Simferopol", 34.10, 44.95, "UKR"], ["Kerch", 36.40, 45.33, "UKR"], ["Hargeisa", 44.06, 9.56, "SOM"], ["Burao", 45.53, 9.52, "SOM"],
			["Kyrenia district", 33.30, 35.29, "CYP"], ["Famagusta district", 33.80, 35.20, "CYP"], ["South Pole", 0.0, -89.0, "ATA"], ["Pristina", 21.16, 42.66, "XKX"], ["Paris", 2.35, 48.85, "FRA"],
			["Essequibo", -59.5, 5.1, "GUY"], ["Srinagar", 74.80, 34.10, "IND"], ["Gilgit", 74.31, 35.92, "PAK"], ["Kota Kinabalu area", 116.3, 5.9, "MYS"], ["Arunachal Pradesh", 94.3, 28.1, "IND"], ["Laayoune area", -13.0, 27.0, "ESH"],
			["Golan Heights", 35.80, 33.0, "SYR"], ["Nuuk area", -50.5, 64.5, "DNK"], ["Kaliningrad", 20.9, 54.7, "RUS"]]:
		var w := Vector2(spec[1], spec[2])
		var hit := m.country_over(w)
		ok(hit == spec[3], "%s belongs to %s, map says %s" % [spec[0], spec[3], hit])
	ok(Array(m.ids).filter(func(i: String) -> bool: return not i in ["ATA", "ESH", "VAT", "ZZZ"]).size() == 196, "exactly 196 playable countries")
	m.free()


## The shipped data itself: complete, sourced, in range, and nothing from after the start.
func test_country_data() -> void:
	var d := CountryData.load_file()
	var map_ids := Array((JSON.parse_string(FileAccess.get_file_as_string("res://data/map.json"))["countries"] as Dictionary).keys()).filter(func(i: String) -> bool: return not i in ["ATA", "ESH", "VAT", "ZZZ"])
	ok(d.countries.size() == 196, "196 countries, found %d" % d.countries.size())
	for id: String in map_ids:
		ok(d.countries.has(id), "%s has data" % id)
	var ranges := {"gdp": [0.01, 40000.0], "pop": [0.005, 1600.0], "growth": [-40.0, 60.0], "trend": [-1.0, 7.0], "inflation": [-10.0, 500.0], "unemployment": [0.0, 70.0], "debt": [0.0, 400.0], "balance": [-60.0, 60.0], "approval": [30.0, 64.0], "stability": [0.0, 100.0], "integrity": [0.0, 100.0], "freedom": [0.0, 100.0], "milex": [0.0, 45.0]}
	var year := RegEx.create_from_string("\\d{4}")
	for id: String in d.countries:
		var c: Dictionary = d.countries[id]
		ok(String(c["name"]) != "" and String(c["region"]) != "" and String(c["capital"]) != "", "%s has a name, region and capital" % id)
		for k: String in ranges:
			ok(c["start"].has(k) and float(c["start"][k]) >= ranges[k][0] and float(c["start"][k]) <= ranges[k][1], "%s %s is in range: %s" % [id, k, c["start"].get(k)])
		for n: String in c["neighbors"]:
			ok(id in d.countries[n]["neighbors"], "%s and %s border each other both ways" % [id, n])
		for k: String in ["head_of_state", "head_of_government", "capital", "population", "gdp", "growth", "inflation", "unemployment", "debt", "balance", "milex"]:
			var f: Dictionary = c["facts"][k]
			ok(f["status"] in ["verified", "estimated"] and f["v"] != null, "%s %s has a value and a status" % [id, k])
			ok(f["source"] != "peers" or f["status"] == "estimated" and k in c["assumed"] + ["population"], "%s %s: the game's own estimate is labelled as one" % [id, k])
			if f["v"] != null:
				ok(d.sources.has(f["source"]) and String(f["date"]) != "", "%s %s has a source and a date" % [id, k])
				if not k in ["capital"] and f["v"] is float and f["source"] != "peers":
					ok(int(year.search(String(f["date"])).get_string()) <= 2025, "%s %s is from before the start: %s" % [id, k, f["date"]])
				if String(f["date"]).begins_with("since "):
					ok(String(f["date"]).trim_prefix("since ") <= "2026-01-01", "%s %s took office before the start" % [id, k])
		for spec: Array in CountryData.LEVELS:
			var f: Dictionary = c["facts"]["levels"][spec[1]]
			ok(f["v"] != null and d.sources.has(f["source"]) and f["status"] in ["verified", "estimated"], "%s %s has a value, a source and a status" % [id, spec[1]])
			ok(float(f["v"]) >= 0.0 and float(f["v"]) <= (200.0 if spec[2] == "% of GDP" else 100.0) or spec[1] == "investment", "%s %s is possible: %s" % [id, spec[1], f["v"]])
		for side: String in ["buyers", "sellers"]:
			var all := 0.0
			for p: Array in c[side]:
				ok(d.countries.has(p[0]) and p[0] != id and float(p[1]) > 0.0, "%s trades with a real partner: %s" % [id, p])
				all += float(p[1])
			ok(all <= 101.0, "%s %s add up to no more than everything" % [id, side])
		for k: String in c["past"]:
			ok((c["past"][k] as Array).size() in [0, 10], "%s %s: ten years or none" % [id, k])
		var house: Dictionary = c["parliament"]
		if not house.is_empty():
			var seats := 0
			for p: Array in house["parties"]: seats += int(p[2])
			ok(seats <= int(house["seats"]) and seats * 4 >= int(house["seats"]) * 3, "%s: %d of %d seats belong to a party" % [id, seats, house["seats"]])
			ok((house["parties"] as Array).any(func(p: Array) -> bool: return int(p[3]) == 1), "%s: someone governs" % id)
